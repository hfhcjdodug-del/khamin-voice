-- v42: أيديات 10 أرقام تبدأ بـ155، والأيدي المميز يُختار مرة واحدة ويُقفل حتى انتهاء VIP
CREATE OR REPLACE FUNCTION public.gen_user_num() RETURNS bigint
LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $$
DECLARE n bigint;
BEGIN
  LOOP
    n := 1550000000 + floor(random() * 10000000)::bigint;
    EXIT WHEN NOT EXISTS (SELECT 1 FROM profiles WHERE num = n OR base_num = n);
  END LOOP;
  RETURN n;
END $$;
REVOKE ALL ON FUNCTION public.gen_user_num() FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION public.profiles_assign_num() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $$
BEGIN
  NEW.num := public.gen_user_num();
  RETURN NEW;
END $$;
DROP TRIGGER IF EXISTS profiles_a_num ON public.profiles;
CREATE TRIGGER profiles_a_num BEFORE INSERT ON public.profiles FOR EACH ROW EXECUTE FUNCTION public.profiles_assign_num();

-- إعادة ترقيم الحسابات الحالية
DO $$
DECLARE r record;
BEGIN
  FOR r IN SELECT id, num, base_num FROM profiles WHERE num < 1550000000 OR base_num < 1550000000 LOOP
    IF r.base_num IS NOT NULL THEN
      UPDATE profiles SET base_num = public.gen_user_num() WHERE id = r.id;
    ELSE
      UPDATE profiles SET num = public.gen_user_num() WHERE id = r.id;
    END IF;
  END LOOP;
END $$;

CREATE OR REPLACE FUNCTION public.vip_set_id(p_num bigint)
RETURNS bigint LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $$
DECLARE uid uuid := auth.uid(); lvl int; d int; need int;
BEGIN
  IF uid IS NULL THEN RAISE EXCEPTION 'not authenticated'; END IF;
  d := length(p_num::text);
  IF d NOT IN (2, 3, 4) OR p_num < 10 THEN RAISE EXCEPTION 'bad digits'; END IF;
  lvl := vip_active_level(uid);
  need := CASE d WHEN 4 THEN 4 WHEN 3 THEN 5 ELSE 6 END;
  IF lvl < need THEN RAISE EXCEPTION 'vip level %', need; END IF;
  PERFORM pg_advisory_xact_lock(hashtext('vipid:' || p_num::text));
  IF EXISTS (SELECT 1 FROM profiles WHERE id = uid AND base_num IS NOT NULL) THEN RAISE EXCEPTION 'id locked'; END IF;
  IF EXISTS (SELECT 1 FROM profiles WHERE num = p_num OR base_num = p_num) THEN RAISE EXCEPTION 'id taken'; END IF;
  UPDATE profiles SET base_num = num, num = p_num WHERE id = uid;
  RETURN p_num;
END $$;
GRANT EXECUTE ON FUNCTION public.vip_set_id(bigint) TO authenticated;
