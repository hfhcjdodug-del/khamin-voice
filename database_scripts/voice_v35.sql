ALTER TABLE public.rooms ALTER COLUMN bg_preset SET DEFAULT 'night';
UPDATE public.rooms SET bg_preset='night' WHERE bg_preset='violet' AND (bg_url IS NULL OR bg_url='');
