-- UTEP REKLAM — notices (0143, owner 04.12.2026): a new job → "<company>
-- +amount AZN" to the company's owner and the Baş admin (never to the one who
-- wrote it); a debt paid by the worker → the owner (0141) and the Baş admin
-- once each. The job and the debt are saved as before. Rolled back.
\set worker '''a0000000-0000-4000-8000-000000000012'''
\set owner  '''a0000000-0000-4000-8000-000000000013'''
\set chief  '''a0000000-0000-4000-8000-0000000000f1'''

begin;
reset role;
insert into auth.users (instance_id, id, aud, role, email, raw_user_meta_data) values
  ('00000000-0000-0000-0000-000000000000', :chief, 'authenticated', 'authenticated', 'Xelilov.1881@gmail.com', '{"full_name":"Founder","role":"cargo_owner"}')
  on conflict (id) do nothing;
update public.users set role = 'admin' where id = :chief;
select public.founder_sync();
create temp table t (k text primary key, id uuid) on commit drop;
grant all on t to authenticated;

set role authenticated;
select tests.login(:chief);
insert into t values ('c', public.adbiz_admin_company_save(null, 'Neuro Reklam', 235));
select public.adbiz_admin_member_set(:worker, (select id from t where k = 'c'), 'worker');
select public.adbiz_admin_member_set(:owner, (select id from t where k = 'c'), 'owner');

-- The worker writes a 20 AZN job.
select tests.login(:worker);
insert into t values ('d', public.adbiz_open_day());
insert into t values ('e', public.adbiz_add_entry((select id from t where k = 'd'), 'Banner', 20, 'c1430000-0000-4000-8000-000000000001'));
reset role;
select tests.check((select count(*) = 1 from public.adbiz_entries where id = (select id from t where k = 'e')), 'N1 the job is saved');
select tests.check((select count(*) = 1 from public.notifications where user_id = :owner and type = 'adbiz_entry_new'
                    and title = 'Neuro Reklam +20 AZN' and data ->> 'company_id' = (select id::text from t where k = 'c')),
  'N2 the owner: "Neuro Reklam +20 AZN"');
select tests.check((select count(*) = 1 from public.notifications where user_id = :chief and type = 'adbiz_entry_new'),
  'N3 the Baş admin too');
select tests.check((select count(*) = 0 from public.notifications where user_id = :worker and type = 'adbiz_entry_new'),
  'N4 nothing to the worker himself');

-- The owner writes one: the Baş admin is told, the owner is not.
set role authenticated;
select tests.login(:owner);
select public.adbiz_add_entry((select id from t where k = 'd'), 'Stiker', 12.5, 'c1430000-0000-4000-8000-000000000002');
reset role;
select tests.check((select count(*) = 1 from public.notifications where user_id = :owner and type = 'adbiz_entry_new'),
  'N5 no notice to the owner for his own job');
select tests.check((select count(*) = 1 from public.notifications where user_id = :chief and type = 'adbiz_entry_new'
                    and title = 'Neuro Reklam +12.50 AZN'), 'N6 the Baş admin: +12.50 AZN');

-- The worker pays a debt off: the owner and the Baş admin once each.
set role authenticated;
select tests.login(:worker);
insert into t values ('b', public.adbiz_debt_add(:worker, 'volvo dayı', 100, null, '+994771078927'));
select public.adbiz_debt_delete((select id from t where k = 'b'), 'nağd verdi');
reset role;
select tests.check((select count(*) = 1 from public.notifications where user_id = :owner and type = 'adbiz_debt_paid'),
  'N7 the owner: one paid-debt notice');
select tests.check((select count(*) = 1 from public.notifications where user_id = :chief and type = 'adbiz_debt_paid'
                    and data ->> 'note' = 'nağd verdi' and data ->> 'company' = 'Neuro Reklam'),
  'N8 the Baş admin: one paid-debt notice with the note');
select tests.check((select deleted_at is not null from public.adbiz_debts where id = (select id from t where k = 'b')),
  'N9 the debt is still deleted as before');

select tests.summary('UTEP REKLAM — BILDIRIŞLƏR');
rollback;
