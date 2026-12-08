-- مستوى الشرف: نقاط من الدعم (ماسة = نقطة) + نشاط (ساعة = نقطة، حتى 10 يومياً)
ALTER TABLE public.profiles ADD COLUMN IF NOT EXISTS honor_pts bigint NOT NULL DEFAULT 0;

CREATE TABLE IF NOT EXISTS public.honor_active (
  user_id uuid PRIMARY KEY REFERENCES public.profiles(id) ON DELETE CASCADE,
  day date NOT NULL,
  secs integer NOT NULL DEFAULT 0,
  last_tick timestamptz
);
ALTER TABLE public.honor_active ENABLE ROW LEVEL SECURITY;

CREATE OR REPLACE FUNCTION public.honor_gift_trg() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $$
BEGIN
  UPDATE profiles SET honor_pts = honor_pts + NEW.gems WHERE id = NEW.from_id;
  RETURN NEW;
END $$;
DROP TRIGGER IF EXISTS honor_gift ON public.gift_log;
CREATE TRIGGER honor_gift AFTER INSERT ON public.gift_log FOR EACH ROW EXECUTE FUNCTION public.honor_gift_trg();

-- يُستدعى كل دقيقة والتطبيق مفتوح؛ الخادم يحسب الزمن الفعلي ولا يقبل أكثر من دقيقتين لكل نداء
CREATE OR REPLACE FUNCTION public.honor_tick() RETURNS bigint
LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $$
DECLARE d date := (now() AT TIME ZONE 'Asia/Baghdad')::date; a honor_active%ROWTYPE; add_s int; nb int; na int;
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'not authenticated'; END IF;
  INSERT INTO honor_active(user_id, day, secs, last_tick) VALUES (auth.uid(), d, 0, now()) ON CONFLICT DO NOTHING;
  SELECT * INTO a FROM honor_active WHERE user_id = auth.uid() FOR UPDATE;
  IF a.day <> d THEN a.day := d; a.secs := 0; a.last_tick := NULL; END IF;
  add_s := CASE WHEN a.last_tick IS NULL THEN 0
                ELSE least(120, greatest(0, extract(epoch FROM now() - a.last_tick)::int)) END;
  nb := least(10, a.secs / 3600);
  a.secs := least(36000, a.secs + add_s);
  na := least(10, a.secs / 3600);
  UPDATE honor_active SET day = a.day, secs = a.secs, last_tick = now() WHERE user_id = auth.uid();
  IF na > nb THEN UPDATE profiles SET honor_pts = honor_pts + (na - nb) WHERE id = auth.uid(); END IF;
  RETURN (SELECT honor_pts FROM profiles WHERE id = auth.uid());
END $$;

CREATE OR REPLACE FUNCTION public.honor_of(p_id uuid) RETURNS bigint
LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $$
  SELECT coalesce((SELECT honor_pts FROM profiles WHERE id = p_id), 0);
$$;

REVOKE ALL ON FUNCTION public.honor_tick(), public.honor_of(uuid), public.honor_gift_trg() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.honor_tick(), public.honor_of(uuid) TO authenticated;

-- نقاط الهدايا السابقة للمُهدين الحاليين
UPDATE public.profiles p SET honor_pts = s.t
FROM (SELECT from_id, sum(gems)::bigint AS t FROM public.gift_log GROUP BY from_id) s
WHERE s.from_id = p.id AND p.honor_pts = 0;
