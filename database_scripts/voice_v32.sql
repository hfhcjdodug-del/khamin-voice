-- v32: متجر الإطارات والدخوليات + محادثة الإدارة لأصحاب VIP
CREATE TABLE IF NOT EXISTS public.store_items (
  code text PRIMARY KEY,
  kind text NOT NULL CHECK (kind IN ('frame','entry')),
  tier text NOT NULL,
  name text NOT NULL,
  price int NOT NULL CHECK (price >= 0),
  sort int NOT NULL DEFAULT 0,
  active boolean NOT NULL DEFAULT true
);
ALTER TABLE public.store_items ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS store_items_read ON public.store_items;
CREATE POLICY store_items_read ON public.store_items FOR SELECT TO authenticated USING (true);
GRANT SELECT ON public.store_items TO authenticated;

CREATE TABLE IF NOT EXISTS public.user_items (
  user_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  code text NOT NULL REFERENCES public.store_items(code) ON DELETE CASCADE,
  acquired_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (user_id, code)
);
ALTER TABLE public.user_items ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS user_items_read ON public.user_items;
CREATE POLICY user_items_read ON public.user_items FOR SELECT TO authenticated USING (user_id = auth.uid() OR public.is_admin());
GRANT SELECT ON public.user_items TO authenticated;

ALTER TABLE public.profiles ADD COLUMN IF NOT EXISTS sel_frame text;
ALTER TABLE public.profiles ADD COLUMN IF NOT EXISTS sel_entry text;

INSERT INTO public.store_items(code, kind, tier, name, price, sort) VALUES
('f_c1','frame','common','ورد الكرز',300,1),
('f_c2','frame','common','تاج الورود',350,2),
('f_c3','frame','common','ربيع الفراشة',400,3),
('f_c4','frame','common','قائد الألعاب',450,4),
('f_c5','frame','common','قلوب وردية',500,5),
('f_r1','frame','rare','تاج الذهب',800,6),
('f_r2','frame','rare','فراشات الليلك',950,7),
('f_r3','frame','rare','ليل ذهبي',1100,8),
('f_r4','frame','rare','جناح الفضة',1250,9),
('f_r5','frame','rare','قلوب بنفسجية',1400,10),
('f_r6','frame','rare','غار الزمرد',1550,11),
('f_r7','frame','rare','نبض التقنية',1700,12),
('f_r8','frame','rare','نجوم المساء',1850,13),
('f_r9','frame','rare','دلفين البحر',2000,14),
('f_r10','frame','rare','تاج الليل',2200,15),
('f_e1','frame','excellent','ورد أحمر',2500,16),
('f_e2','frame','excellent','نجمة الأزرق',2800,17),
('f_e3','frame','excellent','بلّور بنفسجي',3100,18),
('f_e4','frame','excellent','جليد ملكي',3400,19),
('f_e5','frame','excellent','درع اللاعب',3700,20),
('f_e6','frame','excellent','حديقة الفراشة',4000,21),
('f_e7','frame','excellent','وردة الظلام',4300,22),
('f_e8','frame','excellent','أجنحة الذهب',4600,23),
('f_e9','frame','excellent','ألماس أزرق',4900,24),
('f_e10','frame','excellent','سرب الفراشات',5200,25),
('f_l1','frame','legendary','تاج الأجنحة الذهبية',7000,26),
('f_l2','frame','legendary','غار الفضة',8500,27),
('f_l3','frame','legendary','نجوم السماء',10000,28),
('f_l4','frame','legendary','ملاك التاج',12500,29),
('f_l5','frame','legendary','التنين الناري',15000,30),
('e_c1','entry','common','تاج ذهبي',200,1),
('e_c2','entry','common','نجمة زرقاء',250,2),
('e_c3','entry','common','تاج بنفسجي',300,3),
('e_c4','entry','common','نجمة فضية',350,4),
('e_c5','entry','common','نجمة ذهبية',400,5),
('e_c6','entry','common','فراشة ليلية',450,6),
('e_c7','entry','common','وردة حمراء',500,7),
('e_c8','entry','common','أوراق الربيع',550,8),
('e_c9','entry','common','قلوب وردية',600,9),
('e_c10','entry','common','نجمة بنفسجية',650,10),
('e_e1','entry','excellent','موسيقى الليل',1500,11),
('e_e2','entry','excellent','قائد اللعبة',2000,12),
('e_e3','entry','excellent','قلب مجنّح',2500,13),
('e_e4','entry','excellent','قمر ونجوم',3000,14),
('e_l1','entry','luxury','أجنحة الذهب',4000,15),
('e_l2','entry','luxury','ملكة القلوب',5000,16),
('e_l3','entry','luxury','ورود ملكية',6000,17),
('e_l4','entry','luxury','حديقة الزمرد',7500,18),
('e_l5','entry','luxury','ماسة الجليد',9000,19),
('e_l6','entry','luxury','ريش الفضة',12000,20)
ON CONFLICT (code) DO NOTHING;

CREATE OR REPLACE FUNCTION public.buy_item(p_code text)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $$
DECLARE uid uuid := auth.uid(); it store_items%ROWTYPE; w int;
BEGIN
  IF uid IS NULL THEN RAISE EXCEPTION 'not authenticated'; END IF;
  SELECT * INTO it FROM store_items WHERE code = p_code AND active;
  IF NOT FOUND THEN RAISE EXCEPTION 'not found'; END IF;
  IF EXISTS (SELECT 1 FROM user_items WHERE user_id = uid AND code = p_code) THEN RAISE EXCEPTION 'already owned'; END IF;
  INSERT INTO wallets(user_id) VALUES (uid) ON CONFLICT DO NOTHING;
  SELECT gems INTO w FROM wallets WHERE user_id = uid FOR UPDATE;
  IF w < it.price THEN RAISE EXCEPTION 'not enough gems'; END IF;
  UPDATE wallets SET gems = gems - it.price WHERE user_id = uid;
  INSERT INTO user_items(user_id, code) VALUES (uid, p_code);
END $$;
GRANT EXECUTE ON FUNCTION public.buy_item(text) TO authenticated;

-- p_code: كود عنصر مملوك | 'none' = بدون | NULL = الافتراضي (إطار/دخولية VIP حسب المستوى)
CREATE OR REPLACE FUNCTION public.equip_item(p_kind text, p_code text)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $$
DECLARE uid uuid := auth.uid();
BEGIN
  IF uid IS NULL THEN RAISE EXCEPTION 'not authenticated'; END IF;
  IF p_kind NOT IN ('frame','entry') THEN RAISE EXCEPTION 'bad type'; END IF;
  IF p_code IS NOT NULL AND p_code <> 'none' THEN
    IF NOT EXISTS (SELECT 1 FROM user_items ui JOIN store_items s ON s.code = ui.code
                    WHERE ui.user_id = uid AND ui.code = p_code AND s.kind = p_kind) THEN
      RAISE EXCEPTION 'not owned';
    END IF;
  END IF;
  IF p_kind = 'frame' THEN
    UPDATE profiles SET sel_frame = p_code, frame_url = NULL WHERE id = uid;
  ELSE
    UPDATE profiles SET sel_entry = p_code WHERE id = uid;
  END IF;
END $$;
GRANT EXECUTE ON FUNCTION public.equip_item(text, text) TO authenticated;

-- إطار صممه لاعب: يلغي اختيار الإطار الرسمي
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
  UPDATE profiles SET frame_url = u, sel_frame = NULL WHERE id = uid;
END $$;
GRANT EXECUTE ON FUNCTION public.equip_frame(uuid) TO authenticated;

CREATE OR REPLACE FUNCTION public.admin_set_item(p_code text, p_price int, p_active boolean)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $$
BEGIN
  IF NOT public.is_admin() THEN RAISE EXCEPTION 'admin only'; END IF;
  IF p_price < 0 OR p_price > 10000000 THEN RAISE EXCEPTION 'bad price'; END IF;
  UPDATE store_items SET price = p_price, active = p_active WHERE code = p_code;
END $$;
GRANT EXECUTE ON FUNCTION public.admin_set_item(text, int, boolean) TO authenticated;

-- ============ محادثة الإدارة لأصحاب VIP ============
CREATE TABLE IF NOT EXISTS public.vip_support (
  id bigserial PRIMARY KEY,
  user_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  from_admin boolean NOT NULL DEFAULT false,
  body text NOT NULL CHECK (char_length(body) BETWEEN 1 AND 1000),
  created_at timestamptz NOT NULL DEFAULT now(),
  read_by_user boolean NOT NULL DEFAULT false,
  read_by_admin boolean NOT NULL DEFAULT false
);
CREATE INDEX IF NOT EXISTS vip_support_user_idx ON public.vip_support(user_id, id);
ALTER TABLE public.vip_support ENABLE ROW LEVEL SECURITY;
GRANT SELECT ON public.vip_support TO authenticated;
DROP POLICY IF EXISTS vip_support_read ON public.vip_support;
CREATE POLICY vip_support_read ON public.vip_support FOR SELECT TO authenticated USING (user_id = auth.uid() OR public.is_admin());

CREATE OR REPLACE FUNCTION public.vip_points_of(p_uid uuid)
RETURNS json LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO 'public' AS $$
DECLARE lvl int := 0; vend timestamptz; vlv int; allow int; used int; unl boolean := false;
BEGIN
  SELECT vip_level, vip_end INTO vlv, vend FROM profiles WHERE id = p_uid;
  IF vend IS NOT NULL AND vend > now() THEN lvl := greatest(coalesce(vlv, 0), 1); END IF;
  IF lvl > 0 THEN
    SELECT points INTO allow FROM vip_tiers WHERE level = lvl;
    unl := (allow IS NULL);
  END IF;
  SELECT coalesce(sum(cost), 0)::int INTO used FROM vip_unbans
   WHERE vip_user = p_uid AND created_at >= (date_trunc('month', now() AT TIME ZONE 'Asia/Baghdad')) AT TIME ZONE 'Asia/Baghdad';
  RETURN json_build_object('level', lvl, 'unlimited', unl, 'allowance', allow, 'used', used,
                           'left', CASE WHEN unl THEN NULL ELSE greatest(coalesce(allow,0) - used, 0) END);
END $$;
REVOKE ALL ON FUNCTION public.vip_points_of(uuid) FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION public.vip_support_send(p_body text)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $$
DECLARE uid uuid := auth.uid(); b text := btrim(coalesce(p_body, ''));
BEGIN
  IF uid IS NULL THEN RAISE EXCEPTION 'not authenticated'; END IF;
  IF b = '' THEN RAISE EXCEPTION 'empty'; END IF;
  IF coalesce((public.vip_points_of(uid)->>'level')::int, 0) < 1 THEN RAISE EXCEPTION 'not vip'; END IF;
  INSERT INTO vip_support(user_id, from_admin, body, read_by_user) VALUES (uid, false, left(b, 1000), true);
END $$;
GRANT EXECUTE ON FUNCTION public.vip_support_send(text) TO authenticated;

CREATE OR REPLACE FUNCTION public.vip_support_mark_read()
RETURNS void LANGUAGE sql SECURITY DEFINER SET search_path TO 'public' AS $$
  UPDATE vip_support SET read_by_user = true WHERE user_id = auth.uid() AND from_admin AND NOT read_by_user;
$$;
GRANT EXECUTE ON FUNCTION public.vip_support_mark_read() TO authenticated;

-- ملخص محادثة الإدارة للمستخدم (آخر رسالة وغير المقروء)
CREATE OR REPLACE FUNCTION public.vip_support_summary()
RETURNS json LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO 'public' AS $$
DECLARE uid uuid := auth.uid(); lb text; la timestamptz; un int;
BEGIN
  IF uid IS NULL THEN RETURN NULL; END IF;
  IF coalesce((public.vip_points_of(uid)->>'level')::int, 0) < 1 THEN RETURN NULL; END IF;
  SELECT body, created_at INTO lb, la FROM vip_support WHERE user_id = uid ORDER BY id DESC LIMIT 1;
  SELECT count(*)::int INTO un FROM vip_support WHERE user_id = uid AND from_admin AND NOT read_by_user;
  RETURN json_build_object('last_body', lb, 'last_at', la, 'unread', un);
END $$;
GRANT EXECUTE ON FUNCTION public.vip_support_summary() TO authenticated;

CREATE OR REPLACE FUNCTION public.admin_support_threads()
RETURNS TABLE(user_id uuid, name text, num bigint, level int, points json, last_body text, last_at timestamptz, unread int)
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO 'public' AS $$
BEGIN
  IF NOT public.is_admin() THEN RAISE EXCEPTION 'admin only'; END IF;
  RETURN QUERY
  SELECT s.user_id, p.name, p.num::bigint, coalesce((public.vip_points_of(s.user_id)->>'level')::int, 0),
         public.vip_points_of(s.user_id), s.body, s.created_at,
         (SELECT count(*)::int FROM vip_support x WHERE x.user_id = s.user_id AND NOT x.from_admin AND NOT x.read_by_admin)
    FROM (SELECT DISTINCT ON (v.user_id) v.user_id, v.body, v.created_at FROM vip_support v ORDER BY v.user_id, v.id DESC) s
    JOIN profiles p ON p.id = s.user_id
   ORDER BY s.created_at DESC;
END $$;
GRANT EXECUTE ON FUNCTION public.admin_support_threads() TO authenticated;

CREATE OR REPLACE FUNCTION public.admin_support_reply(p_user uuid, p_body text)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $$
DECLARE b text := btrim(coalesce(p_body, ''));
BEGIN
  IF NOT public.is_admin() THEN RAISE EXCEPTION 'admin only'; END IF;
  IF b = '' THEN RAISE EXCEPTION 'empty'; END IF;
  INSERT INTO vip_support(user_id, from_admin, body, read_by_admin) VALUES (p_user, true, left(b, 1000), true);
  UPDATE vip_support SET read_by_admin = true WHERE user_id = p_user AND NOT from_admin AND NOT read_by_admin;
END $$;
GRANT EXECUTE ON FUNCTION public.admin_support_reply(uuid, text) TO authenticated;

CREATE OR REPLACE FUNCTION public.admin_support_mark_read(p_user uuid)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $$
BEGIN
  IF NOT public.is_admin() THEN RAISE EXCEPTION 'admin only'; END IF;
  UPDATE vip_support SET read_by_admin = true WHERE user_id = p_user AND NOT from_admin AND NOT read_by_admin;
END $$;
GRANT EXECUTE ON FUNCTION public.admin_support_mark_read(uuid) TO authenticated;
