-- 0159: the day start-up logo — a fourth place, the same rules as 0124. Rolled back.
\set admin   '''a0000000-0000-4000-8000-000000000001'''
\set chief   '''a0000000-0000-4000-8000-0000000000f1'''

begin;
reset role;
insert into auth.users (instance_id, id, aud, role, email, raw_user_meta_data)
select '00000000-0000-0000-0000-000000000000', :chief, 'authenticated', 'authenticated', 'Xelilov.1881@gmail.com', '{"full_name":"Founder"}'
where not exists (select 1 from auth.users where id = :chief);
update public.users set role = 'admin' where id in (:admin, :chief);
select public.founder_sync();

set role authenticated;
select tests.login(:chief);
select public.admin_site_logo_set('splash', 'https://x.supabase.co/storage/v1/object/public/market-photos/a/night.png');
select public.admin_site_logo_set('splash_day', 'https://x.supabase.co/storage/v1/object/public/market-photos/a/day.png');
select tests.check((select url like '%/a/day.png' from public.site_logos where slot = 'splash_day')
                   and (select url like '%/a/night.png' from public.site_logos where slot = 'splash'),
  'D1 the Baş admin sets the day logo; the night one stays');
select tests.check(tests.err($$ select public.admin_site_logo_set('splash_night', 'https://x/a.png') $$) like '%invalid_slot%',
  'D2 only the four places');
select public.admin_site_logo_set('splash_day', null);
select tests.check((select url is null from public.site_logos where slot = 'splash_day'), 'D3 back to the built-in day logo');
select tests.login(:admin);
select tests.check(tests.err($$ select public.admin_site_logo_set('splash_day', 'https://x/a.png') $$) like '%chief_admin_only%',
  'D4 a plain admin cannot');
reset role;
select tests.check((select count(*) = 2 from public.admin_audit_log where action = 'site_logo.set' and entity_id = 'splash_day'),
  'D5 every change in the Audit Log');
set role anon;
select tests.login(null);
select tests.check((select count(*) = 1 from public.site_logos where slot = 'splash_day'), 'D6 a visitor reads it');
reset role;
select tests.summary('GÜNDÜZ YÜKLƏNMƏ LOQOSU (0159)');
rollback;
