-- UTEP REKLAM — Kassa 0149 (owner, 05.12.2026): a closed day whose salary was
-- not taken is owed to the worker ("Yığılmış maaş") and leaves the kassa all
-- the same, never twice; the Baş admin opens the last kassa close again
-- ("Kassanı aç"). Rolled back.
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
insert into t values ('c', public.adbiz_admin_company_save(null, 'Owed Reklam', 235));
select public.adbiz_admin_member_set(:worker, (select id from t where k = 'c'), 'worker');
select public.adbiz_admin_member_set(:owner, (select id from t where k = 'c'), 'owner');

-- 04.12: 100 cash, its salary taken.
reset role;
insert into t values ('d4', gen_random_uuid());
insert into public.adbiz_days (id, company_id, user_id, work_date, status, target, closed_at)
  select (select id from t where k = 'd4'), (select id from t where k = 'c'), :worker, date '2026-12-04', 'closed', 235,
         timestamptz '2026-12-04 20:00:00+04';
insert into public.adbiz_entries (day_id, company_id, user_id, title, amount, paid_card, created_at)
  select (select id from t where k = 'd4'), (select id from t where k = 'c'), :worker, 'Banner', 100, false,
         timestamptz '2026-12-04 12:00:00+04';
insert into public.adbiz_salary_payments (company_id, user_id, work_date, amount, paid_at)
  select (select id from t where k = 'c'), :worker, date '2026-12-04', public._adbiz_salary_rate(:worker, date '2026-12-04'),
         timestamptz '2026-12-04 20:00:00+04';
insert into n values ('s4', public._adbiz_salary_rate(:worker, date '2026-12-04')),
                     ('s', public._adbiz_salary_rate(:worker, public._adbiz_today()));

-- Today: 50 cash, the day closed, the salary NOT taken ("Xeyr").
set role authenticated;
select tests.login(:worker);
insert into t values ('today', public.adbiz_open_day());
select public.adbiz_add_entry((select id from t where k = 'today'), 'Vizitka', 50, null, false);
select tests.check((public.adbiz_my_kassa() ->> 'owed')::numeric = 0, 'O1 an open day owes nothing yet');
select public.adbiz_close_day((select id from t where k = 'today'));
select tests.check((public.adbiz_my_kassa() ->> 'owed')::numeric = (select v from n where k = 's')
                   and (public.adbiz_my_kassa() ->> 'owed_days')::integer = 1, 'O2 not taken = owed (1 day)');
select tests.check((public.adbiz_my_kassa() ->> 'amount')::numeric
                     = 150 - (select v from n where k = 's4') - (select v from n where k = 's'),
  'O3 the owed salary leaves the kassa');
-- Taken later the same day: replaces the owed one, never twice.
select public.adbiz_salary_take();
select tests.check((public.adbiz_my_kassa() ->> 'owed')::numeric = 0
                   and (public.adbiz_my_kassa() ->> 'amount')::numeric
                     = 150 - (select v from n where k = 's4') - (select v from n where k = 's'),
  'O4 taken later: owed 0, the kassa the same');

-- The owner sees it on the page and the panel.
select tests.login(:owner);
select tests.check((public.adbiz_kassa_detail(:worker) ->> 'owed')::numeric = 0
                   and (select (r ->> 'owed') is not null
                          from jsonb_array_elements(public.adbiz_kassa((select id from t where k = 'c')) -> 'rows') r
                         where r ->> 'user_id' = :worker), 'O5 owed on the page and the panel');

-- "Kassa bağlandı", then "Kassanı aç" — the Baş admin only.
select tests.login(:chief);
insert into t values ('k1', public.adbiz_kassa_close(:worker));
select tests.check((public.adbiz_kassa_detail(:worker) ->> 'amount')::numeric = 0
                   and (public.adbiz_kassa_detail(:worker) ->> 'last_close_id')::uuid = (select id from t where k = 'k1'),
  'O6 closed: 0, the last close named');
select tests.login(:worker);
select tests.check(tests.err(format('select public.adbiz_kassa_reopen(%L)', (select id from t where k = 'k1'))) like '%not_allowed%',
  'O7 the worker cannot open it');
select tests.login(:owner);
select tests.check(tests.err(format('select public.adbiz_kassa_reopen(%L)', (select id from t where k = 'k1'))) like '%not_allowed%',
  'O8 the owner cannot open it');
select tests.login(:chief);
select public.adbiz_kassa_reopen((select id from t where k = 'k1'));
select public.adbiz_kassa_reopen((select id from t where k = 'k1'));
select tests.check((public.adbiz_kassa_detail(:worker) ->> 'amount')::numeric
                     = 150 - (select v from n where k = 's4') - (select v from n where k = 's')
                   and public.adbiz_kassa_detail(:worker) -> 'last_close_id' = 'null'::jsonb
                   and (public.adbiz_kassa_detail(:worker) ->> 'closed_today')::numeric = 0,
  'O9 opened again: the amount is back, nothing taken out');
select tests.check((select h ->> 'reopened_at' is not null
                      from jsonb_array_elements(public.adbiz_kassa_detail(:worker) -> 'history') h
                     where (h ->> 'id')::uuid = (select id from t where k = 'k1')), 'O10 the history keeps it as opened');
-- Only the last close can be opened.
insert into t values ('k2', public.adbiz_kassa_close(:worker));
reset role;
update public.adbiz_kassa_closes set closed_at = closed_at - interval '1 hour' where id = (select id from t where k = 'k2');
insert into public.adbiz_kassa_closes (company_id, user_id, from_date, through_date, cash, expenses, salary, amount, closed_by, v2)
  select (select id from t where k = 'c'), :worker, public._adbiz_today(), public._adbiz_today(), 0, 0, 0, 0, :chief, true;
set role authenticated;
select tests.login(:chief);
select tests.check(tests.err(format('select public.adbiz_kassa_reopen(%L)', (select id from t where k = 'k2'))) like '%invalid_argument%',
  'O11 an older close cannot be opened');
reset role;
select tests.check((select count(*) = 1 from public.adbiz_audit where action = 'kassa.reopen'), 'O12 opening audited once');

select tests.summary('UTEP REKLAM — YIĞILMIŞ MAAŞ VƏ KASSANI AÇ');
rollback;
