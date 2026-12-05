-- v29: نظام الحظر (عادي / باند عام) + فك الحظر بنقاط VIP
CREATE TABLE IF NOT EXISTS public.user_bans (
  user_id uuid PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  kind text NOT NULL CHECK (kind IN ('normal','global')),
  reason text,
  banned_by uuid,
  created_at timestamptz NOT NULL DEFAULT now()
);
ALTER TABLE public.user_bans ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS user_bans_own ON public.user_bans;
CREATE POLICY user_bans_own ON public.user_bans FOR SELECT TO authenticated USING (user_id = auth.uid());
DROP POLICY IF EXISTS user_bans_admin ON public.user_bans;
CREATE POLICY user_bans_admin ON public.user_bans FOR SELECT TO authenticated USING (public.is_admin());
GRANT SELECT ON public.user_bans TO authenticated;

CREATE TABLE IF NOT EXISTS public.vip_unbans (
  id bigserial PRIMARY KEY,
  vip_user uuid NOT NULL,
  target uuid NOT NULL,
  kind text NOT NULL,
  cost int NOT NULL DEFAULT 0,
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS vip_unbans_user_idx ON public.vip_unbans(vip_user, created_at);
ALTER TABLE public.vip_unbans ENABLE ROW LEVEL SECURITY;

CREATE OR REPLACE FUNCTION public.my_ban()
RETURNS json LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $$
  SELECT json_build_object('kind', b.kind, 'reason', b.reason, 'num', p.num)
  FROM user_bans b JOIN profiles p ON p.id = b.user_id WHERE b.user_id = auth.uid();
$$;
GRANT EXECUTE ON FUNCTION public.my_ban() TO authenticated;

CREATE OR REPLACE FUNCTION public.admin_ban(p_id uuid, p_kind text, p_reason text DEFAULT NULL)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $$
BEGIN
  IF NOT public.is_admin() THEN RAISE EXCEPTION 'admin only'; END IF;
  IF p_kind NOT IN ('normal','global') THEN RAISE EXCEPTION 'bad kind'; END IF;
  IF p_id = auth.uid() THEN RAISE EXCEPTION 'cannot ban self'; END IF;
  IF EXISTS (SELECT 1 FROM app_admins WHERE user_id = p_id) THEN RAISE EXCEPTION 'cannot ban admin'; END IF;
  INSERT INTO user_bans(user_id, kind, reason, banned_by)
  VALUES (p_id, p_kind, nullif(btrim(coalesce(p_reason,'')), ''), auth.uid())
  ON CONFLICT (user_id) DO UPDATE SET kind = EXCLUDED.kind, reason = EXCLUDED.reason,
    banned_by = EXCLUDED.banned_by, created_at = now();
END $$;
GRANT EXECUTE ON FUNCTION public.admin_ban(uuid, text, text) TO authenticated;

CREATE OR REPLACE FUNCTION public.admin_unban(p_id uuid)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $$
BEGIN
  IF NOT public.is_admin() THEN RAISE EXCEPTION 'admin only'; END IF;
  DELETE FROM user_bans WHERE user_id = p_id;
END $$;
GRANT EXECUTE ON FUNCTION public.admin_unban(uuid) TO authenticated;

-- رصيد نقاط VIP للشهر الحالي (بتوقيت بغداد)
CREATE OR REPLACE FUNCTION public.vip_points_status()
RETURNS json LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO 'public' AS $$
DECLARE uid uuid := auth.uid(); lvl int := 0; vend timestamptz; vlv int; allow int; used int; unl boolean := false;
BEGIN
  IF uid IS NULL THEN RAISE EXCEPTION 'not authenticated'; END IF;
  SELECT vip_level, vip_end INTO vlv, vend FROM profiles WHERE id = uid;
  IF vend IS NOT NULL AND vend > now() THEN lvl := greatest(coalesce(vlv, 0), 1); END IF;
  IF lvl > 0 THEN
    SELECT points INTO allow FROM vip_tiers WHERE level = lvl;
    unl := (allow IS NULL);
  END IF;
  SELECT coalesce(sum(cost), 0)::int INTO used FROM vip_unbans
   WHERE vip_user = uid AND created_at >= (date_trunc('month', now() AT TIME ZONE 'Asia/Baghdad')) AT TIME ZONE 'Asia/Baghdad';
  RETURN json_build_object('level', lvl, 'unlimited', unl, 'allowance', allow, 'used', used,
                           'left', CASE WHEN unl THEN NULL ELSE greatest(coalesce(allow,0) - used, 0) END);
END $$;
GRANT EXECUTE ON FUNCTION public.vip_points_status() TO authenticated;

-- فك الحظر عن مستخدم برقم الـ ID: 30 نقطة لكل حساب (VIP 5 و6 مفتوحة)، والباند العام لـ VIP 6 فقط
CREATE OR REPLACE FUNCTION public.vip_unban(p_num bigint)
RETURNS json LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $$
DECLARE uid uuid := auth.uid(); lvl int := 0; vend timestamptz; vlv int; allow int; used int;
        target uuid; tname text; b user_bans%ROWTYPE; cost int; leftp int;
BEGIN
  IF uid IS NULL THEN RAISE EXCEPTION 'not authenticated'; END IF;
  PERFORM pg_advisory_xact_lock(hashtext('vip_unban:' || uid::text));
  SELECT vip_level, vip_end INTO vlv, vend FROM profiles WHERE id = uid;
  IF vend IS NOT NULL AND vend > now() THEN lvl := greatest(coalesce(vlv, 0), 1); END IF;
  IF lvl < 1 THEN RAISE EXCEPTION 'not vip'; END IF;
  SELECT id, name INTO target, tname FROM profiles WHERE num = p_num;
  IF target IS NULL THEN RAISE EXCEPTION 'user not found'; END IF;
  IF target = uid THEN RAISE EXCEPTION 'user not found'; END IF;
  SELECT * INTO b FROM user_bans WHERE user_id = target FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'not banned'; END IF;
  IF b.kind = 'global' AND lvl < 6 THEN RAISE EXCEPTION 'global ban'; END IF;
  cost := CASE WHEN lvl >= 5 THEN 0 ELSE 30 END;
  IF cost > 0 THEN
    SELECT points INTO allow FROM vip_tiers WHERE level = lvl;
    SELECT coalesce(sum(c.cost), 0)::int INTO used FROM vip_unbans c
     WHERE c.vip_user = uid AND c.created_at >= (date_trunc('month', now() AT TIME ZONE 'Asia/Baghdad')) AT TIME ZONE 'Asia/Baghdad';
    IF coalesce(allow, 0) - used < cost THEN RAISE EXCEPTION 'not enough points'; END IF;
    leftp := coalesce(allow, 0) - used - cost;
  END IF;
  DELETE FROM user_bans WHERE user_id = target;
  INSERT INTO vip_unbans(vip_user, target, kind, cost) VALUES (uid, target, b.kind, cost);
  RETURN json_build_object('name', tname, 'kind', b.kind, 'cost', cost, 'left', leftp);
END $$;
GRANT EXECUTE ON FUNCTION public.vip_unban(bigint) TO authenticated;

CREATE OR REPLACE FUNCTION public.admin_unban_log()
RETURNS TABLE(created_at timestamptz, vip_name text, vip_num bigint, target_name text, target_num bigint, kind text, cost int)
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO 'public' AS $$
BEGIN
  IF NOT public.is_admin() THEN RAISE EXCEPTION 'admin only'; END IF;
  RETURN QUERY
  SELECT u.created_at, v.name, v.num, t.name, t.num, u.kind, u.cost
  FROM vip_unbans u LEFT JOIN profiles v ON v.id = u.vip_user LEFT JOIN profiles t ON t.id = u.target
  ORDER BY u.created_at DESC LIMIT 100;
END $$;
GRANT EXECUTE ON FUNCTION public.admin_unban_log() TO authenticated;
