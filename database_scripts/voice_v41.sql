-- v41: حذف الرسائل تلقائياً لتوفير المساحة (pg_cron)
-- رسائل الغرف: بعد ساعة. صور الغرف: بعد دقيقة (العميل يخفيها بعد 10 ثوانٍ). رسائل الأصدقاء: بعد 24 ساعة.
select cron.schedule('purge-room-messages', '*/5 * * * *', $$delete from public.room_messages where created_at < now() - interval '1 hour'$$);
select cron.schedule('purge-room-images', '* * * * *', $$delete from public.room_messages where image_url is not null and created_at < now() - interval '20 seconds'$$);
select cron.schedule('purge-dms', '*/10 * * * *', $$delete from public.dms where created_at < now() - interval '24 hours'$$);
