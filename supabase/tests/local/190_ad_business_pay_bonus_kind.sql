-- UTEP REKLAM — 0158 (owner, 21.12.2026): a + correction can be "Bonus" or
-- "Əlavə"; those rows (with the note) are shown to the worker too, plain
-- corrections stay hidden; the totals and the kassa unchanged. Rolled back.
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
insert into t values ('c', public.adbiz_admin_company_save(null, 'Bonus Reklam', 235));
select public.adbiz_admin_member_set(:worker, (select id from t where k = 'c'), 'worker');
select public.adbiz_admin_member_set(:owner, (select id from t where k = 'c'), 'owner');
insert into n values ('k0', (public.adbiz_kassa_detail(:worker) ->> 'amount')::numeric);

select tests.check(tests.err(format('select public.adbiz_pay_adjust_add(%L, public._adbiz_today(), 5, %L, %L, %L)', :worker, 'cash', 'x', 'gift')) like '%invalid_argument%'
                   and tests.err(format('select public.adbiz_pay_adjust_add(%L, public._adbiz_today(), -5, %L, %L, %L)', :worker, 'cash', 'x', 'bonus')) like '%invalid_argument%',
  'B1 only bonus / extra, and only on a + correction');
insert into t values ('b', public.adbiz_pay_adjust_add(:worker, public._adbiz_today(), 100, 'card', 'bons', 'bonus'));
insert into t values ('e', public.adbiz_pay_adjust_add(:worker, public._adbiz_today(), 11, 'cash', 'əlavə', 'extra'));
insert into t values ('p', public.adbiz_pay_adjust_add(:worker, public._adbiz_today(), 40, 'cash', 'gizli'));
insert into t values ('m', public.adbiz_pay_adjust_add(:worker, public._adbiz_today(), -5, 'card', 'artıq'));
select tests.check((public.adbiz_month_taken(:worker) ->> 'total')::numeric = 146
                   and (public.adbiz_month_taken(:worker) ->> 'adjust')::numeric = 146
                   and jsonb_array_length(public.adbiz_month_taken(:worker) -> 'items') = 4,
  'B2 the Baş admin: every correction counted and listed (the old 5-argument call too)');
select tests.check((public.adbiz_kassa_detail(:worker) ->> 'amount')::numeric = (select v from n where k = 'k0') - 51,
  'B3 the kassa: only the cash ones leave it (11 + 40), as before');

select tests.login(:worker);
select tests.check((public.adbiz_month_taken() ->> 'total')::numeric = 146
                   and public.adbiz_month_taken() -> 'adjust' = 'null'::jsonb
                   and jsonb_array_length(public.adbiz_month_taken() -> 'items') = 2,
  'B4 the worker: the same total, only the bonus and the extra rows');
select tests.check(exists (select 1 from jsonb_array_elements(public.adbiz_month_taken() -> 'items') i
                            where i ->> 'type' = 'bonus' and (i ->> 'amount')::numeric = 100 and i ->> 'note' = 'bons'
                              and i ->> 'method' = 'card' and i -> 'id' = 'null'::jsonb and i -> 'by' = 'null'::jsonb)
                   and exists (select 1 from jsonb_array_elements(public.adbiz_month_taken() -> 'items') i
                                where i ->> 'type' = 'extra' and i ->> 'note' = 'əlavə')
                   and not exists (select 1 from jsonb_array_elements(public.adbiz_month_taken() -> 'items') i
                                    where i ->> 'note' in ('gizli', 'artıq')),
  'B5 the worker sees "Bonus" / "Əlavə" with the note, never a plain correction, no id / who');

select tests.login(:chief);
select public.adbiz_pay_adjust_delete((select id from t where k = 'b'));
select tests.login(:worker);
select tests.check((public.adbiz_month_taken() ->> 'total')::numeric = 46
                   and jsonb_array_length(public.adbiz_month_taken() -> 'items') = 1,
  'B6 a bonus taken back leaves the worker''s page too');
reset role;
select tests.check((select kind from public.adbiz_pay_adjustments where id = (select id from t where k = 'e')) = 'extra'
                   and (select count(*) from public.adbiz_audit where action = 'pay.adjust' and new_value ->> 'kind' = 'bonus') = 1,
  'B7 stored with its kind, in the history');

select tests.check(true, 'UTEP BONUS / ƏLAVƏ (0158) : all checks above');
rollback;
