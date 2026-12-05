-- UTEP REKLAM — maaş + Kassa (0144 + 0145 + 0146, owner 04–05.12.2026): the kassa
-- = cash jobs (no card) − rasxod − the salary the worker TOOK ("Maaşı
-- götürdüm", once a day; no automatic salary at the day's close), counted
-- from 04.12.2026 or from the last "Kassa bağlandı" (the money taken, 0 again
-- at once). The worker reads only his own amount; the owner / Baş admin read
-- the page; only the Baş admin edits the salary. Rolled back.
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
insert into t values ('c', public.adbiz_admin_company_save(null, 'Neuro Reklam', 235));
select public.adbiz_admin_member_set(:worker, (select id from t where k = 'c'), 'worker');
select public.adbiz_admin_member_set(:owner, (select id from t where k = 'c'), 'owner');

-- 04.12.2026 (the kassa's start): 100 cash, 50 by card, 15 rasxod; a day of
-- 30.11 (before the start) does not count.
reset role;
insert into t values ('d4', gen_random_uuid()), ('d30', gen_random_uuid());
insert into public.adbiz_days (id, company_id, user_id, work_date, status, target)
  select (select id from t where k = 'd4'), (select id from t where k = 'c'), :worker, date '2026-12-04', 'open', 235;
insert into public.adbiz_days (id, company_id, user_id, work_date, status, target)
  select (select id from t where k = 'd30'), (select id from t where k = 'c'), :worker, date '2026-11-30', 'open', 235;
insert into public.adbiz_entries (day_id, company_id, user_id, title, amount, paid_card)
  select (select id from t where k = 'd4'), (select id from t where k = 'c'), :worker, 'Banner', 100, false;
insert into public.adbiz_entries (day_id, company_id, user_id, title, amount, paid_card)
  select (select id from t where k = 'd4'), (select id from t where k = 'c'), :worker, 'Stiker', 50, true;
insert into public.adbiz_entries (day_id, company_id, user_id, title, amount, paid_card)
  select (select id from t where k = 'd30'), (select id from t where k = 'c'), :worker, 'Köhnə', 999, false;
insert into public.adbiz_expenses (company_id, spent_on, title, amount, day_id, user_id)
  select (select id from t where k = 'c'), date '2026-12-04', 'Benzin', 15, (select id from t where k = 'd4'), :worker;
update public.adbiz_days set status = 'closed', closed_at = now() where id in (select id from t where k in ('d4', 'd30'));
-- An old 0144 close (v2 = false) stays in the history but does not cut the count.
insert into public.adbiz_kassa_closes (company_id, user_id, from_date, through_date, cash, expenses, salary, amount)
  select (select id from t where k = 'c'), :worker, date '2026-12-04', public._adbiz_today(), 0, 0, 0, 0;
-- The salary recorded below is 04.12's (a Friday): compare with that day's
-- rate, not today's — on a Sunday the old-style rate pays 10 (owner, 06.12.2026).
insert into n values ('s', public._adbiz_salary_rate(:worker, date '2026-12-04')),
                     ('st', public._adbiz_salary_rate(:worker, public._adbiz_today()));
-- 0145 recorded 04.12's salary for everyone who worked that day (here by hand:
-- the test day is made after the migration). Rates: the same every day here.
insert into public.adbiz_salary_payments (company_id, user_id, work_date, amount, paid_at)
  select (select id from t where k = 'c'), :worker, date '2026-12-04', public._adbiz_salary_rate(:worker, date '2026-12-04'),
         timestamptz '2026-12-04 23:59:59+04';

select tests.check((select count(*) = 0 from public.adbiz_day_salaries where day_id = (select id from t where k = 'd4')),
  'S1 closing a day takes no salary any more');
set role authenticated;
select tests.login(:owner);
select tests.check((select (r ->> 'amount')::numeric = 85 - (select v from n where k = 's') and (r ->> 'cash')::numeric = 100 and (r ->> 'expenses')::numeric = 15
                      from jsonb_array_elements(public.adbiz_kassa((select id from t where k = 'c')) -> 'rows') r
                     where r ->> 'user_id' = :worker), 'S2 kassa from 04.12: 100 cash − 15 − 04.12 salary (card and 30.11 left out)');
select tests.check(tests.err($q$select public.adbiz_salary_set('a0000000-0000-4000-8000-000000000012', 30, 15)$q$) like '%not_allowed%',
  'S3 the owner cannot change the salary');
select tests.check(tests.err($q$select public.adbiz_kassa_close('a0000000-0000-4000-8000-000000000012')$q$) like '%not_allowed%',
  'S4 the owner cannot close the worker''s kassa');
select tests.check(tests.err($q$select public.adbiz_salary_take('a0000000-0000-4000-8000-000000000012')$q$) like '%not_allowed%',
  'S5 the owner cannot take the worker''s salary');

-- The worker: only his own amount; "Maaşı götürdüm" once a day.
select tests.login(:worker);
select tests.check(tests.err(format('select public.adbiz_kassa(%L)', (select id from t where k = 'c'))) like '%not_allowed%',
  'S6 the worker cannot read the panel kassa');
select tests.check(tests.err($q$select public.adbiz_kassa_detail('a0000000-0000-4000-8000-000000000012')$q$) like '%not_allowed%',
  'S7 the worker cannot read the Kassa page');
select tests.check((public.adbiz_my_kassa() ->> 'amount')::numeric = 85 - (select v from n where k = 's') and not (public.adbiz_my_kassa() ->> 'salary_taken')::boolean,
  'S8 the worker sees his kassa: 85 − 04.12 salary');
select tests.check((public.adbiz_salary_take() ->> 'already')::boolean = false, 'S9 Maaşı götürdüm');
select tests.check((public.adbiz_salary_take() ->> 'already')::boolean, 'S10 a second tap takes nothing more');
select tests.check((public.adbiz_my_kassa() ->> 'amount')::numeric = 85 - ((select v from n where k = 's') + (select v from n where k = 'st'))
                   and (public.adbiz_my_kassa() ->> 'salary_taken')::boolean, 'S11 the salary leaves the kassa');

-- Today: 40 cash, the day closed — still no automatic salary.
insert into t values ('today', public.adbiz_open_day());
select public.adbiz_add_entry((select id from t where k = 'today'), 'Vizitka', 40, null, false);
select public.adbiz_close_day((select id from t where k = 'today'));
select tests.check((public.adbiz_my_kassa() ->> 'amount')::numeric = 125 - ((select v from n where k = 's') + (select v from n where k = 'st')),
  'S12 closing today adds nothing but the jobs');

-- The owner's page: today + the earlier rest.
select tests.login(:owner);
select tests.check((select (j ->> 'cash_today')::numeric = 40 and (j ->> 'salary_today')::numeric = (select v from n where k = 'st')
                           and (j ->> 'previous')::numeric = 85 - (select v from n where k = 's') and (j ->> 'amount')::numeric = 125 - ((select v from n where k = 's') + (select v from n where k = 'st'))
                           and (j ->> 'salary_taken')::boolean
                      from public.adbiz_kassa_detail(:worker) j), 'S13 page: earlier 85, cash +40, salary −, end');

-- "Kassa bağlandı" only by the Baş admin (0146): the money taken, 0 at once.
select tests.login(:worker);
select tests.check(tests.err($q$select public.adbiz_kassa_close()$q$) like '%not_allowed%', 'S14 the worker cannot close the kassa');
select tests.login(:chief);
insert into t values ('k1', public.adbiz_kassa_close(:worker));
select tests.check(public.adbiz_kassa_close(:worker) = (select id from t where k = 'k1'), 'S15 a double tap = the same close');
select tests.login(:worker);
select tests.check((public.adbiz_my_kassa() ->> 'amount')::numeric = 0, 'S16 the kassa starts again from 0');
reset role;
select tests.check((select amount = 125 - ((select v from n where k = 's') + (select v from n where k = 'st')) and v2 and closed_by = 'a0000000-0000-4000-8000-0000000000f1'::uuid
                      from public.adbiz_kassa_closes where id = (select id from t where k = 'k1')),
  'S17 history: the amount and who closed it');
insert into public.adbiz_entries (day_id, company_id, user_id, title, amount, paid_card, created_at)
  select (select id from t where k = 'today'), (select id from t where k = 'c'), :worker, 'Sonra', 30, false, now() + interval '1 minute';
set role authenticated;
select tests.login(:chief);
select tests.check((select (j ->> 'amount')::numeric = 30 and (j ->> 'previous')::numeric = 85 - (select v from n where k = 's')
                           and (j ->> 'closed_today')::numeric = 125 - ((select v from n where k = 's') + (select v from n where k = 'st'))
                           and jsonb_array_length(j -> 'history') = 2
                      from public.adbiz_kassa_detail(:worker) j), 'S18 after the close only the new job counts');
select public.adbiz_salary_set(:worker, 25, 12);
reset role;
select tests.check((select count(*) = 1 from public.adbiz_audit where action = 'salary.set'), 'S19 salary change audited');
select tests.check((select count(*) = 1 from public.adbiz_audit where action = 'salary.take'), 'S20 salary taken audited');
select tests.check((select count(*) = 1 from public.adbiz_audit where action = 'kassa.close'), 'S21 kassa close audited');

-- 0148: the owner deletes today's day → its jobs, rasxod AND the salary taken
-- that date go; the history keeps the salary.
set role authenticated;
select tests.login(:owner);
select public.adbiz_delete_day((select id from t where k = 'today'));
reset role;
select tests.check((select count(*) = 0 from public.adbiz_salary_payments where user_id = :worker and work_date = public._adbiz_today()),
  'S22 deleting the day takes that date''s salary too');
select tests.check((select count(*) = 2 from public.adbiz_entries where day_id = (select id from t where k = 'd4')),
  'S23 other days stay');
select tests.check((select old_value -> 'salary' is not null from public.adbiz_audit where action = 'day.delete'),
  'S24 the salary is kept in the history');
select tests.summary('UTEP REKLAM — MAAŞ VƏ KASSA');
rollback;
