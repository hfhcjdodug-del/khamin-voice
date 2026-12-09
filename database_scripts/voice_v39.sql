-- منشورات مستخدم معيّن (لتبويب «منشورات» في الملف الشخصي)
CREATE OR REPLACE FUNCTION public.forum_user_posts(p_user uuid, p_limit int DEFAULT 20)
RETURNS TABLE(id uuid, body text, image_url text, likes int, comments int, created_at timestamptz)
LANGUAGE sql SECURITY DEFINER SET search_path = public AS $$
  SELECT p.id, p.body, p.image_url, p.likes, p.comments, p.created_at
  FROM forum_posts p WHERE auth.uid() IS NOT NULL AND p.user_id = p_user
  ORDER BY p.created_at DESC LIMIT least(greatest(p_limit,1),50)
$$;
REVOKE ALL ON FUNCTION public.forum_user_posts(uuid,int) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.forum_user_posts(uuid,int) TO authenticated;
