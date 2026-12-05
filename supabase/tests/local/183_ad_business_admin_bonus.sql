-- UTEP REKLAM — 0151 (owner, 05.12.2026): the Baş admin sets a worker's
-- bonus in İşçi maaşları, can take it back while it is open; the worker
-- presses "Bonusu götür" and it joins his account ("Hesabda yığılıb"); it
-- stays in the kassa until "Ödənildi", then leaves it once. Rolled back.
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
insert into t values ('c', public.adbiz_admin_company_save(null, 'Admin Bonus Reklam', 235));
select public.adbiz_admin_member_set(:worker, (select id from t where k = 'c'), 'worker');
select public.adbiz_admin_member_set(:owner, (select id from t where k = 'c'), 'owner');
insert into n values ('k0', (public.adbiz_kassa_detail(:worker) ->> 'amount')::numeric);

-- Only the Baş admin sets / removes it.
select tests.login(:owner);
select tests.check(tests.err(format('select public.adbiz_admin_bonus_set(%L, 100)', :worker)) like '%not_allowed%',
  'A1 the owner cannot set a bonus');
select tests.login(:worker);
select tests.check(tests.err(format('select public.adbiz_admin_bonus_set(%L, 100)', :worker)) like '%not_allowed%',
  'A2 the worker cannot set a bonus');
select tests.check(public.adbiz_admin_bonus_take() = 0, 'A3 nothing to take yet');
select tests.login(:chief);
select tests.check(tests.err(format('select public.adbiz_admin_bonus_set(%L, 0)', :worker)) like '%invalid_argument%',
  'A4 a zero bonus is refused');
select public.adbiz_admin_bonus_set(:worker, 50);
select public.adbiz_admin_bonus_set(:worker, 100);
reset role;
select tests.check((select count(*) = 1 from public.adbiz_admin_bonuses where user_id = :worker and taken_at is null and removed_at is null)
                   and (select amount = 100 from public.adbiz_admin_bonuses where user_id = :worker and removed_at is null),
  'A5 one open bonus, changed to 100');
set role authenticated;
select tests.login(:chief);
select tests.check((select (r ->> 'admin_open')::numeric = 100 and (r ->> 'bonus_balance')::numeric = 0
                      from jsonb_array_elements(public.adbiz_kassa((select id from t where k = 'c')) -> 'rows') r
                     where r ->> 'user_id' = :worker), 'A6 the panel shows the open bonus, not yet in the account');

-- Removed while open: gone, nothing to take.
select public.adbiz_admin_bonus_remove(:worker);
select tests.login(:worker);
select tests.check(public.adbiz_bonus() -> 'admin_open' = 'null'::jsonb and public.adbiz_admin_bonus_take() = 0,
  'A7 a removed bonus cannot be taken');

-- Set again, the worker takes it: it joins the account, stays in the kassa.
select tests.login(:chief);
select public.adbiz_admin_bonus_set(:worker, 100);
select tests.login(:worker);
select tests.check((public.adbiz_bonus() ->> 'admin_open')::numeric = 100, 'A8 the worker sees the bonus');
select tests.check(public.adbiz_admin_bonus_take() = 100, 'A9 taken: 100');
select tests.check(public.adbiz_admin_bonus_take() = 0, 'A10 a second tap takes nothing');
select tests.check((public.adbiz_bonus() ->> 'balance')::numeric = 100
                   and (public.adbiz_bonus() ->> 'admin_taken')::numeric = 100
                   and public.adbiz_bonus() -> 'admin_open' = 'null'::jsonb, 'A11 it joined the account');
select tests.login(:chief);
select public.adbiz_admin_bonus_remove(:worker);
select tests.check((public.adbiz_bonus(:worker) ->> 'balance')::numeric = 100, 'A12 a taken bonus is not removed');
select tests.check((public.adbiz_kassa_detail(:worker) ->> 'amount')::numeric = (select v from n where k = 'k0'),
  'A13 not paid yet = still in the kassa');

-- "Ödənildi": out of the kassa once, the account starts from 0.
select tests.login(:owner);
select tests.check(tests.err(format('select public.adbiz_bonus_pay(%L)', :worker)) like '%not_allowed%',
  'A14 the owner cannot pay it out');
select tests.login(:chief);
select tests.check(public.adbiz_bonus_pay(:worker) = 100, 'A15 paid 100');
select tests.check(public.adbiz_bonus_pay(:worker) = 0, 'A16 a second tap pays nothing');
select tests.check((public.adbiz_kassa_detail(:worker) ->> 'amount')::numeric = (select v from n where k = 'k0') - 100
                   and (public.adbiz_bonus(:worker) ->> 'balance')::numeric = 0,
  'A17 paid: out of the kassa, the account is 0');
reset role;
select tests.check((select count(*) = 1 from public.adbiz_admin_bonuses where user_id = :worker and payout_id is not null)
                   and (select count(*) = 1 from public.adbiz_admin_bonuses where user_id = :worker and removed_at is not null),
  'A18 history kept (one paid, one removed)');
select tests.check((select count(*) = 2 from public.adbiz_audit where action = 'admin_bonus.remove' or action = 'admin_bonus.take')
                   and (select count(*) = 3 from public.adbiz_audit where action = 'admin_bonus.set'),
  'A19 every change audited');
select tests.check(has_table_privilege('authenticated', 'public.adbiz_admin_bonuses', 'select') = false,
  'A20 no direct reads / writes');

select tests.summary('UTEP REKLAM — ADMİN BONUSU');
rollback;
