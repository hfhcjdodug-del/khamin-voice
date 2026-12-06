-- v31: ألقاب المستخدم (دائمة) — ألقاب VIP الآن، ومفتوحة لألقاب مستقبلية
CREATE TABLE IF NOT EXISTS public.user_titles (
  user_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  code text NOT NULL,
  earned_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (user_id, code)
);
ALTER TABLE public.user_titles ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS user_titles_read ON public.user_titles;
CREATE POLICY user_titles_read ON public.user_titles FOR SELECT TO authenticated USING (true);
GRANT SELECT ON public.user_titles TO authenticated;

CREATE OR REPLACE FUNCTION public.vip_titles_grant() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $$
BEGIN
  IF COALESCE(NEW.vip_level, 0) > 0 THEN
    INSERT INTO public.user_titles(user_id, code)
    SELECT NEW.id, 'vip' || g FROM generate_series(1, NEW.vip_level) g
    ON CONFLICT DO NOTHING;
  END IF;
  RETURN NEW;
END $$;

DROP TRIGGER IF EXISTS trg_vip_titles ON public.profiles;
CREATE TRIGGER trg_vip_titles AFTER INSERT OR UPDATE OF vip_level ON public.profiles
FOR EACH ROW EXECUTE FUNCTION public.vip_titles_grant();

INSERT INTO public.user_titles(user_id, code)
SELECT p.id, 'vip' || g FROM public.profiles p, generate_series(1, 6) g
WHERE COALESCE(p.vip_level, 0) >= g
ON CONFLICT DO NOTHING;
