-- UTEP REKLAM — 0156 (owner, 21.12.2026: the kassa showed −46.66, 100 AZN
-- was really in it). A: the kassa closed while the day was open takes that
-- day's pay in; it never comes back after the close. B: "Ödənildi" with an
-- amount and kassadan / kartla; a card payout never leaves the kassa; a
-- smaller amount leaves the rest in the account. Rolled back.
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
insert into t values ('c', public.adbiz_admin_company_save(null, 'Kassa Reklam', 235));
select public.adbiz_admin_member_set(:worker, (select id from t where k = 'c'), 'worker');
select public.adbiz_admin_member_set(:owner, (select id from t where k = 'c'), 'owner');

-- The owner's rate (20 / Sunday 20 / extra 3.33) and TODAY's day, opened an
-- hour ago, still open, 100 AZN cash in it.
reset role;
insert into public.adbiz_salary_rates (company_id, user_id, effective_from, weekday_amount, sunday_amount, daily_extra, sunday_bonus)
values ((select id from t where k = 'c'), :worker, date '2026-12-01', 20, 20, 3.33, true);
with d as (
  insert into public.adbiz_days (company_id, user_id, work_date, target, opened_at)
  values ((select id from t where k = 'c'), :worker, public._adbiz_today(), 235, now() - interval '1 hour') returning id)
insert into t select 'd', id from d;
insert into public.adbiz_entries (day_id, company_id, user_id, title, amount, created_at)
values ((select id from t where k = 'd'), (select id from t where k = 'c'), :worker, 'Banner', 100, now() - interval '30 minutes');
insert into n values ('pay', public._adbiz_day_pay(:worker, public._adbiz_today()));

-- A: the Baş admin closes the kassa while the day is open.
set role authenticated;
select tests.login(:chief);
insert into t values ('close', public.adbiz_kassa_close(:worker));
reset role;
select tests.check((select day_salary from public.adbiz_kassa_closes where id = (select id from t where k = 'close')) = (select v from n where k = 'pay')
                   and (select amount from public.adbiz_kassa_closes where id = (select id from t where k = 'close')) = 100 - (select v from n where k = 'pay'),
  'K1 the close takes the open day''s pay in (amount = cash − pay)');
set role authenticated;
select tests.check((public.adbiz_kassa_detail(:worker) ->> 'amount')::numeric = 0, 'K2 right after the close the kassa is 0');

-- The worker takes the day's pay after the close; then the day closes.
select tests.login(:worker);
select public.adbiz_salary_take();
reset role;
update public.adbiz_days set status = 'closed', closed_at = now() where id = (select id from t where k = 'd');
set role authenticated;
select tests.login(:chief);
select tests.check((public.adbiz_kassa_detail(:worker) ->> 'amount')::numeric = 0,
  'K3 the day''s pay never comes back after the close (taken later or not)');
select tests.check((public.adbiz_kassa_detail(:worker) ->> 'previous')::numeric = 0,
  'K4 the Kassa page: nothing left from before today');

-- The owner's 21.12: the close was earlier, 120 AZN cash came after it.
reset role;
update public.adbiz_kassa_closes set closed_at = now() - interval '1 minute' where id = (select id from t where k = 'close');
insert into public.adbiz_entries (day_id, company_id, user_id, title, amount, created_at)
values ((select id from t where k = 'd'), (select id from t where k = 'c'), :worker, 'Banner 2', 120, now());
set role authenticated;
select tests.check((public.adbiz_kassa_detail(:worker) ->> 'amount')::numeric = 120, 'K5 after the close: 120 cash');

-- B: a 100 bonus in the account; "Ödənildi" 120 by card leaves the kassa alone.
select public.adbiz_admin_bonus_set(:worker, 100);
select tests.login(:worker);
select public.adbiz_admin_bonus_take();
select tests.login(:chief);
insert into n values ('bal', (public.adbiz_bonus(:worker) ->> 'balance')::numeric);
select tests.check(tests.err(format('select public.adbiz_bonus_pay(%L, %s, %L)', :worker, (select v from n where k = 'bal') + 1, 'card')) like '%invalid_argument%',
  'K6 more than the account is refused');
select tests.check(tests.err(format('select public.adbiz_bonus_pay(%L, 10, %L)', :worker, 'cheque')) like '%invalid_argument%',
  'K7 only kassadan / kartla');
select tests.check(public.adbiz_bonus_pay(:worker, 60, 'card') = 60, 'K8 paid 60 by card');
select tests.check((public.adbiz_kassa_detail(:worker) ->> 'amount')::numeric = 120, 'K9 a card payout does not leave the kassa');
select tests.check((public.adbiz_bonus(:worker) ->> 'balance')::numeric = (select v from n where k = 'bal') - 60,
  'K10 the rest stays in the account');
select tests.check(public.adbiz_bonus(:worker) -> 'last_payout' ->> 'method' = 'card', 'K11 the account view says kartla');

-- (One transaction has one clock: the card payout is made a little earlier.)
reset role;
update public.adbiz_bonus_payouts set paid_at = now() - interval '30 seconds' where user_id = :worker and method = 'card';
set role authenticated;
select tests.login(:chief);
-- A cash payout leaves the kassa (as before).
select tests.check(public.adbiz_bonus_pay(:worker, 10, 'cash') = 10, 'K12 paid 10 from the kassa');
select tests.check((public.adbiz_kassa_detail(:worker) ->> 'amount')::numeric = 110, 'K13 the cash payout leaves the kassa');
select tests.check((select (r -> 'last_payout' ->> 'method')
                      from jsonb_array_elements(public.adbiz_kassa((select id from t where k = 'c')) -> 'rows') r
                     where r ->> 'user_id' = :worker) = 'cash', 'K14 the panel row says kassadan');

-- "Geri qaytar": the last one back (kassa and account), then the card one.
select tests.check(public.adbiz_bonus_unpay(:worker) = 10, 'K15 the cash payout taken back');
select tests.check((public.adbiz_kassa_detail(:worker) ->> 'amount')::numeric = 120
                   and (public.adbiz_bonus(:worker) ->> 'balance')::numeric = (select v from n where k = 'bal') - 60,
  'K16 back in the kassa and the account');
select tests.check(public.adbiz_bonus_unpay(:worker) = 60, 'K17 the card payout taken back');
select tests.check((public.adbiz_bonus(:worker) ->> 'balance')::numeric = (select v from n where k = 'bal'),
  'K17b the whole account again');

-- Without an amount: the whole account, from the kassa (the old call).
select tests.check(public.adbiz_bonus_pay(:worker) = (select v from n where k = 'bal'), 'K18 the default pays everything');
select tests.check((public.adbiz_bonus(:worker) ->> 'balance')::numeric = 0, 'K18b the account is 0');
select tests.check((public.adbiz_kassa_detail(:worker) ->> 'amount')::numeric = 120 - (select v from n where k = 'bal'),
  'K19 ... from the kassa (as before)');

-- Only the Baş admin pays.
select tests.login(:owner);
select tests.check(tests.err(format('select public.adbiz_bonus_pay(%L, 1, %L)', :worker, 'card')) like '%not_allowed%', 'K20 the owner cannot pay');
select tests.login(:worker);
select tests.check(tests.err(format('select public.adbiz_bonus_pay(%L, 1, %L)', :worker, 'card')) like '%not_allowed%', 'K21 the worker cannot pay');

select tests.check(true, 'UTEP KASSA (0156) : all checks above');
rollback;
