-- UTEP REKLAM — Borclar (0141, owner 03.12.2026): the worker adds / deletes
-- his own debts (a note is required to delete), the owner / Baş admin any of
-- the company; a delete by somebody else notifies the owner; a deleted debt
-- stays in the table; no direct writes; strangers see nothing. Rolled back.
\set worker '''a0000000-0000-4000-8000-000000000012'''
\set owner  '''a0000000-0000-4000-8000-000000000013'''
\set other  '''a0000000-0000-4000-8000-000000000014'''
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
insert into t values ('c', public.adbiz_admin_company_save(null, 'Borc Reklam', 235));
select public.adbiz_admin_member_set(:worker, (select id from t where k = 'c'), 'worker');
select public.adbiz_admin_member_set(:owner, (select id from t where k = 'c'), 'owner');

-- The worker adds his own debt; a double tap is one debt.
select tests.login(:worker);
insert into t values ('d1', public.adbiz_debt_add(:worker, 'Əli — banner', 50, 'dd780000-0000-4000-8000-000000000001', '+994501234567'));
select tests.check(public.adbiz_debt_add(:worker, 'Əli — banner', 50, 'dd780000-0000-4000-8000-000000000001', '+994501234567') = (select id from t where k = 'd1'),
  'D1 the same key = the same debt');
select tests.check((select count(*) = 1 from public.adbiz_debts where deleted_at is null), 'D2 the worker reads his debt');
select tests.check(tests.err($q$select public.adbiz_debt_add('a0000000-0000-4000-8000-000000000013', 'x', 5, null, '+994501234567')$q$) like '%not_allowed%',
  'D3 a worker adds nothing to another person''s notebook');
select tests.check(tests.err($q$select public.adbiz_debt_add('a0000000-0000-4000-8000-000000000012', 'x', 0, null, '+994501234567')$q$) like '%invalid_argument%',
  'D4 a zero amount is refused');
select tests.check(tests.err($q$insert into public.adbiz_debts (company_id, user_id, title, amount) values (gen_random_uuid(), auth.uid(), 'x', 1)$q$) is not null,
  'D5 no direct insert');

-- The owner adds one into the worker's notebook and sees both.
select tests.login(:owner);
insert into t values ('d2', public.adbiz_debt_add(:worker, 'Nur market — stiker', 30, null, '+994 50 765-43-21'));
select tests.check((select count(*) = 2 from public.adbiz_debts where deleted_at is null), 'D6 the owner reads the company''s debts');

-- A stranger sees nothing.
select tests.login(:other);
select tests.check((select count(*) = 0 from public.adbiz_debts), 'D7 a stranger reads no debt');

-- The worker deletes: a note is required; the owner is told.
select tests.login(:worker);
select tests.check(tests.err(format('select public.adbiz_debt_delete(%L)', (select id from t where k = 'd1'))) like '%note_required%',
  'D8 the worker cannot delete without a note');
select public.adbiz_debt_delete((select id from t where k = 'd1'), 'Əli nağd verdi');
reset role;
select tests.check((select deleted_at is not null and delete_note = 'Əli nağd verdi' and deleted_by = :worker
                    from public.adbiz_debts where id = (select id from t where k = 'd1')), 'D9 kept in the table with the note');
select tests.check((select count(*) = 1 from public.notifications where user_id = :owner and type = 'adbiz_debt_paid'
                    and data ->> 'note' = 'Əli nağd verdi'), 'D10 the owner got a notice');
select tests.check((select count(*) = 1 from public.adbiz_audit where action = 'debt.delete'), 'D11 audited');

-- 0142: the phone is required, kept as +digits, a bad one is refused.
select tests.login(:worker);
select tests.check(tests.err($q$select public.adbiz_debt_add('a0000000-0000-4000-8000-000000000012', 'x', 5)$q$) like '%phone_required%',
  'P1 no phone = refused');
select tests.check(tests.err($q$select public.adbiz_debt_add('a0000000-0000-4000-8000-000000000012', 'x', 5, null, '+994')$q$) like '%phone_required%',
  'P2 only +994 = refused');
select tests.check(tests.err($q$select public.adbiz_debt_add('a0000000-0000-4000-8000-000000000012', 'x', 5, null, '0501234567')$q$) like '%phone_required%',
  'P3 no country code = refused');
reset role;
select tests.check((select phone = '+994507654321' from public.adbiz_debts where id = (select id from t where k = 'd2')),
  'P4 kept tidy as +digits');
select tests.check((select phone = '+994501234567' from public.adbiz_debts where id = (select id from t where k = 'd1')),
  'P5 the worker''s debt has its phone');

-- The owner deletes without a note; no notice to himself.
set role authenticated;
select tests.login(:owner);
select public.adbiz_debt_delete((select id from t where k = 'd2'));
reset role;
select tests.check((select count(*) = 1 from public.notifications where user_id = :owner and type = 'adbiz_debt_paid'),
  'D12 no notice to the owner for his own delete');
select tests.check((select count(*) = 2 from public.adbiz_debts), 'D13 nothing removed');

select tests.summary('UTEP REKLAM — BORCLAR');
rollback;
