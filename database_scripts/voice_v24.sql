-- v24: تحصين الأمان (شغّله مرة واحدة في Supabase SQL Editor)
-- 1) الدوال الداخلية (التي تبدأ بـ _) لا تُستدعى من التطبيق ولا من أي مستخدم.
-- 2) المستخدم غير المسجّل (anon) لا يستدعي أي دالة عدا login_media.
-- 3) إغلاق تعديل جدول الغرف مباشرة (كان يسمح لأي مضيف بتزوير "الترند").
-- 4) تقييد ربح الجواهر من الإعلانات (فاصل زمني + منع الحسابات الضيف).

-- ===== 1 + 2) صلاحيات الدوال =====
DO $$
DECLARE f record;
BEGIN
  FOR f IN
    SELECT p.oid::regprocedure AS sig, p.proname
    FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
    WHERE n.nspname = 'public'
      AND p.prokind = 'f'
      AND NOT EXISTS (SELECT 1 FROM pg_depend d WHERE d.objid = p.oid AND d.deptype = 'e')
  LOOP
    EXECUTE format('REVOKE ALL ON FUNCTION %s FROM PUBLIC, anon', f.sig);
    IF f.proname LIKE E'\\_%' THEN
      EXECUTE format('REVOKE ALL ON FUNCTION %s FROM authenticated', f.sig);
    ELSE
      EXECUTE format('GRANT EXECUTE ON FUNCTION %s TO authenticated', f.sig);
    END IF;
  END LOOP;
END $$;

GRANT EXECUTE ON FUNCTION public.login_media() TO anon, authenticated;

-- الدوال الجديدة مستقبلاً: لا تُمنح لـ anon ولا PUBLIC تلقائياً
ALTER DEFAULT PRIVILEGES IN SCHEMA public REVOKE EXECUTE ON FUNCTIONS FROM anon;
ALTER DEFAULT PRIVILEGES IN SCHEMA public REVOKE EXECUTE ON FUNCTIONS FROM PUBLIC;

-- ===== 3) الغرف: لا إنشاء ولا تعديل مباشر من المستخدمين (التطبيق لا يستعمله) =====
REVOKE INSERT, UPDATE, DELETE ON public.rooms FROM authenticated;

-- ===== 4) إعلانات الجواهر =====
ALTER TABLE public.play_rounds ADD COLUMN IF NOT EXISTS last_ad_gem_at timestamptz;

CREATE OR REPLACE FUNCTION public.claim_ad_gems() RETURNS int
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE n int; last_at timestamptz; g int := setting_int('ad_gems_amount', 10);
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'not authenticated'; END IF;
  IF coalesce((auth.jwt() ->> 'is_anonymous')::boolean, false) THEN
    RAISE EXCEPTION 'sign in to earn gems';
  END IF;
  INSERT INTO play_rounds(user_id, day) VALUES (auth.uid(), bag_day()) ON CONFLICT DO NOTHING;
  SELECT ad_gems, last_ad_gem_at INTO n, last_at FROM play_rounds
   WHERE user_id = auth.uid() AND day = bag_day() FOR UPDATE;
  IF n >= setting_int('ad_gems_max', 20) THEN RAISE EXCEPTION 'ad gems limit'; END IF;
  IF last_at IS NOT NULL AND now() - last_at < interval '25 seconds' THEN
    RAISE EXCEPTION 'too fast';
  END IF;
  UPDATE play_rounds SET ad_gems = ad_gems + 1, last_ad_gem_at = now()
   WHERE user_id = auth.uid() AND day = bag_day();
  INSERT INTO wallets(user_id, gems) VALUES (auth.uid(), g)
  ON CONFLICT (user_id) DO UPDATE SET gems = wallets.gems + g;
  RETURN g;
END $$;
REVOKE ALL ON FUNCTION public.claim_ad_gems() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.claim_ad_gems() TO authenticated;
