-- v34: غرفة بتصميم جديد: مقاعد (قفل/كتم)، بيان/علامة/ترحيب، إغلاق الكتابة، دعوة للمايك، سحر مضحك بالعملات الذهبية
ALTER TABLE public.rooms
  ADD COLUMN IF NOT EXISTS bio text,
  ADD COLUMN IF NOT EXISTS tag text NOT NULL DEFAULT 'لعبة',
  ADD COLUMN IF NOT EXISTS welcome text,
  ADD COLUMN IF NOT EXISTS chat_closed boolean NOT NULL DEFAULT false,
  ADD COLUMN IF NOT EXISTS listen_ok boolean NOT NULL DEFAULT true;

-- حالة كل مقعد (المقعد غير الموجود هنا = مفتوح وغير مكتوم)
CREATE TABLE IF NOT EXISTS public.room_seat_state (
  room_id uuid NOT NULL REFERENCES public.rooms(id) ON DELETE CASCADE,
  seat_no smallint NOT NULL,
  closed boolean NOT NULL DEFAULT false,
  muted boolean NOT NULL DEFAULT false,
  PRIMARY KEY (room_id, seat_no)
);
ALTER TABLE public.room_seat_state ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS seat_state_read ON public.room_seat_state;
CREATE POLICY seat_state_read ON public.room_seat_state FOR SELECT TO authenticated USING (true);
GRANT SELECT ON public.room_seat_state TO authenticated;

CREATE OR REPLACE FUNCTION public.room_seat_set(p_room uuid, p_seat integer, p_closed boolean, p_muted boolean)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $$
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'not authenticated'; END IF;
  IF room_rank(p_room, auth.uid()) < 2 THEN RAISE EXCEPTION 'not allowed'; END IF;
  IF p_seat < 1 THEN RAISE EXCEPTION 'bad seat'; END IF;
  INSERT INTO room_seat_state(room_id, seat_no, closed, muted) VALUES (p_room, p_seat, p_closed, p_muted)
  ON CONFLICT (room_id, seat_no) DO UPDATE SET closed = EXCLUDED.closed, muted = EXCLUDED.muted;
  IF p_closed THEN DELETE FROM room_seats WHERE room_id = p_room AND seat_no = p_seat; END IF;
END $$;

CREATE OR REPLACE FUNCTION public.take_seat(p_room uuid, p_seat integer)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $$
DECLARE r public.rooms%ROWTYPE;
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'not authenticated'; END IF;
  SELECT * INTO r FROM rooms WHERE id = p_room AND is_live;
  IF NOT FOUND THEN RAISE EXCEPTION 'room not live'; END IF;
  IF p_seat < 0 OR p_seat > r.mic_count THEN RAISE EXCEPTION 'bad seat'; END IF;
  IF p_seat = 0 AND r.host_id <> auth.uid() THEN RAISE EXCEPTION 'host only'; END IF;
  IF p_seat > 0 AND EXISTS (SELECT 1 FROM room_seat_state WHERE room_id = p_room AND seat_no = p_seat AND closed) THEN
    RAISE EXCEPTION 'seat closed';
  END IF;
  DELETE FROM room_seats WHERE room_id = p_room AND user_id = auth.uid();
  INSERT INTO room_seats(room_id, seat_no, user_id) VALUES (p_room, p_seat, auth.uid());
EXCEPTION WHEN unique_violation THEN
  RAISE EXCEPTION 'seat taken';
END $$;

-- بيانات الغرفة (المالك فقط)
CREATE OR REPLACE FUNCTION public.room_set_info(p_room uuid, p_title text, p_bio text, p_tag text, p_welcome text)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $$
BEGIN
  IF p_tag NOT IN ('مسابقة','لعبة','عائلة','أصدقاء','موسيقى','كرة القدم','لودو','القرآن','الأخرى') THEN RAISE EXCEPTION 'bad tag'; END IF;
  IF length(coalesce(p_title,'')) < 1 OR length(p_title) > 40 THEN RAISE EXCEPTION 'bad title'; END IF;
  UPDATE rooms SET title = p_title, bio = left(p_bio, 300), tag = p_tag, welcome = left(p_welcome, 200)
  WHERE id = p_room AND host_id = auth.uid();
  IF NOT FOUND THEN RAISE EXCEPTION 'owner only'; END IF;
END $$;

-- إغلاق/فتح الكتابة والسماح للمتفرج بالاستماع (المالك والأدمن)
CREATE OR REPLACE FUNCTION public.room_set_flag(p_room uuid, p_key text, p_on boolean)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $$
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'not authenticated'; END IF;
  IF room_rank(p_room, auth.uid()) < 2 THEN RAISE EXCEPTION 'not allowed'; END IF;
  IF p_key = 'chat_closed' THEN
    UPDATE rooms SET chat_closed = p_on WHERE id = p_room;
    INSERT INTO room_messages(room_id, user_id, body, kind)
    VALUES (p_room, auth.uid(), CASE WHEN p_on THEN 'تم إغلاق الكتابة من قبل صاحب الغرفة' ELSE 'تم فتح الكتابة من قبل الصاحب' END, 'sys');
  ELSIF p_key = 'listen_ok' THEN
    UPDATE rooms SET listen_ok = p_on WHERE id = p_room;
  ELSE RAISE EXCEPTION 'bad action'; END IF;
END $$;

-- منع الكتابة من غير الأدمن عند إغلاق الكتابة
CREATE OR REPLACE FUNCTION public.trg_rm_chat_closed() RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $$
BEGIN
  IF coalesce(NEW.kind,'msg') = 'msg'
     AND EXISTS (SELECT 1 FROM rooms WHERE id = NEW.room_id AND chat_closed)
     AND room_rank(NEW.room_id, NEW.user_id) < 2 THEN
    RAISE EXCEPTION 'chat closed';
  END IF;
  RETURN NEW;
END $$;
DROP TRIGGER IF EXISTS rm_chat_closed_chk ON public.room_messages;
CREATE TRIGGER rm_chat_closed_chk BEFORE INSERT ON public.room_messages FOR EACH ROW EXECUTE FUNCTION public.trg_rm_chat_closed();

-- دعوة شخص للصعود إلى مقعد
CREATE OR REPLACE FUNCTION public.room_invite_seat(p_room uuid, p_to uuid, p_seat integer)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $$
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'not authenticated'; END IF;
  IF room_rank(p_room, auth.uid()) < 2 THEN RAISE EXCEPTION 'not allowed'; END IF;
  INSERT INTO room_messages(room_id, user_id, body, kind, meta)
  VALUES (p_room, auth.uid(), 'دعوة إلى المايك', 'invite', jsonb_build_object('to', p_to, 'seat', p_seat));
END $$;

-- العملات الذهبية (مجانية)
ALTER TABLE public.wallets ADD COLUMN IF NOT EXISTS gold integer NOT NULL DEFAULT 100;
ALTER TABLE public.wallets ADD COLUMN IF NOT EXISTS gold_claimed timestamp with time zone;

CREATE OR REPLACE FUNCTION public.claim_gold() RETURNS integer LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $$
DECLARE g int;
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'not authenticated'; END IF;
  INSERT INTO wallets(user_id) VALUES (auth.uid()) ON CONFLICT DO NOTHING;
  UPDATE wallets SET gold = gold + 100, gold_claimed = now()
  WHERE user_id = auth.uid() AND (gold_claimed IS NULL OR gold_claimed < now() - interval '24 hours')
  RETURNING gold INTO g;
  IF g IS NULL THEN RAISE EXCEPTION 'already claimed'; END IF;
  RETURN g;
END $$;

-- كتالوج السحر المضحك
CREATE TABLE IF NOT EXISTS public.room_magic (
  code text PRIMARY KEY, name text NOT NULL, emoji text NOT NULL, price integer NOT NULL, sort integer NOT NULL DEFAULT 0, active boolean NOT NULL DEFAULT true
);
ALTER TABLE public.room_magic ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS magic_read ON public.room_magic;
CREATE POLICY magic_read ON public.room_magic FOR SELECT TO authenticated USING (true);
GRANT SELECT ON public.room_magic TO authenticated;
INSERT INTO public.room_magic(code,name,emoji,price,sort) VALUES
 ('laugh','ضحك','😂',5,1),('clown','مهرّج','🤡',10,2),('poop','كاكا','💩',10,3),('tomato','طماطم','🍅',15,4),
 ('egg','بيضة','🥚',15,5),('shoe','نعال','🩴',20,6),('cake','كعكة','🎂',25,7),('bomb','قنبلة','💣',30,8)
ON CONFLICT (code) DO NOTHING;

CREATE OR REPLACE FUNCTION public.send_magic(p_room uuid, p_to uuid, p_code text) RETURNS integer
LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $$
DECLARE m room_magic%ROWTYPE; g int; r rooms%ROWTYPE;
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'not authenticated'; END IF;
  SELECT * INTO m FROM room_magic WHERE code = p_code AND active;
  IF NOT FOUND THEN RAISE EXCEPTION 'bad magic'; END IF;
  SELECT * INTO r FROM rooms WHERE id = p_room AND is_live;
  IF NOT FOUND THEN RAISE EXCEPTION 'room not live'; END IF;
  IF p_to <> r.host_id AND NOT EXISTS (SELECT 1 FROM room_members WHERE room_id = p_room AND user_id = p_to AND last_seen > now() - interval '60 seconds') THEN
    RAISE EXCEPTION 'target not in room';
  END IF;
  INSERT INTO wallets(user_id) VALUES (auth.uid()) ON CONFLICT DO NOTHING;
  UPDATE wallets SET gold = gold - m.price WHERE user_id = auth.uid() AND gold >= m.price RETURNING gold INTO g;
  IF g IS NULL THEN RAISE EXCEPTION 'not enough gold'; END IF;
  INSERT INTO room_messages(room_id, user_id, body, kind, meta)
  VALUES (p_room, auth.uid(), m.emoji, 'magic', jsonb_build_object('to', p_to, 'emoji', m.emoji, 'code', m.code));
  RETURN g;
END $$;

GRANT EXECUTE ON FUNCTION public.room_seat_set(uuid,integer,boolean,boolean), public.room_set_info(uuid,text,text,text,text),
  public.room_set_flag(uuid,text,boolean), public.room_invite_seat(uuid,uuid,integer), public.claim_gold(), public.send_magic(uuid,uuid,text) TO authenticated;
