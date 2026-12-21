-- 0156 — UTEP Reklam Kassa (owner, 21.12.2026, approved "A razıyam, B
-- razıyam"): the kassa showed −46.66 while 100 AZN was really in it.
--
--  A) "Kassa sıfırlananda həmin günün hələ bağlanmamış maaşı da o
--     sıfırlamaya daxil edilsin": the kassa was closed on 19.12 while that
--     day was still open, so its salary fell AFTER the close (−20 twice).
--     Now a day's salary belongs to the kassa period in which the day was
--     OPENED: a close takes the day that is open at that moment (its pay,
--     taken or not, goes into that close) and the next period never counts
--     it again (neither as "Yığılmış maaş" nor when "Maaşı götür" is pressed
--     later that day). Days opened after a close count as before.
--  B) "Ödənildi": the Baş admin writes the amount (default: the whole
--     account; a smaller amount leaves the rest in the account) and how it
--     was paid — 'cash' (from the kassa, as before) or 'card' (paid from
--     elsewhere: NOT taken from the kassa). "Geri qaytar" undoes the last one
--     (its remainder too).
-- Forward-only, re-runnable; no data deleted; three columns added; old
-- payouts are 'cash' with no remainder (exactly as they counted before).
begin;

alter table public.adbiz_bonus_payouts add column if not exists method text not null default 'cash';
alter table public.adbiz_bonus_payouts add column if not exists carry numeric(14,2) not null default 0;
do $$ begin
  if not exists (select 1 from pg_constraint where conname = 'adbiz_bonus_payouts_method_chk') then
    alter table public.adbiz_bonus_payouts add constraint adbiz_bonus_payouts_method_chk check (method in ('cash', 'card'));
  end if;
end $$;
-- The open day's pay a close took in (A), so the day page can show it.
alter table public.adbiz_kassa_closes add column if not exists day_salary numeric(14,2) not null default 0;

-- The account: + what the last payout left in it (B).
create or replace function public._adbiz_bonus_balance(p_company uuid, p_user uuid)
returns numeric language sql stable security definer set search_path = public, pg_temp as $$
  select coalesce((select sum(extra + sunday) from public._adbiz_bonus_days(p_company, p_user)), 0)
       + coalesce((select sum(amount) from adbiz_admin_bonuses
                    where company_id = p_company and user_id = p_user
                      and taken_at is not null and removed_at is null and payout_id is null), 0)
       + coalesce((select p.carry from adbiz_bonus_payouts p
                    where p.company_id = p_company and p.user_id = p_user and p.undone_at is null
                    order by p.paid_at desc limit 1), 0);
$$;
revoke all on function public._adbiz_bonus_balance(uuid, uuid) from public, anon, authenticated;

-- Kassa (A + B): salary by the period its day was opened in; card payouts
-- never leave the kassa.
create or replace function public._adbiz_kassa_calc(p_company uuid, p_user uuid)
returns jsonb language plpgsql stable security definer set search_path = public, pg_temp as $$
declare v_last timestamptz; v_base date := date '2026-12-04'; v_cash numeric; v_card numeric; v_exp numeric; v_sal numeric;
        v_unpaid numeric; v_owed numeric; v_owed_days integer; v_bonus numeric;
begin
  select max(closed_at) into v_last from adbiz_kassa_closes
   where company_id = p_company and user_id = p_user and v2 and reopened_at is null;
  select coalesce(sum(e.amount) filter (where not coalesce(e.paid_card, false)), 0),
         coalesce(sum(e.amount) filter (where coalesce(e.paid_card, false)), 0)
    into v_cash, v_card
    from adbiz_entries e join adbiz_days d on d.id = e.day_id
   where d.company_id = p_company and d.user_id = p_user
     and case when v_last is null then d.work_date >= v_base else e.created_at > v_last end;
  select coalesce(sum(x.amount), 0) into v_exp
    from adbiz_expenses x join adbiz_days d on d.id = x.day_id
   where d.company_id = p_company and d.user_id = p_user
     and case when v_last is null then d.work_date >= v_base else x.created_at > v_last end;
  -- A taken salary counts in the period its day was opened in (no day: when taken).
  select coalesce(sum(p.amount), 0) into v_sal
    from adbiz_salary_payments p
    left join adbiz_days d on d.user_id = p.user_id and d.work_date = p.work_date
   where p.company_id = p_company and p.user_id = p_user
     and case when v_last is null then p.work_date >= v_base else coalesce(d.opened_at, p.paid_at) > v_last end;
  select coalesce(sum(u.amount), 0) into v_unpaid
    from public._adbiz_unpaid_days(p_company, p_user) u
    left join adbiz_days d on d.user_id = p_user and d.work_date = u.work_date
   where v_last is null or coalesce(d.opened_at, u.closed_at) > v_last;
  select coalesce(sum(u.amount), 0), count(*) into v_owed, v_owed_days
    from public._adbiz_unpaid_days(p_company, p_user) u;
  -- Cash payouts since the last close not taken back, minus a cash payout of
  -- an earlier (closed) period taken back since then. Card payouts: never.
  select coalesce(sum(amount) filter (where undone_at is null and (v_last is null or paid_at > v_last)), 0)
       - coalesce(sum(amount) filter (where undone_at is not null and v_last is not null
                                        and paid_at <= v_last and undone_at > v_last), 0)
    into v_bonus
    from adbiz_bonus_payouts
   where company_id = p_company and user_id = p_user and method = 'cash';
  return jsonb_build_object('from', coalesce((v_last at time zone 'Asia/Baku')::date, v_base),
                            'cash', v_cash, 'card', v_card, 'expenses', v_exp, 'salary', v_sal + v_unpaid + v_bonus,
                            'bonus_paid', v_bonus,
                            'owed', v_owed, 'owed_days', v_owed_days,
                            'amount', v_cash - v_exp - v_sal - v_unpaid - v_bonus);
end $$;
revoke all on function public._adbiz_kassa_calc(uuid, uuid) from public, anon, authenticated;

-- The pay of the worker's day that is open now and not taken (A), 0 if none.
create or replace function public._adbiz_open_day_pay(p_user uuid)
returns numeric language sql stable security definer set search_path = public, pg_temp as $$
  select coalesce((
    select public._adbiz_day_pay(p_user, d.work_date)
      from adbiz_days d
     where d.user_id = p_user and d.work_date = public._adbiz_today() and d.status <> 'closed'
       and not exists (select 1 from adbiz_salary_payments p where p.user_id = p_user and p.work_date = d.work_date)
     limit 1), 0);
$$;
revoke all on function public._adbiz_open_day_pay(uuid) from public, anon, authenticated;

-- "Kassa bağlandı" (A): the day open now goes into this close with its pay.
create or replace function public.adbiz_kassa_close(p_user uuid default null)
returns uuid language plpgsql security definer set search_path = public, pg_temp as $$
declare v_user uuid := coalesce(p_user, auth.uid()); m adbiz_members; v_today date := public._adbiz_today();
        v_id uuid; k jsonb; v_day numeric;
begin
  if auth.uid() is null then raise exception 'not_authenticated' using errcode = '28000'; end if;
  select * into m from adbiz_members where user_id = v_user for update;
  if not found then raise exception 'not_found' using errcode = 'P0002'; end if;
  if not coalesce(public.is_chief_admin(), false) then
    raise exception 'not_allowed' using errcode = '42501';
  end if;
  select id into v_id from adbiz_kassa_closes
   where user_id = v_user and v2 and reopened_at is null and closed_at > now() - interval '15 seconds'
   order by closed_at desc limit 1;
  if v_id is not null then return v_id; end if;
  k := public._adbiz_kassa_calc(m.company_id, v_user);
  v_day := public._adbiz_open_day_pay(v_user);
  insert into adbiz_kassa_closes (company_id, user_id, from_date, through_date, cash, expenses, salary, amount, closed_by, v2, day_salary)
  values (m.company_id, v_user, least((k ->> 'from')::date, v_today), v_today,
          (k ->> 'cash')::numeric, (k ->> 'expenses')::numeric, (k ->> 'salary')::numeric + v_day,
          (k ->> 'amount')::numeric - v_day, auth.uid(), true, v_day)
  returning id into v_id;
  perform public._adbiz_log(m.company_id, 'kassa.close', 'member', v_user::text, null,
    k || jsonb_build_object('through', v_today, 'day_salary', v_day));
  return v_id;
end $$;

-- "Ödənildi" (B): the amount (default: the whole account) and the way it was
-- paid; a smaller amount leaves the rest in the account.
drop function if exists public.adbiz_bonus_pay(uuid);
create or replace function public.adbiz_bonus_pay(p_user uuid, p_amount numeric default null, p_method text default 'cash')
returns numeric language plpgsql security definer set search_path = public, pg_temp as $$
declare m adbiz_members; v_days numeric; v_through date; v_admin numeric; v_carry numeric; v_total numeric;
        v_amount numeric; v_id uuid;
begin
  if auth.uid() is null then raise exception 'not_authenticated' using errcode = '28000'; end if;
  if not coalesce(public.is_chief_admin(), false) then raise exception 'not_allowed' using errcode = '42501'; end if;
  if coalesce(p_method, '') not in ('cash', 'card') then raise exception 'invalid_argument' using errcode = '22023'; end if;
  select * into m from adbiz_members where user_id = p_user for update;
  if not found then raise exception 'not_found' using errcode = 'P0002'; end if;
  select coalesce(sum(b.extra + b.sunday), 0), max(b.work_date) into v_days, v_through
    from public._adbiz_bonus_days(m.company_id, p_user) b;
  select coalesce(sum(amount), 0) into v_admin from adbiz_admin_bonuses
   where company_id = m.company_id and user_id = p_user and taken_at is not null and removed_at is null and payout_id is null;
  select coalesce((select p.carry from adbiz_bonus_payouts p
                    where p.company_id = m.company_id and p.user_id = p_user and p.undone_at is null
                    order by p.paid_at desc limit 1), 0) into v_carry;
  v_total := round(v_days + v_admin + v_carry, 2);
  if v_total <= 0 then return 0; end if;  -- nothing to pay; a second tap changes nothing
  v_amount := round(coalesce(p_amount, v_total), 2);
  if v_amount <= 0 or v_amount > v_total then raise exception 'invalid_argument' using errcode = '22023'; end if;
  v_through := coalesce(v_through,
                        (select max(p.through_date) from adbiz_bonus_payouts p
                          where p.company_id = m.company_id and p.user_id = p_user and p.undone_at is null),
                        date '2000-01-01');
  insert into adbiz_bonus_payouts (company_id, user_id, through_date, amount, paid_by, method, carry)
  values (m.company_id, p_user, v_through, v_amount, auth.uid(), p_method, v_total - v_amount)
  returning id into v_id;
  update adbiz_admin_bonuses set payout_id = v_id
   where company_id = m.company_id and user_id = p_user and taken_at is not null and removed_at is null and payout_id is null;
  perform public._adbiz_log(m.company_id, 'bonus.pay', 'member', p_user::text, null,
    jsonb_build_object('amount', v_amount, 'method', p_method, 'left', v_total - v_amount,
                       'through', v_through, 'admin_bonus', v_admin));
  return v_amount;
end $$;

-- The panel row (B): the last payout carries its way of payment.
create or replace function public.adbiz_kassa(p_company uuid)
returns jsonb language plpgsql stable security definer set search_path = public, pg_temp as $$
declare v_today date := public._adbiz_today(); v_rows jsonb; v_hist jsonb;
begin
  if auth.uid() is null then raise exception 'not_authenticated' using errcode = '28000'; end if;
  if not public.adbiz_can_manage(p_company) then raise exception 'not_allowed' using errcode = '42501'; end if;
  select coalesce(jsonb_agg(jsonb_build_object(
           'user_id', m.user_id,
           'name', coalesce(nullif(btrim(u.full_name), ''), ''),
           'weekday', coalesce(r.weekday_amount, 20),
           'sunday', coalesce(r.sunday_amount, 10),
           'extra', coalesce(r.daily_extra, 0),
           'sunday_bonus', coalesce(r.sunday_bonus, false),
           'bonus_balance', public._adbiz_bonus_balance(p_company, m.user_id),
           'admin_open', public._adbiz_admin_bonus_open(m.user_id),
           'last_payout', (select jsonb_build_object('id', p.id, 'amount', p.amount, 'paid_at', p.paid_at, 'method', p.method)
                             from adbiz_bonus_payouts p
                            where p.company_id = p_company and p.user_id = m.user_id and p.undone_at is null
                            order by p.paid_at desc limit 1))
           || public._adbiz_kassa_calc(p_company, m.user_id)
           order by coalesce(nullif(btrim(u.full_name), ''), ''), m.user_id), '[]'::jsonb)
    into v_rows
    from adbiz_members m join users u on u.id = m.user_id
    left join lateral (select * from adbiz_salary_rates x where x.user_id = m.user_id and x.effective_from <= v_today
                        order by x.effective_from desc limit 1) r on true
   where m.company_id = p_company and m.is_active;
  select coalesce(jsonb_agg(jsonb_build_object(
           'id', k.id, 'user_id', k.user_id,
           'name', coalesce(nullif(btrim(u.full_name), ''), ''),
           'from', k.from_date, 'through', k.through_date,
           'cash', k.cash, 'expenses', k.expenses, 'salary', k.salary, 'amount', k.amount,
           'closed_at', k.closed_at, 'reopened_at', k.reopened_at,
           'closed_by_name', coalesce(nullif(btrim(b.full_name), ''), ''))
           order by k.closed_at desc), '[]'::jsonb)
    into v_hist
    from (select * from adbiz_kassa_closes where company_id = p_company order by closed_at desc limit 60) k
    join users u on u.id = k.user_id
    left join users b on b.id = k.closed_by;
  return jsonb_build_object('rows', v_rows, 'history', v_hist);
end $$;

-- The worker's Kassa page (A + B): today's salary = what this day really
-- took (a close made today that took the open day counts it once); card
-- payouts are not paid from the kassa.
create or replace function public.adbiz_kassa_detail(p_user uuid)
returns jsonb language plpgsql stable security definer set search_path = public, pg_temp as $$
declare m adbiz_members; v_today date := public._adbiz_today(); k jsonb;
        t_cash numeric; t_card numeric; t_exp numeric; t_sal numeric; t_closed numeric; v_hist jsonb; v_name text;
        v_last uuid; v_paid_today boolean;
begin
  if auth.uid() is null then raise exception 'not_authenticated' using errcode = '28000'; end if;
  select * into m from adbiz_members where user_id = p_user;
  if not found then raise exception 'not_found' using errcode = 'P0002'; end if;
  if not public.adbiz_can_manage(m.company_id) then raise exception 'not_allowed' using errcode = '42501'; end if;
  k := public._adbiz_kassa_calc(m.company_id, p_user);
  select coalesce(sum(e.amount) filter (where not coalesce(e.paid_card, false)), 0),
         coalesce(sum(e.amount) filter (where coalesce(e.paid_card, false)), 0)
    into t_cash, t_card
    from adbiz_entries e join adbiz_days d on d.id = e.day_id
   where d.company_id = m.company_id and d.user_id = p_user and d.work_date = v_today;
  select coalesce(sum(x.amount), 0) into t_exp
    from adbiz_expenses x join adbiz_days d on d.id = x.day_id
   where d.company_id = m.company_id and d.user_id = p_user and d.work_date = v_today;
  v_paid_today := exists (select 1 from adbiz_salary_payments where user_id = p_user and work_date = v_today);
  select coalesce(sum(amount), 0) into t_sal from adbiz_salary_payments where user_id = p_user and work_date = v_today;
  t_sal := t_sal + coalesce((select sum(u.amount) from public._adbiz_unpaid_days(m.company_id, p_user) u
                              where u.work_date = v_today), 0);
  -- Today's open day a close of today took in (and not taken / closed since).
  if not v_paid_today and not exists (select 1 from public._adbiz_unpaid_days(m.company_id, p_user) u where u.work_date = v_today) then
    t_sal := t_sal + coalesce((select sum(c.day_salary) from adbiz_kassa_closes c
                                where c.user_id = p_user and c.v2 and c.reopened_at is null
                                  and (c.closed_at at time zone 'Asia/Baku')::date = v_today), 0);
  end if;
  -- The account paid out today from the kassa ("Ödənildi", cash only).
  t_sal := t_sal + coalesce((select sum(p.amount) from adbiz_bonus_payouts p
                              where p.user_id = p_user and p.company_id = m.company_id and p.undone_at is null
                                and p.method = 'cash'
                                and (p.paid_at at time zone 'Asia/Baku')::date = v_today), 0);
  -- A cash payout of an earlier day taken back today came back today.
  t_sal := t_sal - coalesce((select sum(p.amount) from adbiz_bonus_payouts p
                              where p.user_id = p_user and p.company_id = m.company_id and p.undone_at is not null
                                and p.method = 'cash'
                                and (p.undone_at at time zone 'Asia/Baku')::date = v_today
                                and (p.paid_at at time zone 'Asia/Baku')::date < v_today), 0);
  select coalesce(sum(amount), 0) into t_closed from adbiz_kassa_closes
   where user_id = p_user and v2 and reopened_at is null and (closed_at at time zone 'Asia/Baku')::date = v_today;
  select id into v_last from adbiz_kassa_closes
   where user_id = p_user and v2 and reopened_at is null order by closed_at desc limit 1;
  select coalesce(nullif(btrim(full_name), ''), '') into v_name from users where id = p_user;
  select coalesce(jsonb_agg(jsonb_build_object(
           'id', c.id, 'user_id', c.user_id, 'name', v_name,
           'from', c.from_date, 'through', c.through_date, 'amount', c.amount, 'closed_at', c.closed_at,
           'reopened_at', c.reopened_at,
           'closed_by_name', coalesce(nullif(btrim(b.full_name), ''), '')) order by c.closed_at desc), '[]'::jsonb)
    into v_hist
    from (select * from adbiz_kassa_closes where user_id = p_user order by closed_at desc limit 60) c
    left join users b on b.id = c.closed_by;
  return jsonb_build_object(
    'user_id', p_user, 'name', v_name,
    'amount', k -> 'amount',
    'previous', (k ->> 'amount')::numeric - (t_cash - t_exp - t_sal) + t_closed,
    'cash_today', t_cash, 'card_today', t_card, 'salary_today', t_sal, 'expenses_today', t_exp,
    'closed_today', t_closed,
    'owed', k -> 'owed', 'owed_days', k -> 'owed_days', 'last_close_id', v_last,
    'weekday', coalesce((select r.weekday_amount from adbiz_salary_rates r where r.user_id = p_user
                         and r.effective_from <= v_today order by r.effective_from desc limit 1), 20),
    'sunday', coalesce((select r.sunday_amount from adbiz_salary_rates r where r.user_id = p_user
                        and r.effective_from <= v_today order by r.effective_from desc limit 1), 10),
    'salary_taken', v_paid_today,
    'sunday_bonus', coalesce((select r.sunday_bonus from adbiz_salary_rates r where r.user_id = p_user
                              and r.effective_from <= v_today order by r.effective_from desc limit 1), false),
    'history', v_hist);
end $$;

-- The account view (B): as 0153, the last payout also says how it was paid.
create or replace function public.adbiz_bonus(p_user uuid default null)
returns jsonb language plpgsql stable security definer set search_path = public, pg_temp as $$
declare v_user uuid := coalesce(p_user, auth.uid()); m adbiz_members; v_today date := public._adbiz_today();
        r adbiz_salary_rates; v_days jsonb; v_last jsonb; v_admin_days jsonb := '[]'::jsonb;
begin
  if auth.uid() is null then raise exception 'not_authenticated' using errcode = '28000'; end if;
  select * into m from adbiz_members where user_id = v_user;
  if not found then raise exception 'not_found' using errcode = 'P0002'; end if;
  if not ((v_user = auth.uid() and m.is_active) or public.adbiz_can_manage(m.company_id)) then
    raise exception 'not_allowed' using errcode = '42501';
  end if;
  r := public._adbiz_rate_row(v_user, v_today);
  select coalesce(jsonb_agg(jsonb_build_object('date', b.work_date, 'extra', b.extra, 'sunday', b.sunday)
                            order by b.work_date), '[]'::jsonb)
    into v_days from public._adbiz_bonus_days(m.company_id, v_user) b;
  select jsonb_build_object('amount', p.amount, 'through', p.through_date, 'paid_at', p.paid_at, 'method', p.method) into v_last
    from adbiz_bonus_payouts p where p.company_id = m.company_id and p.user_id = v_user and p.undone_at is null
   order by p.paid_at desc limit 1;
  if v_user <> auth.uid() and public.adbiz_can_manage(m.company_id) then
    select coalesce(jsonb_agg(d.work_date order by d.work_date), '[]'::jsonb) into v_admin_days
      from adbiz_days d
     where d.company_id = m.company_id and d.user_id = v_user and d.opened_by_admin
       and d.work_date > coalesce((select max(p.through_date) from adbiz_bonus_payouts p
                                    where p.company_id = m.company_id and p.user_id = v_user and p.undone_at is null),
                                  date '2000-01-01');
  end if;
  return jsonb_build_object(
    'user_id', v_user,
    'balance', public._adbiz_bonus_balance(m.company_id, v_user),
    'weekday', coalesce(r.weekday_amount, 20),
    'sunday', coalesce(r.sunday_amount, 10),
    'extra', coalesce(r.daily_extra, 0),
    'sunday_bonus', coalesce(r.sunday_bonus, false),
    'salary_today', public._adbiz_day_pay(v_user, v_today),
    'salary_taken', exists (select 1 from adbiz_salary_payments where user_id = v_user and work_date = v_today),
    'days', v_days,
    'admin_days', v_admin_days,
    'last_payout', v_last,
    'admin_open', public._adbiz_admin_bonus_open(v_user),
    'admin_taken', coalesce((select sum(amount) from adbiz_admin_bonuses
                              where company_id = m.company_id and user_id = v_user
                                and taken_at is not null and removed_at is null and payout_id is null), 0));
end $$;

revoke all on function public.adbiz_kassa_close(uuid) from public, anon;
revoke all on function public.adbiz_bonus_pay(uuid, numeric, text) from public, anon;
revoke all on function public.adbiz_kassa(uuid) from public, anon;
revoke all on function public.adbiz_kassa_detail(uuid) from public, anon;
revoke all on function public.adbiz_bonus(uuid) from public, anon;
grant execute on function public.adbiz_kassa_close(uuid) to authenticated;
grant execute on function public.adbiz_bonus_pay(uuid, numeric, text) to authenticated;
grant execute on function public.adbiz_kassa(uuid) to authenticated;
grant execute on function public.adbiz_kassa_detail(uuid) to authenticated;
grant execute on function public.adbiz_bonus(uuid) to authenticated;

commit;
notify pgrst, 'reload schema';
