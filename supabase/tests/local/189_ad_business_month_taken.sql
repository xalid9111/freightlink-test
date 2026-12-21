-- UTEP REKLAM — 0157 (owner, 21.12.2026): "Bu ay götürdüyü" for the worker
-- and the Baş admin; the Baş admin's corrections (+ / −, kassadan / kartla,
-- note) change the total; a cash one also leaves the kassa; the worker sees
-- only the total, never the corrections. Rolled back.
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
insert into t values ('c', public.adbiz_admin_company_save(null, 'Ay Reklam', 235));
select public.adbiz_admin_member_set(:worker, (select id from t where k = 'c'), 'worker');
select public.adbiz_admin_member_set(:owner, (select id from t where k = 'c'), 'owner');

-- This month: a daily pay of 20 taken; last month: 20 (not this month's).
reset role;
insert into public.adbiz_salary_payments (company_id, user_id, work_date, amount, paid_by) values
  ((select id from t where k = 'c'), :worker, public._adbiz_today(), 20, :worker),
  ((select id from t where k = 'c'), :worker, (date_trunc('month', public._adbiz_today()) - interval '1 day')::date, 20, :worker);
-- "Ödənildi": 120 by card and 30 from the kassa this month, 99 taken back.
insert into public.adbiz_bonus_payouts (company_id, user_id, through_date, amount, paid_by, method, paid_at, undone_at) values
  ((select id from t where k = 'c'), :worker, public._adbiz_today(), 120, :chief, 'card', now() - interval '2 minutes', null),
  ((select id from t where k = 'c'), :worker, public._adbiz_today(), 30, :chief, 'cash', now() - interval '1 minute', null),
  ((select id from t where k = 'c'), :worker, public._adbiz_today(), 99, :chief, 'cash', now() - interval '3 minutes', now());
set role authenticated;
select tests.login(:chief);
insert into n values ('k0', (public.adbiz_kassa_detail(:worker) ->> 'amount')::numeric);
select tests.check((public.adbiz_month_taken(:worker) ->> 'total')::numeric = 170
                   and (public.adbiz_month_taken(:worker) ->> 'salary')::numeric = 20
                   and (public.adbiz_month_taken(:worker) ->> 'salary_days')::int = 1
                   and (public.adbiz_month_taken(:worker) ->> 'payout_card')::numeric = 120
                   and (public.adbiz_month_taken(:worker) ->> 'payout_cash')::numeric = 30,
  'T1 this month: 20 daily + 120 card + 30 cash = 170 (last month''s and the taken-back one not)');

-- Corrections: only the Baş admin; checked.
select tests.login(:owner);
select tests.check(tests.err(format('select public.adbiz_pay_adjust_add(%L, current_date, 50, %L, %L)', :worker, 'cash', 'x')) like '%not_allowed%',
  'T2 the owner cannot correct');
select tests.login(:worker);
select tests.check(tests.err(format('select public.adbiz_pay_adjust_add(%L, current_date, 50, %L, %L)', :worker, 'cash', 'x')) like '%not_allowed%',
  'T3 the worker cannot correct');
select tests.login(:chief);
select tests.check(tests.err(format('select public.adbiz_pay_adjust_add(%L, public._adbiz_today(), 50, %L, %L)', :worker, 'cash', '  ')) like '%invalid_argument%'
                   and tests.err(format('select public.adbiz_pay_adjust_add(%L, public._adbiz_today(), 0, %L, %L)', :worker, 'cash', 'x')) like '%invalid_argument%'
                   and tests.err(format('select public.adbiz_pay_adjust_add(%L, public._adbiz_today() + 1, 5, %L, %L)', :worker, 'cash', 'x')) like '%invalid_argument%'
                   and tests.err(format('select public.adbiz_pay_adjust_add(%L, public._adbiz_today(), 5, %L, %L)', :worker, 'cheque', 'x')) like '%invalid_argument%',
  'T4 a note, a non-zero amount, no future date, kassadan / kartla only');
insert into t values ('a1', public.adbiz_pay_adjust_add(:worker, public._adbiz_today(), 50, 'cash', 'nağd 50 verdim'));
insert into t values ('a2', public.adbiz_pay_adjust_add(:worker, public._adbiz_today(), -20, 'card', 'artıq yazılıb'));
select tests.check((public.adbiz_month_taken(:worker) ->> 'total')::numeric = 200
                   and (public.adbiz_month_taken(:worker) ->> 'adjust')::numeric = 30,
  'T5 the corrections change the total: 170 + 50 − 20 = 200');
select tests.check((public.adbiz_kassa_detail(:worker) ->> 'amount')::numeric = (select v from n where k = 'k0') - 50,
  'T6 a cash correction leaves the kassa, a card one does not');
select tests.check(jsonb_array_length(public.adbiz_month_taken(:worker) -> 'items') = 5
                   and (public.adbiz_month_taken(:worker) ->> 'can_edit')::boolean,
  'T7 the Baş admin sees every row (2 corrections too) and may edit');

-- The owner sees everything; the worker only the total and his own rows.
select tests.login(:owner);
select tests.check(jsonb_array_length(public.adbiz_month_taken(:worker) -> 'items') = 5
                   and not (public.adbiz_month_taken(:worker) ->> 'can_edit')::boolean,
  'T8 the owner sees the corrections, cannot edit');
select tests.login(:worker);
select tests.check((public.adbiz_month_taken() ->> 'total')::numeric = 200
                   and public.adbiz_month_taken() -> 'adjust' = 'null'::jsonb
                   and jsonb_array_length(public.adbiz_month_taken() -> 'items') = 3
                   and not exists (select 1 from jsonb_array_elements(public.adbiz_month_taken() -> 'items') i where i ->> 'kind' = 'adjust'),
  'T9 the worker: the total (with the corrections), no correction rows');

-- Taken back: the total and the kassa as before; a second tap changes nothing.
select tests.login(:chief);
select public.adbiz_pay_adjust_delete((select id from t where k = 'a1'));
select public.adbiz_pay_adjust_delete((select id from t where k = 'a1'));
select tests.check((public.adbiz_month_taken(:worker) ->> 'total')::numeric = 150
                   and (public.adbiz_kassa_detail(:worker) ->> 'amount')::numeric = (select v from n where k = 'k0'),
  'T10 a correction taken back: 150, the kassa as before');
reset role;
select tests.check((select count(*) from public.adbiz_pay_adjustments where user_id = :worker) = 2
                   and (select count(*) from public.adbiz_audit where action like 'pay.adjust%') = 3,
  'T11 nothing deleted; every change in the history');
set role authenticated;
select tests.login(:chief);
select tests.check(tests.err(format('select public.adbiz_month_taken(%L, 2026, 13)', :worker)) like '%invalid_argument%',
  'T12 a wrong month is refused');
select tests.check((public.adbiz_month_taken(:worker, extract(year from public._adbiz_today() - 40)::int,
                                              extract(month from public._adbiz_today() - 40)::int) ->> 'total')::numeric >= 0,
  'T13 another month opens');

select tests.check(true, 'UTEP BU AY GÖTÜRDÜYÜ (0157) : all checks above');
rollback;
