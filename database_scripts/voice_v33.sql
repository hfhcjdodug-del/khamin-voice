-- v33: ميزات VIP داخل الغرف: صور الدردشة (VIP 3+) ورفع الأغاني (VIP 4+)
ALTER TABLE public.room_messages ADD COLUMN IF NOT EXISTS image_url text;

CREATE OR REPLACE FUNCTION public.trg_rm_image() RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $$
BEGIN
  IF NEW.image_url IS NOT NULL THEN
    IF vip_active_level(NEW.user_id) < 3 THEN RAISE EXCEPTION 'vip level 3'; END IF;
    IF NEW.image_url NOT LIKE 'https://cbfbeovcawqkhkcumpzi.supabase.co/storage/v1/object/public/%' THEN RAISE EXCEPTION 'bad url'; END IF;
  END IF;
  RETURN NEW;
END $$;
DROP TRIGGER IF EXISTS rm_image_chk ON public.room_messages;
CREATE TRIGGER rm_image_chk BEFORE INSERT ON public.room_messages FOR EACH ROW EXECUTE FUNCTION public.trg_rm_image();

CREATE OR REPLACE FUNCTION public.trg_song_vip() RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $$
BEGIN
  IF vip_active_level(NEW.owner) < 4 THEN RAISE EXCEPTION 'vip level 4'; END IF;
  RETURN NEW;
END $$;
DROP TRIGGER IF EXISTS songs_vip_chk ON public.songs;
CREATE TRIGGER songs_vip_chk BEFORE INSERT ON public.songs FOR EACH ROW EXECUTE FUNCTION public.trg_song_vip();
