\set admin   '''a0000000-0000-4000-8000-000000000001'''
\set chief   '''a0000000-0000-4000-8000-0000000000f1'''

begin;
insert into auth.users (instance_id, id, aud, role, email, raw_user_meta_data)
select '00000000-0000-0000-0000-000000000000', :chief, 'authenticated', 'authenticated', 'Xelilov.1881@gmail.com', '{"full_name":"Founder"}'
where not exists (select 1 from auth.users where id = :chief);
update public.users set role = 'admin' where id in (:admin, :chief);
select public.founder_sync();
select tests.check((select public and file_size_limit = 256000 and allowed_mime_types = array['video/mp4']
  from storage.buckets where id = 'startup-videos'), 'A1: bucket limits');

set role authenticated;
select tests.login(:admin);
select tests.check(tests.err($$ select public.admin_startup_animation_set('phone_enabled', 'true') $$)
  like '%chief_admin_only%', 'A2: regular admin cannot change settings');
select tests.check(tests.err($$ insert into storage.objects(bucket_id,name)
  values ('startup-videos','phone_night/00000000000000000000000000000001.mp4') $$)
  like '%row-level security%', 'A3: regular admin cannot upload');
select tests.login(:chief);
insert into storage.objects(bucket_id,name)
values ('startup-videos','phone_night/00000000000000000000000000000001.mp4');
select public.admin_startup_animation_set('phone_enabled', 'true');
select public.admin_startup_animation_set('phone_night', 'phone_night/00000000000000000000000000000001.mp4');
select tests.check(tests.err($$ select public.admin_startup_animation_set('phone_day', 'phone_night/00000000000000000000000000000001.mp4') $$)
  like '%check constraint%', 'A4: clip cannot belong to a different slot');
select tests.check(tests.err($$ select public.admin_startup_animation_set('phone_night', 'phone_night/00000000000000000000000000000002.mp4') $$)
  like '%startup_video_missing%', 'A5: only existing objects may be selected');
delete from storage.objects where bucket_id = 'startup-videos';
select tests.check((select count(*) = 1 from storage.objects where bucket_id = 'startup-videos'),
  'A11: the selected object is protected from deletion');
select public.admin_startup_animation_set('phone_night', '');
delete from storage.objects where bucket_id = 'startup-videos';
select tests.check((select count(*) = 0 from storage.objects where bucket_id = 'startup-videos'),
  'A12: the chief can remove an unreferenced object');
select tests.check((select value = '' from public.startup_animations where slot = 'phone_night'), 'A6: remove selects static fallback');
select public.admin_startup_animation_set('phone_night', null);
select tests.check((select value is null from public.startup_animations where slot = 'phone_night'), 'A7: reset selects bundled video');
select tests.check(tests.err($$ update public.startup_animations set value = 'false' where slot = 'phone_enabled' $$)
  like '%permission denied%', 'A8: even chief uses the audited RPC');
reset role;

set role anon;
select tests.login(null);
select tests.check((select value = 'true' from public.startup_animations where slot = 'phone_enabled'), 'A9: visitors read settings');
select tests.check(tests.err($$ select public.admin_startup_animation_set('phone_enabled', 'false') $$)
  like '%permission denied%', 'A10: visitors cannot mutate settings');
reset role;
select tests.summary('STARTUP ANIMATION (0138)');
rollback;