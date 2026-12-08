-- نظام الصداقة (طلبات + قبول/رفض) + ترتيب الثروة + غرفة المستخدم الحالية
CREATE TABLE IF NOT EXISTS public.friendships (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  requester uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  addressee uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  status text NOT NULL DEFAULT 'pending' CHECK (status IN ('pending','accepted')),
  created_at timestamptz NOT NULL DEFAULT now(),
  CHECK (requester <> addressee)
);
CREATE UNIQUE INDEX IF NOT EXISTS friendships_pair ON public.friendships (least(requester, addressee), greatest(requester, addressee));
ALTER TABLE public.friendships ENABLE ROW LEVEL SECURITY;

-- none | sent | received | friends
CREATE OR REPLACE FUNCTION public.friend_state(p_id uuid) RETURNS text
LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $$
  SELECT coalesce((SELECT CASE WHEN f.status = 'accepted' THEN 'friends'
                               WHEN f.requester = auth.uid() THEN 'sent' ELSE 'received' END
                   FROM friendships f
                   WHERE (f.requester = auth.uid() AND f.addressee = p_id) OR (f.requester = p_id AND f.addressee = auth.uid())
                   LIMIT 1), 'none');
$$;

CREATE OR REPLACE FUNCTION public.friend_request(p_to uuid) RETURNS text
LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $$
DECLARE st text;
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'not authenticated'; END IF;
  IF p_to = auth.uid() THEN RAISE EXCEPTION 'not allowed'; END IF;
  IF NOT EXISTS (SELECT 1 FROM profiles WHERE id = p_to) THEN RAISE EXCEPTION 'no user'; END IF;
  st := friend_state(p_to);
  IF st = 'friends' THEN RETURN 'friends'; END IF;
  IF st = 'sent' THEN RETURN 'sent'; END IF;
  IF st = 'received' THEN
    UPDATE friendships SET status = 'accepted' WHERE requester = p_to AND addressee = auth.uid();
    RETURN 'friends';
  END IF;
  INSERT INTO friendships(requester, addressee) VALUES (auth.uid(), p_to);
  RETURN 'sent';
END $$;

CREATE OR REPLACE FUNCTION public.friend_respond(p_from uuid, p_accept boolean) RETURNS text
LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $$
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'not authenticated'; END IF;
  IF NOT EXISTS (SELECT 1 FROM friendships WHERE requester = p_from AND addressee = auth.uid() AND status = 'pending') THEN
    RAISE EXCEPTION 'no request';
  END IF;
  IF p_accept THEN
    UPDATE friendships SET status = 'accepted' WHERE requester = p_from AND addressee = auth.uid();
    RETURN 'friends';
  END IF;
  DELETE FROM friendships WHERE requester = p_from AND addressee = auth.uid() AND status = 'pending';
  RETURN 'none';
END $$;

-- إزالة صديق أو إلغاء طلب أرسلته
CREATE OR REPLACE FUNCTION public.friend_remove(p_id uuid) RETURNS void
LANGUAGE sql SECURITY DEFINER SET search_path TO 'public' AS $$
  DELETE FROM friendships
  WHERE ((requester = auth.uid() AND addressee = p_id) OR (requester = p_id AND addressee = auth.uid()))
    AND (status = 'accepted' OR requester = auth.uid());
$$;

CREATE OR REPLACE FUNCTION public.my_friends()
RETURNS TABLE(id uuid, name text, username text, num bigint, avatar_url text, last_seen timestamptz)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $$
  SELECT p.id, p.name, p.username, p.num, p.avatar_url,
         (SELECT max(m.last_seen) FROM room_members m WHERE m.user_id = p.id)
  FROM friendships f
  JOIN profiles p ON p.id = CASE WHEN f.requester = auth.uid() THEN f.addressee ELSE f.requester END
  WHERE f.status = 'accepted' AND (f.requester = auth.uid() OR f.addressee = auth.uid())
  ORDER BY p.name;
$$;

CREATE OR REPLACE FUNCTION public.my_friend_requests()
RETURNS TABLE(id uuid, name text, username text, num bigint, avatar_url text, created_at timestamptz)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $$
  SELECT p.id, p.name, p.username, p.num, p.avatar_url, f.created_at
  FROM friendships f JOIN profiles p ON p.id = f.requester
  WHERE f.addressee = auth.uid() AND f.status = 'pending'
  ORDER BY f.created_at DESC;
$$;

-- ترتيب الثروة: مجموع الماسات المُهداة (اليوم بتوقيت بغداد أو الإجمالي)
CREATE OR REPLACE FUNCTION public.wealth_top(p_period text DEFAULT 'day')
RETURNS TABLE(user_id uuid, name text, avatar_url text, gems bigint, rank int, vip_level int, sel_frame text, frame_url text)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $$
  SELECT s.from_id, p.name, p.avatar_url, s.t, (row_number() OVER (ORDER BY s.t DESC))::int,
         coalesce(p.vip_level, 0), p.sel_frame, p.frame_url
  FROM (SELECT l.from_id, sum(l.gems)::bigint AS t FROM gift_log l
        WHERE p_period <> 'day' OR l.created_at >= (date_trunc('day', now() AT TIME ZONE 'Asia/Baghdad') AT TIME ZONE 'Asia/Baghdad')
        GROUP BY l.from_id ORDER BY t DESC LIMIT 3) s
  JOIN profiles p ON p.id = s.from_id
  ORDER BY s.t DESC;
$$;

-- الغرفة المباشرة الحالية للمستخدم (مضيف أو متواجد)
CREATE OR REPLACE FUNCTION public.user_room(p_id uuid)
RETURNS TABLE(id uuid, title text, topic text, host_id uuid, host_avatar text)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $$
  SELECT r.id, r.title, r.topic, r.host_id, p.avatar_url
  FROM rooms r JOIN profiles p ON p.id = r.host_id
  WHERE r.is_live AND (r.host_id = p_id OR EXISTS (
        SELECT 1 FROM room_members m WHERE m.room_id = r.id AND m.user_id = p_id AND m.last_seen > now() - interval '60 seconds'))
  ORDER BY (r.host_id = p_id) DESC, r.created_at DESC LIMIT 1;
$$;

REVOKE ALL ON FUNCTION public.friend_state(uuid), public.friend_request(uuid), public.friend_respond(uuid, boolean), public.friend_remove(uuid),
  public.my_friends(), public.my_friend_requests(), public.wealth_top(text), public.user_room(uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.friend_state(uuid), public.friend_request(uuid), public.friend_respond(uuid, boolean), public.friend_remove(uuid),
  public.my_friends(), public.my_friend_requests(), public.wealth_top(text), public.user_room(uuid) TO authenticated;
