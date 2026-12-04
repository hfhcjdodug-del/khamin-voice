-- v23: مستويات VIP (تُشترى بالجواهر) + نظام الكابلز
-- شغّله مرة واحدة في Supabase SQL Editor.

-- ===== 1) مستوى الـ VIP =====
ALTER TABLE public.profiles ADD COLUMN IF NOT EXISTS vip_level int NOT NULL DEFAULT 0;

-- عند منح VIP من المدير بدون تحديد مستوى: مستوى 1 على الأقل
CREATE OR REPLACE FUNCTION public.admin_set_vip(p_id uuid, p_days int) RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
BEGIN
  IF NOT public.is_admin() THEN RAISE EXCEPTION 'admin only'; END IF;
  IF p_days > 0 THEN
    UPDATE profiles SET
      vip_start = CASE WHEN vip_end IS NULL OR vip_end < now() THEN now() ELSE coalesce(vip_start, now()) END,
      vip_end = greatest(now(), coalesce(vip_end, now())) + make_interval(days => p_days),
      vip_level = greatest(vip_level, 1)
    WHERE id = p_id;
  ELSE
    UPDATE profiles SET vip_end = now() WHERE id = p_id AND vip_end IS NOT NULL;
  END IF;
END $$;

-- منح VIP بمستوى محدد (للمدير)
CREATE OR REPLACE FUNCTION public.admin_give_vip(p_id uuid, p_level int, p_days int) RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
BEGIN
  IF NOT public.is_admin() THEN RAISE EXCEPTION 'admin only'; END IF;
  IF p_level < 1 OR p_level > 6 THEN RAISE EXCEPTION 'bad level'; END IF;
  IF p_days < 1 OR p_days > 3650 THEN RAISE EXCEPTION 'bad days'; END IF;
  UPDATE profiles SET
    vip_start = CASE WHEN vip_end IS NULL OR vip_end < now() THEN now() ELSE coalesce(vip_start, now()) END,
    vip_end = greatest(now(), coalesce(vip_end, now())) + make_interval(days => p_days),
    vip_level = CASE WHEN vip_end IS NULL OR vip_end < now() THEN p_level ELSE greatest(vip_level, p_level) END
  WHERE id = p_id;
END $$;

-- شراء VIP بالجواهر (30 يوماً). الأسعار هنا في الخادم فقط.
CREATE OR REPLACE FUNCTION public.buy_vip(p_level int) RETURNS timestamptz
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE
  prices int[] := ARRAY[150, 450, 1200, 2800, 5500, 12000];
  cost int; w int; cur_lv int; cur_end timestamptz; new_end timestamptz;
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'not authenticated'; END IF;
  IF p_level < 1 OR p_level > 6 THEN RAISE EXCEPTION 'bad level'; END IF;
  cost := prices[p_level];
  SELECT vip_level, vip_end INTO cur_lv, cur_end FROM profiles WHERE id = auth.uid() FOR UPDATE;
  IF cur_end IS NOT NULL AND cur_end > now() AND p_level < cur_lv THEN
    RAISE EXCEPTION 'lower vip';
  END IF;
  INSERT INTO wallets(user_id) VALUES (auth.uid()) ON CONFLICT DO NOTHING;
  SELECT gems INTO w FROM wallets WHERE user_id = auth.uid() FOR UPDATE;
  IF w < cost THEN RAISE EXCEPTION 'not enough gems'; END IF;
  UPDATE wallets SET gems = gems - cost WHERE user_id = auth.uid();
  new_end := greatest(now(), coalesce(cur_end, now())) + interval '30 days';
  UPDATE profiles SET
    vip_start = CASE WHEN cur_end IS NULL OR cur_end < now() THEN now() ELSE coalesce(vip_start, now()) END,
    vip_end = new_end,
    vip_level = p_level
  WHERE id = auth.uid();
  RETURN new_end;
END $$;

-- ===== 2) الكابلز =====
CREATE TABLE IF NOT EXISTS public.couples (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  a uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,   -- صاحب الطلب
  b uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,   -- المطلوب
  status text NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'active')),
  since timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  CHECK (a <> b)
);
ALTER TABLE public.couples ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS couples_read ON public.couples;
CREATE POLICY couples_read ON public.couples FOR SELECT TO authenticated USING (true);
GRANT SELECT ON public.couples TO authenticated;   -- الكتابة عبر الدوال فقط

CREATE OR REPLACE FUNCTION public.couple_request(p_peer uuid) RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'not authenticated'; END IF;
  IF p_peer = auth.uid() THEN RAISE EXCEPTION 'self'; END IF;
  IF EXISTS (SELECT 1 FROM couples WHERE status = 'active' AND auth.uid() IN (a, b)) THEN
    RAISE EXCEPTION 'you already have a couple';
  END IF;
  IF EXISTS (SELECT 1 FROM couples WHERE status = 'active' AND p_peer IN (a, b)) THEN
    RAISE EXCEPTION 'peer already has a couple';
  END IF;
  IF EXISTS (SELECT 1 FROM couples WHERE status = 'pending'
             AND ((a = auth.uid() AND b = p_peer) OR (a = p_peer AND b = auth.uid()))) THEN
    RAISE EXCEPTION 'request exists';
  END IF;
  INSERT INTO couples(a, b) VALUES (auth.uid(), p_peer);
END $$;

CREATE OR REPLACE FUNCTION public.couple_respond(p_id uuid, p_accept boolean) RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE r couples;
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'not authenticated'; END IF;
  SELECT * INTO r FROM couples WHERE id = p_id AND b = auth.uid() AND status = 'pending' FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'no request'; END IF;
  IF NOT p_accept THEN
    DELETE FROM couples WHERE id = p_id;
    RETURN;
  END IF;
  IF EXISTS (SELECT 1 FROM couples WHERE status = 'active' AND (r.a IN (a, b) OR r.b IN (a, b))) THEN
    RAISE EXCEPTION 'already in a couple';
  END IF;
  UPDATE couples SET status = 'active', since = now() WHERE id = p_id;
  DELETE FROM couples WHERE status = 'pending' AND id <> p_id
    AND (a IN (r.a, r.b) OR b IN (r.a, r.b));
END $$;

-- إنهاء الارتباط أو إلغاء طلب أرسلتَه
CREATE OR REPLACE FUNCTION public.couple_end(p_id uuid) RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'not authenticated'; END IF;
  DELETE FROM couples WHERE id = p_id AND auth.uid() IN (a, b);
END $$;

REVOKE ALL ON FUNCTION public.admin_give_vip(uuid, int, int), public.buy_vip(int),
  public.couple_request(uuid), public.couple_respond(uuid, boolean), public.couple_end(uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.admin_give_vip(uuid, int, int), public.buy_vip(int),
  public.couple_request(uuid), public.couple_respond(uuid, boolean), public.couple_end(uuid) TO authenticated;
