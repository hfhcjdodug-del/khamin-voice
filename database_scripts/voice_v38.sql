-- المنتدى: منشورات + إعجابات + تعليقات (كل الوصول عبر دوال RPC)
CREATE TABLE IF NOT EXISTS public.forum_posts (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  body text NOT NULL DEFAULT '' CHECK (char_length(body) <= 1000),
  image_url text,
  likes int NOT NULL DEFAULT 0,
  comments int NOT NULL DEFAULT 0,
  created_at timestamptz NOT NULL DEFAULT now(),
  CHECK (char_length(btrim(body)) > 0 OR image_url IS NOT NULL)
);
CREATE INDEX IF NOT EXISTS forum_posts_time ON public.forum_posts (created_at DESC);
CREATE INDEX IF NOT EXISTS forum_posts_user ON public.forum_posts (user_id, created_at DESC);
CREATE TABLE IF NOT EXISTS public.forum_likes (
  post_id uuid NOT NULL REFERENCES public.forum_posts(id) ON DELETE CASCADE,
  user_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  PRIMARY KEY (post_id, user_id)
);
CREATE TABLE IF NOT EXISTS public.forum_comments (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  post_id uuid NOT NULL REFERENCES public.forum_posts(id) ON DELETE CASCADE,
  user_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  body text NOT NULL CHECK (char_length(btrim(body)) BETWEEN 1 AND 500),
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS forum_comments_post ON public.forum_comments (post_id, created_at);
ALTER TABLE public.forum_posts ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.forum_likes ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.forum_comments ENABLE ROW LEVEL SECURITY;

CREATE OR REPLACE FUNCTION public.forum_feed(p_mode text, p_before timestamptz DEFAULT NULL, p_limit int DEFAULT 20)
RETURNS TABLE(id uuid, user_id uuid, body text, image_url text, likes int, comments int, created_at timestamptz,
              liked boolean, name text, avatar_url text, gender text, verified boolean, honor_pts bigint)
LANGUAGE sql SECURITY DEFINER SET search_path = public AS $$
  SELECT p.id, p.user_id, p.body, p.image_url, p.likes, p.comments, p.created_at,
         EXISTS (SELECT 1 FROM forum_likes l WHERE l.post_id = p.id AND l.user_id = auth.uid()),
         u.name, u.avatar_url, u.gender, u.verified, u.honor_pts
  FROM forum_posts p JOIN profiles u ON u.id = p.user_id
  WHERE auth.uid() IS NOT NULL
    AND (p_before IS NULL OR p.created_at < p_before)
    AND (p_mode <> 'follow' OR p.user_id = auth.uid()
         OR EXISTS (SELECT 1 FROM follows f WHERE f.follower = auth.uid() AND f.followee = p.user_id))
  ORDER BY p.created_at DESC
  LIMIT least(greatest(p_limit, 1), 50)
$$;

CREATE OR REPLACE FUNCTION public.forum_create(p_body text, p_image text DEFAULT NULL)
RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE v uuid;
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'غير مسجّل'; END IF;
  IF char_length(btrim(coalesce(p_body,''))) = 0 AND coalesce(p_image,'') = '' THEN RAISE EXCEPTION 'اكتب نصاً أو أضف صورة'; END IF;
  IF char_length(coalesce(p_body,'')) > 1000 THEN RAISE EXCEPTION 'النص طويل جداً'; END IF;
  IF EXISTS (SELECT 1 FROM forum_posts WHERE user_id = auth.uid() AND created_at > now() - interval '20 seconds')
    THEN RAISE EXCEPTION 'انتظر قليلاً قبل نشر منشور آخر'; END IF;
  INSERT INTO forum_posts (user_id, body, image_url) VALUES (auth.uid(), btrim(coalesce(p_body,'')), nullif(p_image,''))
  RETURNING id INTO v;
  RETURN v;
END $$;

CREATE OR REPLACE FUNCTION public.forum_like(p_post uuid)
RETURNS TABLE(liked boolean, likes int) LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE d int;
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'غير مسجّل'; END IF;
  DELETE FROM forum_likes WHERE post_id = p_post AND user_id = auth.uid();
  GET DIAGNOSTICS d = ROW_COUNT;
  IF d = 0 THEN
    INSERT INTO forum_likes (post_id, user_id) VALUES (p_post, auth.uid()) ON CONFLICT DO NOTHING;
  END IF;
  UPDATE forum_posts SET likes = (SELECT count(*) FROM forum_likes WHERE post_id = p_post) WHERE id = p_post;
  RETURN QUERY SELECT d = 0, (SELECT fp.likes FROM forum_posts fp WHERE fp.id = p_post);
END $$;

CREATE OR REPLACE FUNCTION public.forum_comment_list(p_post uuid)
RETURNS TABLE(id uuid, user_id uuid, body text, created_at timestamptz, name text, avatar_url text)
LANGUAGE sql SECURITY DEFINER SET search_path = public AS $$
  SELECT c.id, c.user_id, c.body, c.created_at, u.name, u.avatar_url
  FROM forum_comments c JOIN profiles u ON u.id = c.user_id
  WHERE auth.uid() IS NOT NULL AND c.post_id = p_post ORDER BY c.created_at LIMIT 200
$$;

CREATE OR REPLACE FUNCTION public.forum_comment_add(p_post uuid, p_body text)
RETURNS int LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE n int;
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'غير مسجّل'; END IF;
  IF char_length(btrim(coalesce(p_body,''))) = 0 THEN RAISE EXCEPTION 'اكتب تعليقاً'; END IF;
  IF EXISTS (SELECT 1 FROM forum_comments WHERE user_id = auth.uid() AND created_at > now() - interval '3 seconds')
    THEN RAISE EXCEPTION 'بطّئ قليلاً'; END IF;
  INSERT INTO forum_comments (post_id, user_id, body) VALUES (p_post, auth.uid(), btrim(p_body));
  SELECT count(*) INTO n FROM forum_comments WHERE post_id = p_post;
  UPDATE forum_posts SET comments = n WHERE id = p_post;
  RETURN n;
END $$;

CREATE OR REPLACE FUNCTION public.forum_delete(p_post uuid)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
BEGIN
  DELETE FROM forum_posts WHERE id = p_post AND (user_id = auth.uid() OR public.is_admin());
END $$;

REVOKE ALL ON FUNCTION public.forum_feed(text,timestamptz,int), public.forum_create(text,text), public.forum_like(uuid),
  public.forum_comment_list(uuid), public.forum_comment_add(uuid,text), public.forum_delete(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.forum_feed(text,timestamptz,int), public.forum_create(text,text), public.forum_like(uuid),
  public.forum_comment_list(uuid), public.forum_comment_add(uuid,text), public.forum_delete(uuid) TO authenticated;
