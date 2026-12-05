-- v30: ميزات VIP — وسائط الملف الشخصي، صور المحادثات، مكافآت الجواهر، الأيدي المميز، متجر الإطارات

-- مساعد: مستوى VIP الفعّال لمستخدم (0 إن انتهى)
CREATE OR REPLACE FUNCTION public.vip_active_level(p_uid uuid)
RETURNS int LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $$
  SELECT coalesce((SELECT CASE WHEN vip_end > now() THEN greatest(coalesce(vip_level, 0), 1) ELSE 0 END
                   FROM profiles WHERE id = p_uid), 0);
$$;
REVOKE ALL ON FUNCTION public.vip_active_level(uuid) FROM PUBLIC, anon, authenticated;

-- ===== وسائط الملف الشخصي =====
ALTER TABLE public.profiles
  ADD COLUMN IF NOT EXISTS anim_url text,
  ADD COLUMN IF NOT EXISTS music_url text,
  ADD COLUMN IF NOT EXISTS music_title text,
  ADD COLUMN IF NOT EXISTS frame_url text,
  ADD COLUMN IF NOT EXISTS base_num bigint;

CREATE OR REPLACE FUNCTION public.set_vip_media(p_kind text, p_url text, p_title text DEFAULT NULL)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $$
DECLARE uid uuid := auth.uid(); lvl int; u text := nullif(btrim(coalesce(p_url, '')), '');
BEGIN
  IF uid IS NULL THEN RAISE EXCEPTION 'not authenticated'; END IF;
  lvl := vip_active_level(uid);
  IF u IS NOT NULL AND u NOT LIKE 'https://cbfbeovcawqkhkcumpzi.supabase.co/storage/v1/object/public/%' THEN
    RAISE EXCEPTION 'bad url';
  END IF;
  IF p_kind = 'anim' THEN
    IF u IS NOT NULL AND lvl < 1 THEN RAISE EXCEPTION 'not vip'; END IF;
    UPDATE profiles SET anim_url = u WHERE id = uid;
  ELSIF p_kind = 'music' THEN
    IF u IS NOT NULL AND lvl < 2 THEN RAISE EXCEPTION 'vip level 2'; END IF;
    UPDATE profiles SET music_url = u, music_title = CASE WHEN u IS NULL THEN NULL ELSE left(nullif(btrim(coalesce(p_title, '')), ''), 60) END WHERE id = uid;
  ELSE
    RAISE EXCEPTION 'bad kind';
  END IF;
END $$;
GRANT EXECUTE ON FUNCTION public.set_vip_media(text, text, text) TO authenticated;

-- ===== صور المحادثات (VIP 3+) =====
ALTER TABLE public.dms ADD COLUMN IF NOT EXISTS image_url text;
ALTER TABLE public.game_messages ADD COLUMN IF NOT EXISTS image_url text;

CREATE OR REPLACE FUNCTION public.trg_dm_image() RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $$
BEGIN
  IF NEW.image_url IS NOT NULL THEN
    IF vip_active_level(NEW.sender_id) < 3 THEN RAISE EXCEPTION 'vip level 3'; END IF;
    IF NEW.image_url NOT LIKE 'https://cbfbeovcawqkhkcumpzi.supabase.co/storage/v1/object/public/%' THEN RAISE EXCEPTION 'bad url'; END IF;
  END IF;
  RETURN NEW;
END $$;
DROP TRIGGER IF EXISTS dms_image_chk ON public.dms;
CREATE TRIGGER dms_image_chk BEFORE INSERT ON public.dms FOR EACH ROW EXECUTE FUNCTION public.trg_dm_image();

CREATE OR REPLACE FUNCTION public.trg_gm_image() RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $$
BEGIN
  IF NEW.image_url IS NOT NULL THEN
    IF vip_active_level(NEW.user_id) < 3 THEN RAISE EXCEPTION 'vip level 3'; END IF;
    IF NEW.image_url NOT LIKE 'https://cbfbeovcawqkhkcumpzi.supabase.co/storage/v1/object/public/%' THEN RAISE EXCEPTION 'bad url'; END IF;
  END IF;
  RETURN NEW;
END $$;
DROP TRIGGER IF EXISTS gm_image_chk ON public.game_messages;
CREATE TRIGGER gm_image_chk BEFORE INSERT ON public.game_messages FOR EACH ROW EXECUTE FUNCTION public.trg_gm_image();

-- ===== مكافآت الجواهر الشهرية (مرة لكل مستوى في الشهر) =====
ALTER TABLE public.vip_tiers ADD COLUMN IF NOT EXISTS reward int NOT NULL DEFAULT 0;
UPDATE public.vip_tiers SET reward = 500 WHERE level = 3;
UPDATE public.vip_tiers SET reward = 1500 WHERE level = 5;

CREATE TABLE IF NOT EXISTS public.vip_rewards (
  user_id uuid NOT NULL,
  month date NOT NULL,
  level int NOT NULL,
  gems int NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (user_id, month, level)
);
ALTER TABLE public.vip_rewards ENABLE ROW LEVEL SECURITY;

CREATE OR REPLACE FUNCTION public.vip_recompute(p_uid uuid)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $$
DECLARE tot int; t int; new_end timestamptz; r record; mon date; n int;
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
  mon := (date_trunc('month', now() AT TIME ZONE 'Asia/Baghdad'))::date;
  FOR r IN SELECT level, reward FROM vip_tiers WHERE reward > 0 AND level <= t ORDER BY level LOOP
    INSERT INTO vip_rewards(user_id, month, level, gems) VALUES (p_uid, mon, r.level, r.reward) ON CONFLICT DO NOTHING;
    GET DIAGNOSTICS n = ROW_COUNT;
    IF n > 0 THEN
      INSERT INTO wallets(user_id) VALUES (p_uid) ON CONFLICT DO NOTHING;
      UPDATE wallets SET gems = gems + r.reward WHERE user_id = p_uid;
    END IF;
  END LOOP;
END $$;
REVOKE ALL ON FUNCTION public.vip_recompute(uuid) FROM PUBLIC, anon, authenticated;

-- ===== الأيدي المميز =====
CREATE OR REPLACE FUNCTION public.vip_special_ids(p_digits int)
RETURNS TABLE(num bigint) LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $$
DECLARE lvl int; need int;
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'not authenticated'; END IF;
  IF p_digits NOT IN (2, 3, 4) THEN RAISE EXCEPTION 'bad digits'; END IF;
  lvl := vip_active_level(auth.uid());
  need := CASE p_digits WHEN 4 THEN 4 WHEN 3 THEN 5 ELSE 6 END;
  IF lvl < need THEN RAISE EXCEPTION 'vip level %', need; END IF;
  RETURN QUERY
  SELECT g.n FROM (
    SELECT s::bigint AS n, s::text AS t FROM generate_series((10 ^ (p_digits - 1))::bigint, (10 ^ p_digits)::bigint - 1) s
  ) g
  WHERE NOT EXISTS (SELECT 1 FROM profiles p WHERE p.num = g.n)
  ORDER BY (
      CASE WHEN g.t ~ '^(.)\1+$' THEN 6 ELSE 0 END
    + CASE WHEN g.t ~ '^(.)\1(.)\2$' THEN 5 ELSE 0 END
    + CASE WHEN g.t ~ '^(.)(.)\1\2$' THEN 4 ELSE 0 END
    + CASE WHEN g.t = reverse(g.t) THEN 4 ELSE 0 END
    + CASE WHEN g.t IN ('1234','2345','3456','4567','5678','6789','4321','9876','8765','7654','6543','5432','123','234','345','456','567','678','789','321','432','543','654','765','876','987') THEN 4 ELSE 0 END
    + CASE WHEN g.t ~ '00$' THEN 2 ELSE 0 END
    + CASE WHEN g.t ~ '(.)\1' THEN 1 ELSE 0 END
  ) DESC, random()
  LIMIT 12;
END $$;
GRANT EXECUTE ON FUNCTION public.vip_special_ids(int) TO authenticated;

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
  IF EXISTS (SELECT 1 FROM profiles WHERE num = p_num) THEN RAISE EXCEPTION 'id taken'; END IF;
  UPDATE profiles SET base_num = coalesce(base_num, num), num = p_num WHERE id = uid;
  RETURN p_num;
END $$;
GRANT EXECUTE ON FUNCTION public.vip_set_id(bigint) TO authenticated;

CREATE OR REPLACE FUNCTION public.vip_revert_ids()
RETURNS int LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $$
DECLARE n int;
BEGIN
  UPDATE profiles p SET num = p.base_num, base_num = NULL
  WHERE p.base_num IS NOT NULL
    AND (p.vip_end IS NULL OR p.vip_end <= now()
         OR greatest(coalesce(p.vip_level, 0), 1) < CASE length(p.num::text) WHEN 4 THEN 4 WHEN 3 THEN 5 WHEN 2 THEN 6 ELSE 0 END);
  GET DIAGNOSTICS n = ROW_COUNT;
  RETURN n;
END $$;
REVOKE ALL ON FUNCTION public.vip_revert_ids() FROM PUBLIC, anon, authenticated;

-- يُنفَّذ كل 5 دقائق: تعود الأرقام المميزة لأصحابها الأصليين عند انتهاء VIP
DO $$ BEGIN
  PERFORM cron.unschedule('vip-id-revert');
EXCEPTION WHEN OTHERS THEN NULL; END $$;
SELECT cron.schedule('vip-id-revert', '*/5 * * * *', 'select public.vip_revert_ids()');

-- ===== متجر الإطارات =====
CREATE TABLE IF NOT EXISTS public.frames (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  owner uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  name text NOT NULL CHECK (char_length(name) BETWEEN 2 AND 30),
  image_url text NOT NULL,
  ftype text NOT NULL,
  price int NOT NULL CHECK (price BETWEEN 10 AND 100000),
  status text NOT NULL DEFAULT 'pending' CHECK (status IN ('pending','approved','rejected')),
  reject_reason text,
  sales int NOT NULL DEFAULT 0,
  created_at timestamptz NOT NULL DEFAULT now(),
  decided_at timestamptz
);
ALTER TABLE public.frames ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS frames_read ON public.frames;
CREATE POLICY frames_read ON public.frames FOR SELECT TO authenticated
  USING (status = 'approved' OR owner = auth.uid() OR public.is_admin());
GRANT SELECT ON public.frames TO authenticated;

CREATE TABLE IF NOT EXISTS public.user_frames (
  user_id uuid NOT NULL,
  frame_id uuid NOT NULL REFERENCES public.frames(id) ON DELETE CASCADE,
  acquired_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (user_id, frame_id)
);
ALTER TABLE public.user_frames ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS user_frames_own ON public.user_frames;
CREATE POLICY user_frames_own ON public.user_frames FOR SELECT TO authenticated USING (user_id = auth.uid());
GRANT SELECT ON public.user_frames TO authenticated;

CREATE OR REPLACE FUNCTION public.submit_frame(p_name text, p_url text, p_price int)
RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $$
DECLARE uid uuid := auth.uid(); new_id uuid; ft text;
BEGIN
  IF uid IS NULL THEN RAISE EXCEPTION 'not authenticated'; END IF;
  IF vip_active_level(uid) < 4 THEN RAISE EXCEPTION 'vip level 4'; END IF;
  IF p_url NOT LIKE 'https://cbfbeovcawqkhkcumpzi.supabase.co/storage/v1/object/public/%' THEN RAISE EXCEPTION 'bad url'; END IF;
  IF (SELECT count(*) FROM frames f WHERE f.owner = uid AND f.status = 'pending') >= 5 THEN RAISE EXCEPTION 'too many pending'; END IF;
  ft := lower(regexp_replace(p_url, '^.*\.([A-Za-z0-9]+)(\?.*)?$', '\1'));
  IF ft NOT IN ('png', 'webp', 'gif') THEN RAISE EXCEPTION 'bad type'; END IF;
  INSERT INTO frames(owner, name, image_url, ftype, price) VALUES (uid, btrim(p_name), p_url, ft, p_price) RETURNING frames.id INTO new_id;
  RETURN new_id;
END $$;
GRANT EXECUTE ON FUNCTION public.submit_frame(text, text, int) TO authenticated;

CREATE OR REPLACE FUNCTION public.admin_frames(p_status text DEFAULT 'pending')
RETURNS TABLE(id uuid, name text, image_url text, ftype text, price int, status text, owner_name text, owner_num bigint, created_at timestamptz)
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO 'public' AS $$
BEGIN
  IF NOT public.is_admin() THEN RAISE EXCEPTION 'admin only'; END IF;
  RETURN QUERY
  SELECT f.id, f.name, f.image_url, f.ftype, f.price, f.status, p.name, p.num, f.created_at
  FROM frames f JOIN profiles p ON p.id = f.owner WHERE f.status = p_status ORDER BY f.created_at DESC LIMIT 100;
END $$;
GRANT EXECUTE ON FUNCTION public.admin_frames(text) TO authenticated;

CREATE OR REPLACE FUNCTION public.admin_decide_frame(p_id uuid, p_approve boolean, p_reason text DEFAULT NULL)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $$
DECLARE f frames%ROWTYPE;
BEGIN
  IF NOT public.is_admin() THEN RAISE EXCEPTION 'admin only'; END IF;
  SELECT * INTO f FROM frames WHERE frames.id = p_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'not found'; END IF;
  UPDATE frames SET status = CASE WHEN p_approve THEN 'approved' ELSE 'rejected' END,
    reject_reason = CASE WHEN p_approve THEN NULL ELSE nullif(btrim(coalesce(p_reason, '')), '') END,
    decided_at = now() WHERE frames.id = p_id;
  IF p_approve THEN
    INSERT INTO user_frames(user_id, frame_id) VALUES (f.owner, f.id) ON CONFLICT DO NOTHING;
  END IF;
END $$;
GRANT EXECUTE ON FUNCTION public.admin_decide_frame(uuid, boolean, text) TO authenticated;

CREATE OR REPLACE FUNCTION public.shop_frames()
RETURNS TABLE(id uuid, name text, image_url text, price int, owner_name text, owned boolean, sales int)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $$
  SELECT f.id, f.name, f.image_url, f.price, p.name,
         EXISTS (SELECT 1 FROM user_frames u WHERE u.user_id = auth.uid() AND u.frame_id = f.id), f.sales
  FROM frames f JOIN profiles p ON p.id = f.owner WHERE f.status = 'approved' ORDER BY f.created_at DESC;
$$;
GRANT EXECUTE ON FUNCTION public.shop_frames() TO authenticated;

CREATE OR REPLACE FUNCTION public.buy_frame(p_id uuid)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $$
DECLARE uid uuid := auth.uid(); f frames%ROWTYPE; w int; share int; cut int;
BEGIN
  IF uid IS NULL THEN RAISE EXCEPTION 'not authenticated'; END IF;
  SELECT * INTO f FROM frames WHERE frames.id = p_id AND status = 'approved';
  IF NOT FOUND THEN RAISE EXCEPTION 'not found'; END IF;
  IF EXISTS (SELECT 1 FROM user_frames uf WHERE uf.user_id = uid AND uf.frame_id = p_id) THEN RAISE EXCEPTION 'already owned'; END IF;
  INSERT INTO wallets(user_id) VALUES (uid) ON CONFLICT DO NOTHING;
  SELECT gems INTO w FROM wallets WHERE user_id = uid FOR UPDATE;
  IF w < f.price THEN RAISE EXCEPTION 'not enough gems'; END IF;
  UPDATE wallets SET gems = gems - f.price WHERE user_id = uid;
  share := least(greatest(coalesce(public.setting_int('frame_seller_share', 50), 50), 0), 100);
  cut := (f.price * share) / 100;
  IF cut > 0 THEN
    INSERT INTO wallets(user_id) VALUES (f.owner) ON CONFLICT DO NOTHING;
    UPDATE wallets SET gems = gems + cut WHERE user_id = f.owner;
  END IF;
  INSERT INTO user_frames(user_id, frame_id) VALUES (uid, p_id);
  UPDATE frames SET sales = sales + 1 WHERE frames.id = p_id;
END $$;
GRANT EXECUTE ON FUNCTION public.buy_frame(uuid) TO authenticated;

CREATE OR REPLACE FUNCTION public.equip_frame(p_id uuid)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $$
DECLARE uid uuid := auth.uid(); u text;
BEGIN
  IF uid IS NULL THEN RAISE EXCEPTION 'not authenticated'; END IF;
  IF p_id IS NULL THEN
    UPDATE profiles SET frame_url = NULL WHERE id = uid;
    RETURN;
  END IF;
  SELECT f.image_url INTO u FROM user_frames uf JOIN frames f ON f.id = uf.frame_id
   WHERE uf.user_id = uid AND uf.frame_id = p_id AND f.status = 'approved';
  IF u IS NULL THEN RAISE EXCEPTION 'not owned'; END IF;
  UPDATE profiles SET frame_url = u WHERE id = uid;
END $$;
GRANT EXECUTE ON FUNCTION public.equip_frame(uuid) TO authenticated;
