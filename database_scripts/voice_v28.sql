-- v28: VIP يزداد تلقائياً بحسب شحن الجواهر الشهري (لا شراء مباشر)
-- المستوى يُحسب من مجموع الجواهر المشتراة (طلبات الشحن المقبولة) خلال الشهر الحالي بتوقيت بغداد،
-- ويبقى فعّالاً حتى نهاية الشهر التالي.

CREATE TABLE IF NOT EXISTS public.vip_tiers (
  level int PRIMARY KEY,
  need_gems int NOT NULL,
  points int            -- NULL = مفتوحة
);
INSERT INTO public.vip_tiers(level, need_gems, points) VALUES
  (1, 550, 200), (2, 1000, 400), (3, 1500, 600), (4, 2000, 700), (5, 10000, NULL), (6, 20000, NULL)
ON CONFLICT (level) DO UPDATE SET need_gems = EXCLUDED.need_gems, points = EXCLUDED.points;
ALTER TABLE public.vip_tiers ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS vip_tiers_read ON public.vip_tiers;
CREATE POLICY vip_tiers_read ON public.vip_tiers FOR SELECT TO authenticated USING (true);
GRANT SELECT ON public.vip_tiers TO authenticated;

CREATE OR REPLACE FUNCTION public.vip_month_recharge(p_uid uuid)
RETURNS int LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $$
  SELECT coalesce(sum(gems), 0)::int FROM topup_requests
  WHERE user_id = p_uid AND kind = 'gems' AND status = 'approved'
    AND decided_at >= (date_trunc('month', now() AT TIME ZONE 'Asia/Baghdad')) AT TIME ZONE 'Asia/Baghdad';
$$;

CREATE OR REPLACE FUNCTION public.vip_recompute(p_uid uuid)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $$
DECLARE tot int; t int; new_end timestamptz;
BEGIN
  tot := vip_month_recharge(p_uid);
  SELECT max(level) INTO t FROM vip_tiers WHERE need_gems <= tot;
  IF t IS NULL THEN RETURN; END IF;
  new_end := (date_trunc('month', now() AT TIME ZONE 'Asia/Baghdad') + interval '2 months') AT TIME ZONE 'Asia/Baghdad';
  UPDATE profiles SET
    vip_start = CASE WHEN vip_end IS NULL OR vip_end < now() THEN now() ELSE coalesce(vip_start, now()) END,
    vip_level = CASE WHEN vip_end IS NULL OR vip_end < now() THEN t ELSE greatest(coalesce(vip_level, 0), t) END,
    vip_end = greatest(coalesce(vip_end, new_end), new_end)
  WHERE id = p_uid;
END $$;
REVOKE ALL ON FUNCTION public.vip_recompute(uuid) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.vip_month_recharge(uuid) FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION public.admin_decide_topup(p_id uuid, p_approve boolean)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $$
DECLARE t topup_requests%ROWTYPE;
BEGIN
  IF NOT public.is_admin() THEN RAISE EXCEPTION 'admin only'; END IF;
  SELECT * INTO t FROM topup_requests WHERE id = p_id AND status = 'pending' FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'not pending'; END IF;
  IF p_approve THEN
    INSERT INTO wallets(user_id) VALUES (t.user_id) ON CONFLICT DO NOTHING;
    IF t.kind = 'gems' THEN
      UPDATE wallets SET gems = gems + t.gems WHERE user_id = t.user_id;
    ELSE
      UPDATE wallets SET ads_free = true WHERE user_id = t.user_id;
    END IF;
  END IF;
  UPDATE topup_requests SET status = CASE WHEN p_approve THEN 'approved' ELSE 'rejected' END,
                            decided_at = now() WHERE id = p_id;
  IF p_approve AND t.kind = 'gems' THEN
    PERFORM public.vip_recompute(t.user_id);
  END IF;
END $$;

CREATE OR REPLACE FUNCTION public.vip_status()
RETURNS json LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO 'public' AS $$
DECLARE uid uuid := auth.uid(); tot int; lvl int := 0; vend timestamptz; vlv int; mt int; nx int; nd int;
BEGIN
  IF uid IS NULL THEN RAISE EXCEPTION 'not authenticated'; END IF;
  tot := vip_month_recharge(uid);
  SELECT vip_level, vip_end INTO vlv, vend FROM profiles WHERE id = uid;
  IF vend IS NOT NULL AND vend > now() THEN lvl := greatest(coalesce(vlv, 0), 1); END IF;
  SELECT coalesce(max(level), 0) INTO mt FROM vip_tiers WHERE need_gems <= tot;
  SELECT min(level) INTO nx FROM vip_tiers WHERE level > mt;
  SELECT need_gems INTO nd FROM vip_tiers WHERE level = nx;
  RETURN json_build_object(
    'month_recharge', tot, 'level', lvl, 'vip_end', vend, 'month_level', mt,
    'next_level', nx, 'next_need', nd,
    'remaining', CASE WHEN nx IS NULL THEN 0 ELSE greatest(nd - tot, 0) END,
    'tiers', (SELECT json_agg(json_build_object('level', level, 'need', need_gems, 'points', points) ORDER BY level) FROM vip_tiers));
END $$;
GRANT EXECUTE ON FUNCTION public.vip_status() TO authenticated;

-- لا يُشترى VIP مباشرة بعد الآن
CREATE OR REPLACE FUNCTION public.buy_vip(p_level integer)
RETURNS timestamp with time zone LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $$
BEGIN
  RAISE EXCEPTION 'vip is not for sale';
END $$;
