alter table public.settings add column whatsapp text default '59892222996';
update public.settings set whatsapp = '59892222996' where id = 1;
