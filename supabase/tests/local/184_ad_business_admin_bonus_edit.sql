-- UTEP REKLAM — 0152 (owner, 05.12.2026): the Baş admin edits / deletes a
-- bonus not paid yet — also one the worker already took (it leaves his
-- account); a paid one is never changed. Rolled back.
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
create temp table n (k text primary key, v numeric) on commit drop;
grant all on t, n to authenticated;

set role authenticated;
select tests.login(:chief);
insert into t values ('c', public.adbiz_admin_company_save(null, 'Bonus Edit Reklam', 235));
select public.adbiz_admin_member_set(:worker, (select id from t where k = 'c'), 'worker');
select public.adbiz_admin_member_set(:owner, (select id from t where k = 'c'), 'owner');
insert into n values ('k0', (public.adbiz_kassa_detail(:worker) ->> 'amount')::numeric);

-- A taken bonus (in the account) and a paid one.
select public.adbiz_admin_bonus_set(:worker, 40);
select tests.login(:worker);
select public.adbiz_admin_bonus_take();
select tests.login(:chief);
select public.adbiz_bonus_pay(:worker);
select public.adbiz_admin_bonus_set(:worker, 100);
select tests.login(:worker);
select public.adbiz_admin_bonus_take();
select tests.login(:chief);
select public.adbiz_admin_bonus_set(:worker, 50);   -- open, not taken
select tests.check(jsonb_array_length(public.adbiz_admin_bonus_list(:worker)) = 2,
  'E1 the list: the taken one and the open one, not the paid one');
select tests.check((public.adbiz_bonus(:worker) ->> 'balance')::numeric = 100, 'E2 the account holds the taken 100');

-- Only the Baş admin.
select tests.login(:owner);
select tests.check(tests.err(format('select public.adbiz_admin_bonus_list(%L)', :worker)) like '%not_allowed%', 'E3 the owner cannot list');
reset role;
insert into t select 'taken', id from public.adbiz_admin_bonuses where user_id = :worker and taken_at is not null and payout_id is null and removed_at is null;
insert into t select 'paid', id from public.adbiz_admin_bonuses where user_id = :worker and payout_id is not null;
insert into t select 'open', id from public.adbiz_admin_bonuses where user_id = :worker and taken_at is null and removed_at is null;
set role authenticated;
select tests.login(:worker);
select tests.check(tests.err(format('select public.adbiz_admin_bonus_delete(%L)', (select id from t where k = 'taken'))) like '%not_allowed%',
  'E4 the worker cannot delete');

-- Edit, delete.
select tests.login(:chief);
select tests.check(tests.err(format('select public.adbiz_admin_bonus_edit(%L, 0)', (select id from t where k = 'taken'))) like '%invalid_argument%',
  'E5 zero refused');
select public.adbiz_admin_bonus_edit((select id from t where k = 'taken'), 70);
select tests.check((public.adbiz_bonus(:worker) ->> 'balance')::numeric = 70, 'E6 edited: the account holds 70');
select public.adbiz_admin_bonus_delete((select id from t where k = 'taken'));
select tests.check((public.adbiz_bonus(:worker) ->> 'balance')::numeric = 0, 'E7 deleted: out of the account');
select public.adbiz_admin_bonus_delete((select id from t where k = 'open'));
select tests.check(public.adbiz_bonus(:worker) -> 'admin_open' = 'null'::jsonb
                   and jsonb_array_length(public.adbiz_admin_bonus_list(:worker)) = 0, 'E8 the open one deleted too');
select tests.check(tests.err(format('select public.adbiz_admin_bonus_delete(%L)', (select id from t where k = 'paid'))) like '%not_found%'
                   and tests.err(format('select public.adbiz_admin_bonus_edit(%L, 5)', (select id from t where k = 'paid'))) like '%not_found%',
  'E9 a paid bonus is never changed');
select tests.check(tests.err(format('select public.adbiz_admin_bonus_delete(%L)', (select id from t where k = 'taken'))) like '%not_found%',
  'E10 a second delete changes nothing');
select tests.check((public.adbiz_kassa_detail(:worker) ->> 'amount')::numeric = (select v from n where k = 'k0') - 40,
  'E11 the kassa: only the paid 40 left it');
reset role;
select tests.check((select count(*) = 3 from public.adbiz_admin_bonuses where user_id = :worker), 'E12 every row kept');
select tests.check((select count(*) = 1 from public.adbiz_audit where action = 'admin_bonus.edit')
                   and (select count(*) = 2 from public.adbiz_audit where action = 'admin_bonus.delete'), 'E13 audited');

select tests.summary('UTEP REKLAM — BONUS REDAKTƏ / SİL');
rollback;
