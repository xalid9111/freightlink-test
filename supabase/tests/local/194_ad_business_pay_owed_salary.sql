-- UTEP REKLAM — 0162 (owner, 29.12.2026): "Ödənildi" also pays the piled-up
-- daily pay; the kassa never loses it twice; "Geri qaytar" gives it back.
\set worker '''a0000000-0000-4000-8000-000000000012'''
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
-- The last clock of a payout, one step earlier (one transaction = one clock).
create function pg_temp.older() returns void language sql as $$
  update public.adbiz_bonus_payouts set paid_at = paid_at - interval '1 minute' where user_id = 'a0000000-0000-4000-8000-000000000012'; $$;
set role authenticated;
select tests.login(:chief);
insert into t values ('c', public.adbiz_admin_company_save(null, 'Maas Reklam', 235));
select public.adbiz_admin_member_set(:worker, (select id from t where k = 'c'), 'worker');
reset role;
insert into public.adbiz_salary_rates (company_id, user_id, effective_from, weekday_amount, sunday_amount, daily_extra, sunday_bonus)
values ((select id from t where k = 'c'), :worker, date '2026-12-01', 20, 20, 3.33, true);
-- Two closed weekdays not taken; 100 AZN cash on the first.
insert into public.adbiz_days (company_id, user_id, work_date, target, status, opened_at, closed_at)
select (select id from t where k = 'c'), :worker, d, 235, 'closed', d + time '09:00', d + time '18:00'
  from unnest(array[date '2026-12-07', date '2026-12-08']) d;
insert into public.adbiz_entries (day_id, company_id, user_id, title, amount, created_at)
select id, company_id, user_id, 'Banner', 100, opened_at from public.adbiz_days where user_id = :worker and work_date = date '2026-12-07';

create function pg_temp.owed() returns numeric language sql as $$ select (public.adbiz_kassa_detail('a0000000-0000-4000-8000-000000000012') ->> 'owed')::numeric $$;
create function pg_temp.kas() returns numeric language sql as $$ select (public.adbiz_kassa_detail('a0000000-0000-4000-8000-000000000012') ->> 'amount')::numeric $$;
create function pg_temp.prev() returns numeric language sql as $$ select (public.adbiz_kassa_detail('a0000000-0000-4000-8000-000000000012') ->> 'previous')::numeric $$;
create function pg_temp.acc() returns numeric language sql as $$ select (public.adbiz_bonus('a0000000-0000-4000-8000-000000000012') ->> 'balance')::numeric $$;
create function pg_temp.mon() returns numeric language sql as $$ select (public.adbiz_month_taken('a0000000-0000-4000-8000-000000000012') ->> 'total')::numeric $$;
set role authenticated;
select tests.login(:chief);
insert into n values ('acc', pg_temp.acc());
select tests.check(pg_temp.owed() = 40 and pg_temp.kas() = 60 and pg_temp.acc() > 0, 'P1 owed 40 (already out of the kassa), the account apart');

-- The app before this change: only the account (the owner's report).
select tests.check(public.adbiz_bonus_pay(:worker, null, 'cash') = (select v from n where k = 'acc'), 'P2 the old call pays the account only');
select tests.check(pg_temp.owed() = 40 and pg_temp.kas() = 60 - (select v from n where k = 'acc'), 'P3 ... and the 40 stays, as before');
select public.adbiz_bonus_unpay(:worker);
select tests.check(pg_temp.owed() = 40 and pg_temp.kas() = 60, 'P4 taken back');

-- Everything, cash.
select tests.check(tests.err(format('select public.adbiz_bonus_pay(%L, %s, %L, true)', :worker, (select v + 41 from n where k = 'acc'), 'cash')) like '%invalid_argument%', 'P5 more than all is refused');
select tests.check(pg_temp.owed() = 40, 'P5b a refused payout settles nothing');
select tests.check(public.adbiz_bonus_pay(:worker, null, 'cash', true) = (select v + 40 from n where k = 'acc'), 'P6 all paid');
select tests.check(pg_temp.owed() = 0 and pg_temp.acc() = 0, 'P7 "Hesabda yığılıb" is 0');
select tests.check(pg_temp.kas() = 60 - (select v from n where k = 'acc') and pg_temp.prev() = 60, 'P8 cash: the 40 does not leave the kassa twice');
select tests.check(pg_temp.mon() = (select v + 40 from n where k = 'acc'), 'P9 "Bu ay götürdüyü" counts it once');
select tests.check(public.adbiz_bonus_pay(:worker, null, 'cash', true) = 0, 'P10 a second tap pays nothing');
select tests.check((select (r -> 'last_payout' ->> 'salary')::numeric = 40 and (r ->> 'salary_pay')::boolean
                      from jsonb_array_elements(public.adbiz_kassa((select id from t where k = 'c')) -> 'rows') r where r ->> 'user_id' = :worker), 'P11 the panel row');
select tests.check(public.adbiz_bonus_unpay(:worker) = (select v + 40 from n where k = 'acc'), 'P12 Geri qaytar');
select tests.check(pg_temp.owed() = 40 and pg_temp.acc() = (select v from n where k = 'acc') and pg_temp.kas() = 60 and pg_temp.mon() = 0, 'P12b both back');

-- Everything, by card: the 40 comes back into the kassa.
select public.adbiz_bonus_pay(:worker, null, 'card', true);
select tests.check(pg_temp.owed() = 0 and pg_temp.kas() = 100 and pg_temp.prev() = 60, 'P13 card: nothing left the kassa');
select public.adbiz_bonus_unpay(:worker);
select tests.check(pg_temp.owed() = 40 and pg_temp.kas() = 60 and pg_temp.prev() = 60, 'P14 the card one taken back');

-- Less: 30 of the daily pay, then the rest.
select public.adbiz_bonus_pay(:worker, 30, 'cash', true);
select tests.check(pg_temp.owed() = 10 and pg_temp.acc() = (select v from n where k = 'acc') and pg_temp.kas() = 60, 'P15 30 paid: 10 of the daily pay left');
reset role; select pg_temp.older(); set role authenticated; select tests.login(:chief);
select public.adbiz_bonus_pay(:worker, 1, 'cash');
select tests.check(pg_temp.owed() = 10 and pg_temp.kas() = 59, 'P16 the old call keeps the 10');
reset role; select pg_temp.older(); set role authenticated; select tests.login(:chief);
select tests.check(public.adbiz_bonus_pay(:worker, null, 'card', true) = (select v + 9 from n where k = 'acc'), 'P17 the rest');
select tests.check(pg_temp.owed() = 0 and pg_temp.acc() = 0 and pg_temp.kas() = 69, 'P18 all 0; 10 back by card');
select public.adbiz_bonus_unpay(:worker); select public.adbiz_bonus_unpay(:worker); select public.adbiz_bonus_unpay(:worker);
select tests.check(pg_temp.owed() = 40 and pg_temp.kas() = 60, 'P19 three taken back');

-- Across "Kassa bağlandı": the close handed over 60; the pay by card after it comes back.
select public.adbiz_kassa_close(:worker);
reset role; update public.adbiz_kassa_closes set closed_at = now() - interval '5 minutes' where user_id = :worker; set role authenticated; select tests.login(:chief);
insert into n values ('k0', pg_temp.kas());
select tests.check(pg_temp.owed() = 40 and (select v from n where k = 'k0') = 0, 'P20 a closed kassa still owes 40');
select public.adbiz_bonus_pay(:worker, 40, 'cash', true);
select tests.check(pg_temp.owed() = 0 and pg_temp.kas() = 0, 'P21 cash after the close: the kassa stays 0');
select public.adbiz_bonus_unpay(:worker);
select public.adbiz_bonus_pay(:worker, 40, 'card', true);
select tests.check(pg_temp.kas() = 40, 'P22 card after the close: 40 is still in the kassa');

-- A deleted day takes its pay out of the payout too.
select public.adbiz_delete_day((select id from public.adbiz_days where user_id = :worker and work_date = date '2026-12-08'));
select tests.check(pg_temp.kas() = 20 and pg_temp.mon() = 20, 'P23 a deleted day leaves the payout');

select tests.login(:worker);
select tests.check(tests.err(format('select public.adbiz_bonus_pay(%L, 1, %L, true)', :worker, 'cash')) like '%not_allowed%', 'P24 only the Baş admin');
select tests.check(true, 'UTEP PAY OWED SALARY (0162) : all checks above');
rollback;
