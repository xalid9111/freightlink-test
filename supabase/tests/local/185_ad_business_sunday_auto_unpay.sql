-- UTEP REKLAM — 0153 (owner, 06.12.2026): every Sunday from 06.12 adds
-- "Hər gün əlavə" + the Sunday amount by itself (no daily pay on a Sunday);
-- a day an admin opened writes nothing to the worker (only admins see it);
-- the Baş admin takes back the last "Ödənildi". Rolled back.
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
insert into t values ('c', public.adbiz_admin_company_save(null, 'Bazar Reklam', 235));
select public.adbiz_admin_member_set(:worker, (select id from t where k = 'c'), 'worker');
select public.adbiz_admin_member_set(:owner, (select id from t where k = 'c'), 'owner');

-- The new-style rate (20 / Sunday 20 / extra 3.33) from 01.12, and days:
-- 04.12 opened by an admin, 05.12 (Sat) and 06.12 (Sun) by the worker.
reset role;
insert into public.adbiz_salary_rates (company_id, user_id, effective_from, weekday_amount, sunday_amount, daily_extra, sunday_bonus)
values ((select id from t where k = 'c'), :worker, date '2026-12-01', 20, 20, 3.33, true);
insert into public.adbiz_days (company_id, user_id, work_date, target, status, closed_at, opened_by_admin) values
  ((select id from t where k = 'c'), :worker, date '2026-12-04', 235, 'closed', now(), true),
  ((select id from t where k = 'c'), :worker, date '2026-12-05', 235, 'closed', now(), false),
  ((select id from t where k = 'c'), :worker, date '2026-12-06', 235, 'closed', now(), false);
-- Sundays from 06.12 up to today (0 before 06.12).
insert into n values ('sun', (select count(*) from generate_series(timestamp '2026-12-06', public._adbiz_today()::timestamp, interval '7 days')));
insert into n values ('bal', 3.33 + (select v from n where k = 'sun') * 23.33);

select tests.check(public._adbiz_salary_rate(:worker, date '2026-12-13') = 0
                   and public._adbiz_salary_rate(:worker, date '2026-12-07') = 20
                   and public._adbiz_day_pay(:worker, date '2026-12-04') = 0
                   and public._adbiz_day_pay(:worker, date '2026-12-05') = 20,
  'S1 a Sunday from 06.12 and an admin''s day pay no daily pay; a weekday 20');
set role authenticated;
select tests.check((public.adbiz_bonus(:worker) ->> 'balance')::numeric = (select v from n where k = 'bal'),
  'S2 the account: 05.12 extra + every Sunday 23.33 (admin''s 04.12 none, 06.12 once)');
select tests.check((public.adbiz_kassa_detail(:worker) ->> 'owed')::numeric = 20
                   and (public.adbiz_kassa_detail(:worker) ->> 'owed_days')::int = 1,
  'S3 owed daily pay: only 05.12 (not the admin''s day, not the Sunday)');

-- The Baş admin opens a day for the worker: the admin's.
select public.adbiz_open_day_for(:worker, date '2026-12-02');
reset role;
select tests.check((select opened_by_admin from public.adbiz_days where user_id = :worker and work_date = date '2026-12-02'),
  'S4 a day opened from the admin page is marked');
set role authenticated;
select tests.check(jsonb_array_length(public.adbiz_bonus(:worker) -> 'admin_days') = 2, 'S5 the admins see the 2 admin days');
select tests.login(:worker);
select tests.check(jsonb_array_length(public.adbiz_bonus() -> 'admin_days') = 0, 'S6 the worker never sees them');
select tests.check(tests.err(format('select public.adbiz_bonus_unpay(%L)', :worker)) like '%not_allowed%', 'S7 the worker cannot take a payout back');

-- "Ödənildi" → "Geri qaytar".
select tests.login(:chief);
select public.adbiz_admin_bonus_set(:worker, 10);
select tests.login(:worker);
select public.adbiz_admin_bonus_take();
select tests.login(:chief);
insert into n values ('k0', (public.adbiz_kassa_detail(:worker) ->> 'amount')::numeric);
insert into n values ('paid', public.adbiz_bonus_pay(:worker));
select tests.check((select v from n where k = 'paid') = (select v from n where k = 'bal') + 10
                   and (public.adbiz_bonus(:worker) ->> 'balance')::numeric = 0, 'S8 paid: the account is 0');
select tests.check((select (r -> 'last_payout' ->> 'amount')::numeric
                      from jsonb_array_elements(public.adbiz_kassa((select id from t where k = 'c')) -> 'rows') r
                     where r ->> 'user_id' = :worker) = (select v from n where k = 'paid'),
  'S9 the panel row carries the last payout');
select tests.check(public.adbiz_bonus_unpay(:worker) = (select v from n where k = 'paid'), 'S10 taken back');
select tests.check((public.adbiz_bonus(:worker) ->> 'balance')::numeric = (select v from n where k = 'paid')
                   and (public.adbiz_bonus(:worker) ->> 'admin_taken')::numeric = 10
                   and public.adbiz_bonus(:worker) -> 'last_payout' = 'null'::jsonb,
  'S11 back in the account (the admin bonus too)');
select tests.check((public.adbiz_kassa_detail(:worker) ->> 'amount')::numeric = (select v from n where k = 'k0'),
  'S12 back in the kassa');
select tests.check(public.adbiz_bonus_unpay(:worker) = 0, 'S13 a second tap changes nothing');

-- Paid, kassa closed, then taken back: the money comes back into the kassa.
select public.adbiz_bonus_pay(:worker);
select public.adbiz_kassa_close(:worker);
-- One transaction has one now(): put the payout and the close a little earlier.
reset role;
update public.adbiz_bonus_payouts set paid_at = paid_at - interval '2 minutes' where user_id = :worker and undone_at is null;
update public.adbiz_kassa_closes set closed_at = closed_at - interval '1 minute' where user_id = :worker and reopened_at is null;
set role authenticated;
select tests.login(:chief);
insert into n values ('k1', (public.adbiz_kassa_detail(:worker) ->> 'amount')::numeric);
select public.adbiz_bonus_unpay(:worker);
select tests.check((public.adbiz_kassa_detail(:worker) ->> 'amount')::numeric = (select v from n where k = 'k1') + (select v from n where k = 'paid'),
  'S14 taken back after a close: back in the kassa');
reset role;
select tests.check((select count(*) = 2 from public.adbiz_bonus_payouts where user_id = :worker and undone_at is not null),
  'S15 the payouts stay in the history');
select tests.check((select count(*) = 2 from public.adbiz_audit where action = 'bonus.unpay'), 'S16 audited');

select tests.summary('UTEP REKLAM — BAZAR AVTOMATİK / GERİ QAYTAR');
rollback;
