-- v40: إطارات الشرف — equip_item يقبل 'hon' (إطار المستوى الحالي) و 'hon:<رتبة>' (إطار الدرجة IV لرتبة مكتملة)
CREATE OR REPLACE FUNCTION public.equip_item(p_kind text, p_code text)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $function$
DECLARE
  uid uuid := auth.uid();
  pts bigint; idx int; tiers text[] := ARRAY['iron','bronze','silver','gold','goldpurple','platinum','diamond','royal','legend','united'];
  ti int;
BEGIN
  IF uid IS NULL THEN RAISE EXCEPTION 'not authenticated'; END IF;
  IF p_kind NOT IN ('frame','entry') THEN RAISE EXCEPTION 'bad type'; END IF;
  IF p_kind = 'frame' AND p_code IS NOT NULL AND (p_code = 'hon' OR p_code LIKE 'hon:%') THEN
    SELECT coalesce(honor_pts,0) INTO pts FROM profiles WHERE id = uid;
    idx := CASE WHEN pts < 5000 THEN -1 ELSE least(39, greatest(0, (pts / 25000)::int)) END;
    IF p_code = 'hon' THEN
      IF idx < 0 THEN RAISE EXCEPTION 'no honor rank'; END IF;
    ELSE
      ti := array_position(tiers, substr(p_code, 5));
      IF ti IS NULL OR idx < (ti - 1) * 4 + 3 THEN RAISE EXCEPTION 'rank not completed'; END IF;
    END IF;
  ELSIF p_code IS NOT NULL AND p_code <> 'none' THEN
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
END $function$;
