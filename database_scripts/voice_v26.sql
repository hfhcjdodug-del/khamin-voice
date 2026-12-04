-- v26: إصلاح خروج الخصم عند بدء المباراة (سباق في المطابقة العشوائية)
-- شغّله مرة واحدة في Supabase SQL Editor.
--
-- السبب: لاعب بقي صفّه في طابور الانتظار بعد أن دخل مباراة، فجاء لاعب ثالث وطابقه،
-- و_create_match تُنهي كل مباريات اللاعبين فتنتهي المباراة الحالية للخصم.
-- الحل: (1) لا نطابق من لديه مباراة نشطة حديثة، (2) نحذف صفّ الطابور عند إيجاد مباراة،
-- (3) لا نُرجع مباراة نشطة قديمة (أكثر من دقيقتين) كأنها مباراة جديدة.

CREATE OR REPLACE FUNCTION public.quick_match(p_cat uuid) RETURNS uuid
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE me uuid := auth.uid(); mid uuid; other uuid;
BEGIN
  IF me IS NULL THEN RAISE EXCEPTION 'not authenticated'; END IF;

  -- مباراة نشطة أُنشئت للتوّ (خصمي طابقني قبل لحظات)
  SELECT id INTO mid FROM game_matches
   WHERE status = 'active' AND me IN (player1, player2) AND created_at > now() - interval '2 minutes'
   ORDER BY created_at DESC LIMIT 1;
  IF mid IS NOT NULL THEN
    DELETE FROM game_queue WHERE user_id = me;
    RETURN mid;
  END IF;

  IF NOT public._can_play(me) THEN RAISE EXCEPTION 'no rounds'; END IF;

  SELECT q.user_id INTO other FROM game_queue q
   WHERE q.user_id <> me AND q.category_id IS NOT DISTINCT FROM p_cat
     AND q.created_at > now() - interval '10 seconds'
     AND NOT EXISTS (SELECT 1 FROM game_matches m
                      WHERE m.status = 'active' AND q.user_id IN (m.player1, m.player2)
                        AND m.created_at > now() - interval '2 minutes')
   ORDER BY q.created_at LIMIT 1 FOR UPDATE SKIP LOCKED;
  IF other IS NOT NULL THEN
    DELETE FROM game_queue WHERE user_id IN (me, other);
    RETURN public._create_match(other, me, p_cat);
  END IF;

  INSERT INTO game_queue(user_id, category_id, created_at) VALUES (me, p_cat, now())
  ON CONFLICT (user_id) DO UPDATE SET category_id = EXCLUDED.category_id, created_at = now();
  RETURN NULL;
END $$;

-- تنظيف أي صفوف طابور عالقة للاعبين داخل مباراة نشطة
DELETE FROM public.game_queue q
 WHERE EXISTS (SELECT 1 FROM public.game_matches m
                WHERE m.status = 'active' AND q.user_id IN (m.player1, m.player2));

REVOKE ALL ON FUNCTION public.quick_match(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.quick_match(uuid) TO authenticated;
