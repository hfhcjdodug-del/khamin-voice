-- v27: سجل أخطاء التطبيق (للتشخيص). التطبيق يرسل أخطاءه ونقاط تتبّع قصيرة إلى هنا.
CREATE TABLE IF NOT EXISTS public.client_logs (
  id bigserial PRIMARY KEY,
  user_id uuid,
  created_at timestamptz NOT NULL DEFAULT now(),
  tag text,
  msg text
);
CREATE INDEX IF NOT EXISTS client_logs_created ON public.client_logs (created_at DESC);
ALTER TABLE public.client_logs ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.client_logs FROM anon, authenticated;

CREATE OR REPLACE FUNCTION public.client_log(p_tag text, p_msg text) RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
BEGIN
  IF auth.uid() IS NULL THEN RETURN; END IF;
  IF (SELECT count(*) FROM client_logs WHERE user_id = auth.uid() AND created_at > now() - interval '1 minute') >= 60 THEN
    RETURN;
  END IF;
  INSERT INTO client_logs(user_id, tag, msg) VALUES (auth.uid(), left(coalesce(p_tag, ''), 40), left(coalesce(p_msg, ''), 800));
  IF random() < 0.02 THEN
    DELETE FROM client_logs WHERE created_at < now() - interval '7 days';
  END IF;
END $$;
REVOKE ALL ON FUNCTION public.client_log(text, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.client_log(text, text) TO authenticated;
