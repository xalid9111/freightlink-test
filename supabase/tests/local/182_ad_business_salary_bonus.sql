-- UTEP REKLAM — 0150 (owner, 05.12.2026): "Hər gün əlavə" 3 AZN + "Bazar
-- bonusu" 10 AZN go to the worker's account ("13 → 16 → 19"), stay in the
-- kassa until the Baş admin presses "Ödənildi", then leave it; the daily pay
-- (20, Sunday too) stays the worker's choice; old rates keep their meaning.
-- Rolled back.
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
create temp table dt (k text primary key, d date) on commit drop;
grant all on t, n, dt to authenticated;
-- 0153 (06.12.2026) pays every Sunday by itself from its start date; this
-- suite checks the 0150 rules of an opened Sunday, so the start is moved past
-- its dates inside this rolled-back transaction (test 185 checks 0153).
create or replace function public._adbiz_auto_sunday_from()
returns date language sql immutable as $$ select date '2100-01-01' $$;
-- The next Sunday after today, and the two days after it.
insert into dt values ('sun', public._adbiz_today() + (7 - extract(isodow from public._adbiz_today())::int)
                              + case when extract(isodow from public._adbiz_today()) = 7 then 7 else 0 end);

set role authenticated;
select tests.login(:chief);
insert into t values ('c', public.adbiz_admin_company_save(null, 'Bonus Reklam', 235));
select public.adbiz_admin_member_set(:worker, (select id from t where k = 'c'), 'worker');
select public.adbiz_admin_member_set(:owner, (select id from t where k = 'c'), 'owner');

-- An old-style rate (0144 form): Sunday pays 10, nothing is added.
select public.adbiz_salary_set(:owner, 20, 10);
reset role;
select tests.check(public._adbiz_salary_rate(:owner, (select d from dt where k = 'sun')) = 10
                   and public._adbiz_bonus_balance((select id from t where k = 'c'), :owner) = 0,
  'B1 an old rate keeps its meaning (Sunday 10, no account)');
set role authenticated;

-- Only the Baş admin sets the new rate.
select tests.login(:owner);
select tests.check(tests.err(format('select public.adbiz_salary_set2(%L, 20, 10, 3)', :worker)) like '%not_allowed%',
  'B2 the owner cannot set the salary');
select tests.login(:chief);
select public.adbiz_salary_set2(:worker, 20, 10, 3);
select tests.check(tests.err(format('select public.adbiz_salary_set2(%L, 20, 10, -1)', :worker)) like '%invalid_argument%',
  'B3 a negative extra is refused');
reset role;
select tests.check(public._adbiz_salary_rate(:worker, (select d from dt where k = 'sun')) = 20
                   and public._adbiz_salary_rate(:worker, (select d from dt where k = 'sun') + 1) = 20,
  'B4 new rate: the daily pay is 20 on Sunday too');
set role authenticated;
select tests.login(:chief);

insert into n values ('k0', (select (r ->> 'amount')::numeric + (r ->> 'salary')::numeric
                               from jsonb_array_elements(public.adbiz_kassa((select id from t where k = 'c')) -> 'rows') r
                              where r ->> 'user_id' = :worker));

-- The owner's example: Sunday 13, Monday 16, Tuesday 19.
reset role;
insert into public.adbiz_days (company_id, user_id, work_date, status, target)
  select (select id from t where k = 'c'), :worker, (select d from dt where k = 'sun'), 'open', 235;
set role authenticated;
select tests.login(:worker);
select tests.check((public.adbiz_bonus() ->> 'balance')::numeric = 13, 'B5 Sunday: 10 + 3 = 13');
reset role;
insert into public.adbiz_days (company_id, user_id, work_date, status, target)
  select (select id from t where k = 'c'), :worker, (select d from dt where k = 'sun') + 1, 'open', 235;
set role authenticated;
select tests.login(:worker);
select tests.check((public.adbiz_bonus() ->> 'balance')::numeric = 16, 'B6 Monday: 16');
reset role;
insert into public.adbiz_days (company_id, user_id, work_date, status, target)
  select (select id from t where k = 'c'), :worker, (select d from dt where k = 'sun') + 2, 'open', 235;
set role authenticated;
select tests.login(:worker);
select tests.check((public.adbiz_bonus() ->> 'balance')::numeric = 19
                   and jsonb_array_length(public.adbiz_bonus() -> 'days') = 3
                   and (public.adbiz_bonus() ->> 'extra')::numeric = 3, 'B7 Tuesday: 19, three days listed');
select tests.check(tests.err(format('select public.adbiz_bonus(%L)', :owner)) like '%not_allowed%',
  'B8 a worker cannot read another one''s account');
select tests.check(tests.err(format('select public.adbiz_bonus_pay(%L)', :worker)) like '%not_allowed%',
  'B9 the worker cannot pay it out');

-- Not paid = it stays in the kassa.
select tests.login(:owner);
select tests.check((select (r ->> 'amount')::numeric + (r ->> 'salary')::numeric = (select v from n where k = 'k0')
                           and (r ->> 'bonus_paid')::numeric = 0 and (r ->> 'bonus_balance')::numeric = 19
                           and (r ->> 'extra')::numeric = 3
                      from jsonb_array_elements(public.adbiz_kassa((select id from t where k = 'c')) -> 'rows') r
                     where r ->> 'user_id' = :worker), 'B10 the account stays in the kassa until paid');
select tests.check(tests.err(format('select public.adbiz_bonus_pay(%L)', :worker)) like '%not_allowed%',
  'B11 the owner cannot pay it out');

-- "Ödənildi": the Baş admin; the account leaves the kassa once.
select tests.login(:chief);
insert into n values ('a0', (public.adbiz_kassa_detail(:worker) ->> 'amount')::numeric);
select tests.check(public.adbiz_bonus_pay(:worker) = 19, 'B12 paid 19');
select tests.check(public.adbiz_bonus_pay(:worker) = 0, 'B13 a second tap pays nothing');
select tests.check((public.adbiz_kassa_detail(:worker) ->> 'amount')::numeric = (select v from n where k = 'a0') - 19
                   and (public.adbiz_bonus(:worker) ->> 'balance')::numeric = 0
                   and (public.adbiz_bonus(:worker) -> 'last_payout' ->> 'amount')::numeric = 19,
  'B14 paid: out of the kassa, the account starts from 0');
select tests.check((public.adbiz_kassa_detail(:worker) ->> 'sunday_bonus')::boolean
                   and (public.adbiz_kassa_detail(:worker) ->> 'salary_today')::numeric >= 19,
  'B18 the Kassa page: the new Sunday meaning, the payout counted as paid today');

-- A day after the paid ones counts again.
reset role;
insert into public.adbiz_days (company_id, user_id, work_date, status, target)
  select (select id from t where k = 'c'), :worker, (select d from dt where k = 'sun') + 3, 'open', 235;
set role authenticated;
select tests.login(:worker);
select tests.check((public.adbiz_bonus() ->> 'balance')::numeric = 3, 'B15 the next day: 3 again');
reset role;
select tests.check((select count(*) = 1 from public.adbiz_audit where action = 'bonus.pay')
                   and (select count(*) >= 1 from public.adbiz_audit where action = 'salary.set'
                         and (new_value ->> 'extra')::numeric = 3), 'B16 payout and salary audited');
select tests.check((select count(*) = 1 from public.adbiz_bonus_payouts), 'B17 one payout row');

select tests.summary('UTEP REKLAM — HƏR GÜN ƏLAVƏ VƏ BAZAR BONUSU');
rollback;
