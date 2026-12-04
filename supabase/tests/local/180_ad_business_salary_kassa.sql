-- UTEP REKLAM — maaş + Kassa (0144, owner 04.12.2026): a closed day writes
-- the worker's salary once (20 AZN a weekday, 10 AZN on Sunday unless the
-- Baş admin changed it, counted from the change); the kassa = cash jobs (no
-- card) − rasxod − salary since the last "Kassa bağlandı"; the worker or the
-- Baş admin closes it, the history keeps it, counting starts again the next
-- day. Rolled back.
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

-- Two past days of the worker: Sunday 29.11 and Monday 30.11.2026, closed.
reset role;
insert into t values ('sun', gen_random_uuid()), ('mon', gen_random_uuid());
insert into public.adbiz_days (id, company_id, user_id, work_date, status, target)
  select (select id from t where k = 'sun'), (select id from t where k = 'c'), :worker, date '2026-11-29', 'open', 235;
insert into public.adbiz_days (id, company_id, user_id, work_date, status, target)
  select (select id from t where k = 'mon'), (select id from t where k = 'c'), :worker, date '2026-11-30', 'open', 235;
insert into public.adbiz_entries (day_id, company_id, user_id, title, amount, paid_card)
  select (select id from t where k = 'mon'), (select id from t where k = 'c'), :worker, 'Banner', 100, false;
insert into public.adbiz_entries (day_id, company_id, user_id, title, amount, paid_card)
  select (select id from t where k = 'mon'), (select id from t where k = 'c'), :worker, 'Stiker', 50, true;
insert into public.adbiz_expenses (company_id, spent_on, title, amount, day_id, user_id)
  select (select id from t where k = 'c'), date '2026-11-30', 'Benzin', 15, (select id from t where k = 'mon'), :worker;
update public.adbiz_days set status = 'closed', closed_at = now() where id in (select id from t where k in ('sun', 'mon'));

select tests.check((select amount = 10 from public.adbiz_day_salaries where day_id = (select id from t where k = 'sun')),
  'S1 Sunday salary 10 AZN');
select tests.check((select amount = 20 from public.adbiz_day_salaries where day_id = (select id from t where k = 'mon')),
  'S2 weekday salary 20 AZN');
select tests.check((select count(*) = 2 from public.adbiz_entries where day_id = (select id from t where k = 'mon')),
  'S3 the day''s jobs unchanged');

-- The kassa: 100 cash − 15 rasxod − 30 salary = 55 (the 50 by card left out).
set role authenticated;
select tests.login(:owner);
select tests.check((select (r ->> 'amount')::numeric = 55 and (r ->> 'cash')::numeric = 100
                           and (r ->> 'expenses')::numeric = 15 and (r ->> 'salary')::numeric = 30
                           and (r ->> 'weekday')::numeric = 20 and (r ->> 'sunday')::numeric = 10
                      from jsonb_array_elements(public.adbiz_kassa((select id from t where k = 'c')) -> 'rows') r
                     where r ->> 'user_id' = :worker), 'S4 owner sees kassa 55 (cash 100 − 15 − 30)');
select tests.check(tests.err($q$select public.adbiz_salary_set('a0000000-0000-4000-8000-000000000012', 30, 15)$q$) like '%not_allowed%',
  'S5 the owner cannot change the salary');
select tests.check(tests.err($q$select public.adbiz_kassa_close('a0000000-0000-4000-8000-000000000012')$q$) like '%not_allowed%',
  'S6 the owner cannot close the worker''s kassa');

select tests.login(:worker);
select tests.check(tests.err(format('select public.adbiz_kassa(%L)', (select id from t where k = 'c'))) like '%not_allowed%',
  'S7 the worker cannot read the kassa');
select tests.check(tests.err($q$select public.adbiz_salary_set('a0000000-0000-4000-8000-000000000012', 30, 15)$q$) like '%not_allowed%',
  'S8 the worker cannot change the salary');
select tests.check((public.adbiz_kassa_state() ->> 'closed_today')::boolean = false, 'S9 kassa not closed today yet');

-- The Baş admin changes both amounts: counted from today, past days keep theirs.
select tests.login(:chief);
select public.adbiz_salary_set(:worker, 25, 12);
select tests.login(:worker);
insert into t values ('today', public.adbiz_open_day());
select public.adbiz_add_entry((select id from t where k = 'today'), 'Vizitka', 40, null, false);
select public.adbiz_close_day((select id from t where k = 'today'));
reset role;
select tests.check((select amount = case when extract(isodow from public._adbiz_today()) = 7 then 12 else 25 end
                      from public.adbiz_day_salaries where day_id = (select id from t where k = 'today')),
  'S10 today''s salary = the new amount');
select tests.check((select sum(amount) = 30 from public.adbiz_day_salaries where day_id in (select id from t where k in ('sun', 'mon'))),
  'S11 past days keep their salary');
select tests.check((select count(*) = 1 from public.adbiz_audit where action = 'salary.set'), 'S12 salary change audited');

-- The worker closes his kassa; a second tap = the same close.
set role authenticated;
select tests.login(:worker);
insert into t values ('k1', public.adbiz_kassa_close());
select tests.check(public.adbiz_kassa_close() = (select id from t where k = 'k1'), 'S13 a second tap = the same close');
select tests.check((public.adbiz_kassa_state() ->> 'closed_today')::boolean, 'S14 closed today');
reset role;
select tests.check((select amount = 55 + 40 - (select amount from public.adbiz_day_salaries where day_id = (select id from t where k = 'today'))
                           and from_date = date '2026-11-29' and through_date = public._adbiz_today()
                           and closed_by = 'a0000000-0000-4000-8000-000000000012'::uuid
                      from public.adbiz_kassa_closes where id = (select id from t where k = 'k1')),
  'S15 history: amount, dates, who closed it');

-- After the close the count starts from tomorrow: 0 now.
set role authenticated;
select tests.login(:chief);
select tests.check((select (r ->> 'amount')::numeric = 0 and (r ->> 'from')::date = public._adbiz_today() + 1
                      from jsonb_array_elements(public.adbiz_kassa((select id from t where k = 'c')) -> 'rows') r
                     where r ->> 'user_id' = :worker), 'S16 kassa starts again from the next day');
select tests.check(jsonb_array_length(public.adbiz_kassa((select id from t where k = 'c')) -> 'history') = 1,
  'S17 history listed on the panel');
select tests.check(public.adbiz_kassa_close(:worker) = (select id from t where k = 'k1'), 'S18 the Baş admin may close (same day = same close)');
reset role;
select tests.check((select count(*) = 1 from public.adbiz_audit where action = 'kassa.close'), 'S19 kassa close audited');

select tests.summary('UTEP REKLAM — MAAŞ VƏ KASSA');
rollback;
