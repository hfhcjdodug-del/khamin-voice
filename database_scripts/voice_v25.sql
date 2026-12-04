-- v25: (أ) الحسابات الضيف لا تربح جواهر  (ب) التحقق من الإعلانات على الخادم (AdMob SSV)
-- شغّله مرة واحدة في Supabase SQL Editor (بعد v23 و v24).

-- ===== أ) حارس المحفظة: لا زيادة في الجواهر لحساب ضيف (anonymous) =====
CREATE OR REPLACE FUNCTION public._wallet_guest_guard() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, auth AS $$
BEGIN
  IF (TG_OP = 'INSERT' AND NEW.gems > 0) OR (TG_OP = 'UPDATE' AND NEW.gems > OLD.gems) THEN
    IF coalesce((SELECT is_anonymous FROM auth.users WHERE id = NEW.user_id), false)
       AND NOT coalesce(public.is_admin(), false) THEN
      RAISE EXCEPTION 'sign in to earn gems';
    END IF;
  END IF;
  RETURN NEW;
END $$;
REVOKE ALL ON FUNCTION public._wallet_guest_guard() FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS wallet_guest_guard ON public.wallets;
CREATE TRIGGER wallet_guest_guard BEFORE INSERT OR UPDATE ON public.wallets
  FOR EACH ROW EXECUTE FUNCTION public._wallet_guest_guard();

-- ===== ب) إثبات مشاهدة الإعلان من Google =====
CREATE TABLE IF NOT EXISTS public.ad_rewards (
  transaction_id text PRIMARY KEY,                  -- رقم العملية من Google (لا يتكرر)
  user_id uuid NOT NULL,
  used boolean NOT NULL DEFAULT false,
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS ad_rewards_user ON public.ad_rewards (user_id, used, created_at);
ALTER TABLE public.ad_rewards ENABLE ROW LEVEL SECURITY;   -- بدون سياسات: لا وصول من التطبيق
REVOKE ALL ON public.ad_rewards FROM anon, authenticated;

-- مفتاح التشغيل: 0 = لا يُطلب إثبات (الوضع الحالي)، 1 = يُطلب إثبات من Google
INSERT INTO public.app_settings(key, value) VALUES ('ad_ssv_required', '0') ON CONFLICT (key) DO NOTHING;

CREATE OR REPLACE FUNCTION public._consume_ad() RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE t text;
BEGIN
  IF setting_int('ad_ssv_required', 0) = 0 THEN RETURN; END IF;
  -- من اشترى "بدون إعلانات" أو المدير لا يشاهد إعلاناً
  IF EXISTS (SELECT 1 FROM app_admins WHERE user_id = auth.uid())
     OR coalesce((SELECT ads_free FROM wallets WHERE user_id = auth.uid()), false) THEN
    RETURN;
  END IF;
  SELECT transaction_id INTO t FROM ad_rewards
   WHERE user_id = auth.uid() AND NOT used AND created_at > now() - interval '15 minutes'
   ORDER BY created_at LIMIT 1 FOR UPDATE SKIP LOCKED;
  IF t IS NULL THEN RAISE EXCEPTION 'no ad reward'; END IF;
  UPDATE ad_rewards SET used = true WHERE transaction_id = t;
END $$;
REVOKE ALL ON FUNCTION public._consume_ad() FROM PUBLIC, anon, authenticated;

-- ===== ربط الدوال الأربع بالإثبات =====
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
  PERFORM _consume_ad();
  UPDATE play_rounds SET ad_gems = ad_gems + 1, last_ad_gem_at = now()
   WHERE user_id = auth.uid() AND day = bag_day();
  INSERT INTO wallets(user_id, gems) VALUES (auth.uid(), g)
  ON CONFLICT (user_id) DO UPDATE SET gems = wallets.gems + g;
  RETURN g;
END $$;

CREATE OR REPLACE FUNCTION public.claim_ad_round() RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE b int;
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'not authenticated'; END IF;
  INSERT INTO play_rounds(user_id, day) VALUES (auth.uid(), bag_day()) ON CONFLICT DO NOTHING;
  SELECT bonus INTO b FROM play_rounds WHERE user_id = auth.uid() AND day = bag_day() FOR UPDATE;
  IF b >= setting_int('ad_round_max', 10) THEN RAISE EXCEPTION 'ad rounds limit'; END IF;
  PERFORM _consume_ad();
  UPDATE play_rounds SET bonus = bonus + 1 WHERE user_id = auth.uid() AND day = bag_day();
END $$;

CREATE OR REPLACE FUNCTION public.claim_daily()
RETURNS int LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE g int := setting_int('daily_gems', 5); d date;
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'not authenticated'; END IF;
  SELECT last_day INTO d FROM daily_claims WHERE user_id = auth.uid() FOR UPDATE;
  IF d = bag_day() THEN RAISE EXCEPTION 'already claimed'; END IF;
  PERFORM _consume_ad();
  INSERT INTO daily_claims(user_id, last_day, streak) VALUES (auth.uid(), bag_day(), 1)
  ON CONFLICT (user_id) DO UPDATE SET last_day = bag_day(),
    streak = CASE WHEN daily_claims.last_day = bag_day() - 1 THEN daily_claims.streak + 1 ELSE 1 END;
  INSERT INTO wallets(user_id, gems) VALUES (auth.uid(), g)
  ON CONFLICT (user_id) DO UPDATE SET gems = wallets.gems + g;
  RETURN g;
END $$;

CREATE OR REPLACE FUNCTION public.roulette_spin(p_via_ad boolean)
RETURNS TABLE(seg int, gems int)
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE segs jsonb; n int; total numeric := 0; r numeric; acc numeric := 0; i int; pick int := 0; g int;
        free_used int; ad_used int;
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'not authenticated'; END IF;
  PERFORM 1 FROM profiles WHERE id = auth.uid() FOR UPDATE;
  SELECT count(*) FILTER (WHERE NOT via_ad), count(*) FILTER (WHERE via_ad) INTO free_used, ad_used
    FROM spin_log WHERE user_id = auth.uid() AND day = bag_day();
  IF NOT p_via_ad THEN
    IF free_used >= setting_int('roulette_free', 1) THEN RAISE EXCEPTION 'no free spin'; END IF;
  ELSE
    IF ad_used >= setting_int('roulette_ad_spins', 3) THEN RAISE EXCEPTION 'no more spins today'; END IF;
    PERFORM _consume_ad();
  END IF;
  SELECT value::jsonb INTO segs FROM app_settings WHERE key = 'roulette';
  n := jsonb_array_length(segs);
  FOR i IN 0 .. n - 1 LOOP total := total + (segs->i->>'w')::numeric; END LOOP;
  r := random() * total;
  FOR i IN 0 .. n - 1 LOOP
    acc := acc + (segs->i->>'w')::numeric;
    IF r < acc THEN pick := i; EXIT; END IF;
  END LOOP;
  g := (segs->pick->>'g')::int;
  INSERT INTO spin_log(user_id, via_ad, seg, gems) VALUES (auth.uid(), p_via_ad, pick, g);
  IF g > 0 THEN
    INSERT INTO wallets(user_id, gems) VALUES (auth.uid(), g)
    ON CONFLICT (user_id) DO UPDATE SET gems = wallets.gems + g;
  END IF;
  RETURN QUERY SELECT pick, g;
END $$;

REVOKE ALL ON FUNCTION public.claim_ad_gems(), public.claim_ad_round(), public.claim_daily(),
  public.roulette_spin(boolean) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.claim_ad_gems(), public.claim_ad_round(), public.claim_daily(),
  public.roulette_spin(boolean) TO authenticated;

-- بعد نشر الدالة السحابية وضبط AdMob، فعّل الإلزام بتشغيل هذا السطر:
--   UPDATE public.app_settings SET value = '1' WHERE key = 'ad_ssv_required';
