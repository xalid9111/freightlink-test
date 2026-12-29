-- 0162 — UTEP Reklam (owner, 29.12.2026: "Pulu ödədim, amma 50 AZN yazılıb"
-- → "Hazırla"): "Ödənildi" paid only the account (daily extra, Sunday and
-- admin bonuses); the piled-up daily pay ("Yığılmış maaş", closed days the
-- worker did not take) stayed in "Hesabda yığılıb" and nothing could settle it.
--  * adbiz_bonus_pay(…, p_salary true) pays both: those days get their pay
--    record (payout_id), the rest of a smaller amount stays (salary_carry /
--    carry); the daily pay goes first.
--  * The kassa: that daily pay had already left it, so a cash payout never takes
--    it twice; paid by card it comes back into the kassa.
--  * "Geri qaytar" gives both back; "Bu ay götürdüyü" counts it with the payout.
--  * Without p_salary (the app before this change) everything is as before.
-- Forward-only, re-runnable; nothing is changed by running it.
begin;

alter table public.adbiz_salary_payments add column if not exists payout_id uuid;
create index if not exists idx_adbiz_salary_payments_payout on public.adbiz_salary_payments(payout_id) where payout_id is not null;
alter table public.adbiz_bonus_payouts add column if not exists salary numeric(14,2) not null default 0;
alter table public.adbiz_bonus_payouts add column if not exists salary_carry numeric(14,2) not null default 0;

-- What the last payout left of the piled-up daily pay.
create or replace function public._adbiz_salary_carry(p_company uuid, p_user uuid)
returns numeric language sql stable security definer set search_path = public, pg_temp as $$
  select coalesce((select p.salary_carry from adbiz_bonus_payouts p
                    where p.company_id = p_company and p.user_id = p_user and p.undone_at is null
                    order by p.paid_at desc limit 1), 0);
$$;
revoke all on function public._adbiz_salary_carry(uuid, uuid) from public, anon, authenticated;

-- A deleted day takes its pay with it (0148), also out of the payout that paid it.
create or replace function public._adbiz_salary_payment_gone()
returns trigger language plpgsql security definer set search_path = public, pg_temp as $$
begin
  update adbiz_bonus_payouts set salary = greatest(salary - old.amount, 0)
   where id = old.payout_id and undone_at is null;
  return null;
end $$;
revoke all on function public._adbiz_salary_payment_gone() from public, anon, authenticated;
drop trigger if exists adbiz_salary_payment_gone on public.adbiz_salary_payments;
create trigger adbiz_salary_payment_gone after delete on public.adbiz_salary_payments
  for each row when (old.payout_id is not null) execute function public._adbiz_salary_payment_gone();

create or replace function public._adbiz_kassa_calc(p_company uuid, p_user uuid)
returns jsonb language plpgsql stable security definer set search_path = public, pg_temp as $$
declare v_last timestamptz; v_base date := date '2026-12-04'; v_cash numeric; v_card numeric; v_exp numeric; v_sal numeric;
        v_unpaid numeric; v_owed numeric; v_owed_days integer; v_bonus numeric; v_adj numeric;
        v_back numeric;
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
  -- + what the last payout left of the daily pay (0162); it left the kassa already.
  v_owed := v_owed + public._adbiz_salary_carry(p_company, p_user);
  -- Cash payouts since the last close not taken back, minus a cash payout of
  -- an earlier (closed) period taken back since then. Card payouts: never.
  select coalesce(sum(amount) filter (where undone_at is null and (v_last is null or paid_at > v_last)), 0)
       - coalesce(sum(amount) filter (where undone_at is not null and v_last is not null
                                        and paid_at <= v_last and undone_at > v_last), 0)
    into v_bonus
    from adbiz_bonus_payouts
   where company_id = p_company and user_id = p_user and method = 'cash';
  -- The Baş admin's cash corrections (0157) of this period; one deleted since
  -- the last close that belonged to an earlier period comes back.
  select coalesce(sum(amount) filter (where deleted_at is null and (v_last is null or created_at > v_last)), 0)
       - coalesce(sum(amount) filter (where deleted_at is not null and v_last is not null
                                        and created_at <= v_last and deleted_at > v_last), 0)
    into v_adj
    from adbiz_pay_adjustments
   where company_id = p_company and user_id = p_user and method = 'cash';
  -- The piled-up daily pay left the kassa when its day closed; paid by card it
  -- comes back (0162), and leaves again when that payout is taken back.
  select coalesce(sum(salary) filter (where undone_at is null and (v_last is null or paid_at > v_last)), 0)
       - coalesce(sum(salary) filter (where undone_at is not null and v_last is not null
                                        and paid_at <= v_last and undone_at > v_last), 0)
    into v_back
    from adbiz_bonus_payouts
   where company_id = p_company and user_id = p_user and method = 'card';
  return jsonb_build_object('from', coalesce((v_last at time zone 'Asia/Baku')::date, v_base),
                            'cash', v_cash, 'card', v_card, 'expenses', v_exp, 'salary', v_sal + v_unpaid + v_bonus + v_adj - v_back,
                            'bonus_paid', v_bonus,
                            'owed', v_owed, 'owed_days', v_owed_days,
                            'amount', v_cash - v_exp - v_sal - v_unpaid - v_bonus - v_adj + v_back);
end $$;

drop function if exists public.adbiz_bonus_pay(uuid, numeric, text);
create or replace function public.adbiz_bonus_pay(p_user uuid, p_amount numeric default null, p_method text default 'cash',
                                                  p_salary boolean default false)
returns numeric language plpgsql security definer set search_path = public, pg_temp as $$
declare m adbiz_members; v_days numeric; v_through date; v_admin numeric; v_carry numeric; v_account numeric;
        v_left numeric; v_owed numeric := 0; v_total numeric; v_amount numeric; v_salary numeric; v_id uuid := gen_random_uuid();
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
  v_account := round(v_days + v_admin + v_carry, 2);
  v_left := public._adbiz_salary_carry(m.company_id, p_user);
  if coalesce(p_salary, false) then
    -- Every closed day not taken is settled by this payout.
    with s as (
      insert into adbiz_salary_payments (company_id, user_id, work_date, amount, paid_by, payout_id)
      select m.company_id, p_user, u.work_date, u.amount, auth.uid(), v_id
        from public._adbiz_unpaid_days(m.company_id, p_user) u
      on conflict (user_id, work_date) do nothing
      returning amount)
    select coalesce(sum(amount), 0) into v_owed from s;
    v_owed := v_owed + v_left;
  end if;
  v_total := v_account + v_owed;
  if v_total <= 0 then return 0; end if;  -- nothing to pay; a second tap changes nothing
  v_amount := round(coalesce(p_amount, v_total), 2);
  if v_amount <= 0 or v_amount > v_total then raise exception 'invalid_argument' using errcode = '22023'; end if;
  v_salary := least(v_amount, v_owed);  -- a smaller amount pays the daily pay first
  v_through := coalesce(v_through,
                        (select max(p.through_date) from adbiz_bonus_payouts p
                          where p.company_id = m.company_id and p.user_id = p_user and p.undone_at is null),
                        date '2000-01-01');
  insert into adbiz_bonus_payouts (id, company_id, user_id, through_date, amount, paid_by, method, carry, salary, salary_carry)
  values (v_id, m.company_id, p_user, v_through, v_amount - v_salary, auth.uid(), p_method,
          v_account - (v_amount - v_salary), v_salary,
          case when coalesce(p_salary, false) then v_owed - v_salary else v_left end);
  update adbiz_admin_bonuses set payout_id = v_id
   where company_id = m.company_id and user_id = p_user and taken_at is not null and removed_at is null and payout_id is null;
  perform public._adbiz_log(m.company_id, 'bonus.pay', 'member', p_user::text, null,
    jsonb_build_object('amount', v_amount, 'method', p_method, 'left', v_total - v_amount,
                       'through', v_through, 'admin_bonus', v_admin, 'salary', v_salary));
  return v_amount;
end $$;

create or replace function public.adbiz_bonus_unpay(p_user uuid)
returns numeric language plpgsql security definer set search_path = public, pg_temp as $$
declare m adbiz_members; p adbiz_bonus_payouts;
begin
  if auth.uid() is null then raise exception 'not_authenticated' using errcode = '28000'; end if;
  if not coalesce(public.is_chief_admin(), false) then raise exception 'not_allowed' using errcode = '42501'; end if;
  select * into m from adbiz_members where user_id = p_user for update;
  if not found then raise exception 'not_found' using errcode = 'P0002'; end if;
  select * into p from adbiz_bonus_payouts
   where company_id = m.company_id and user_id = p_user and undone_at is null
   order by paid_at desc limit 1 for update;
  if not found then return 0; end if;  -- nothing paid; a second tap changes nothing
  update adbiz_bonus_payouts set undone_at = now(), undone_by = auth.uid() where id = p.id;
  -- The daily pay it settled is not paid again (0162; the payout and the log keep it).
  delete from adbiz_salary_payments where payout_id = p.id;
  update adbiz_admin_bonuses set payout_id = null where payout_id = p.id;
  perform public._adbiz_log(m.company_id, 'bonus.unpay', 'member', p_user::text,
    jsonb_build_object('id', p.id, 'amount', p.amount + p.salary, 'salary', p.salary, 'through', p.through_date, 'paid_at', p.paid_at), null);
  return p.amount + p.salary;
end $$;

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
           'salary_pay', true,
           'admin_open', public._adbiz_admin_bonus_open(m.user_id),
           'last_payout', (select jsonb_build_object('id', p.id, 'amount', p.amount + p.salary, 'salary', p.salary, 'paid_at', p.paid_at, 'method', p.method)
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
  -- The Baş admin's cash corrections made today (0157), minus an earlier one deleted today.
  t_sal := t_sal + coalesce((select sum(a.amount) from adbiz_pay_adjustments a
                              where a.user_id = p_user and a.company_id = m.company_id and a.method = 'cash'
                                and a.deleted_at is null and (a.created_at at time zone 'Asia/Baku')::date = v_today), 0);
  t_sal := t_sal - coalesce((select sum(a.amount) from adbiz_pay_adjustments a
                              where a.user_id = p_user and a.company_id = m.company_id and a.method = 'cash'
                                and a.deleted_at is not null
                                and (a.deleted_at at time zone 'Asia/Baku')::date = v_today
                                and (a.created_at at time zone 'Asia/Baku')::date < v_today), 0);
  -- Piled-up daily pay paid by card today came back into the kassa (0162).
  t_sal := t_sal - coalesce((select sum(p.salary) from adbiz_bonus_payouts p
                              where p.user_id = p_user and p.company_id = m.company_id and p.undone_at is null
                                and p.method = 'card'
                                and (p.paid_at at time zone 'Asia/Baku')::date = v_today), 0)
                 + coalesce((select sum(p.salary) from adbiz_bonus_payouts p
                              where p.user_id = p_user and p.company_id = m.company_id and p.undone_at is not null
                                and p.method = 'card'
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
  select jsonb_build_object('amount', p.amount + p.salary, 'through', p.through_date, 'paid_at', p.paid_at, 'method', p.method) into v_last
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

create or replace function public.adbiz_month_taken(p_user uuid default null, p_year integer default null, p_month integer default null)
returns jsonb language plpgsql stable security definer set search_path = public, pg_temp as $$
declare v_user uuid := coalesce(p_user, auth.uid()); m adbiz_members; v_today date := public._adbiz_today();
        v_from date; v_to date; v_manager boolean; v_sal numeric; v_days integer; v_cash numeric; v_card numeric;
        v_adj numeric; v_owed numeric; v_items jsonb;
begin
  if auth.uid() is null then raise exception 'not_authenticated' using errcode = '28000'; end if;
  select * into m from adbiz_members where user_id = v_user;
  if not found then raise exception 'not_found' using errcode = 'P0002'; end if;
  v_manager := v_user <> auth.uid() and public.adbiz_can_manage(m.company_id);
  if not ((v_user = auth.uid() and m.is_active) or v_manager or coalesce(public.is_chief_admin(), false)) then
    raise exception 'not_allowed' using errcode = '42501';
  end if;
  v_manager := v_manager or (coalesce(public.is_chief_admin(), false) and v_user <> auth.uid());
  if p_year is not null and (p_year not between 2000 and 2100 or p_month is null or p_month not between 1 and 12) then
    raise exception 'invalid_argument' using errcode = '22023';
  end if;
  v_from := make_date(coalesce(p_year, extract(year from v_today)::int), coalesce(p_month, extract(month from v_today)::int), 1);
  v_to := (v_from + interval '1 month')::date;
  select coalesce(sum(amount), 0), count(*) into v_sal, v_days from adbiz_salary_payments
   where company_id = m.company_id and user_id = v_user and work_date >= v_from and work_date < v_to and amount > 0
     and payout_id is null;  -- settled by "Ödənildi" = counted with that payout (0162)
  select coalesce(sum(amount + salary) filter (where method = 'cash'), 0), coalesce(sum(amount + salary) filter (where method = 'card'), 0)
    into v_cash, v_card from adbiz_bonus_payouts
   where company_id = m.company_id and user_id = v_user and undone_at is null
     and (paid_at at time zone 'Asia/Baku')::date >= v_from and (paid_at at time zone 'Asia/Baku')::date < v_to;
  select coalesce(sum(amount), 0) into v_adj from adbiz_pay_adjustments
   where company_id = m.company_id and user_id = v_user and deleted_at is null and work_date >= v_from and work_date < v_to;
  select coalesce(sum(u.amount), 0) into v_owed from public._adbiz_unpaid_days(m.company_id, v_user) u
   where u.work_date >= v_from and u.work_date < v_to;
  if v_today >= v_from and v_today < v_to then v_owed := v_owed + public._adbiz_salary_carry(m.company_id, v_user); end if;
  select coalesce(jsonb_agg(x.j order by x.d desc, x.t desc), '[]'::jsonb) into v_items from (
    select p.work_date as d, p.paid_at as t,
           jsonb_build_object('kind', 'salary', 'date', p.work_date, 'amount', p.amount) as j
      from adbiz_salary_payments p
     where p.company_id = m.company_id and p.user_id = v_user and p.work_date >= v_from and p.work_date < v_to and p.amount > 0 and p.payout_id is null
    union all
    select (b.paid_at at time zone 'Asia/Baku')::date, b.paid_at,
           jsonb_build_object('kind', 'payout', 'date', (b.paid_at at time zone 'Asia/Baku')::date, 'amount', b.amount + b.salary, 'method', b.method)
      from adbiz_bonus_payouts b
     where b.company_id = m.company_id and b.user_id = v_user and b.undone_at is null
       and (b.paid_at at time zone 'Asia/Baku')::date >= v_from and (b.paid_at at time zone 'Asia/Baku')::date < v_to
    union all
    select a.work_date, a.created_at,
           jsonb_build_object('kind', 'adjust', 'id', case when v_manager then a.id end, 'date', a.work_date,
                              'amount', a.amount, 'method', a.method, 'note', a.note, 'type', a.kind,
                              'by', case when v_manager then coalesce((select nullif(btrim(u.full_name), '') from users u
                                                                      where u.id = a.created_by), '') end)
      from adbiz_pay_adjustments a
     where (v_manager or a.kind is not null) and a.company_id = m.company_id and a.user_id = v_user and a.deleted_at is null
       and a.work_date >= v_from and a.work_date < v_to
  ) x;
  return jsonb_build_object(
    'user_id', v_user, 'year', extract(year from v_from)::int, 'month', extract(month from v_from)::int,
    'total', v_sal + v_cash + v_card + v_adj,
    'salary', v_sal, 'salary_days', v_days, 'payout_cash', v_cash, 'payout_card', v_card,
    'adjust', case when v_manager then v_adj else null end,
    'owed', v_owed,
    'can_edit', coalesce(public.is_chief_admin(), false),
    'items', v_items);
end $$;

revoke all on function public._adbiz_kassa_calc(uuid, uuid) from public, anon, authenticated;
revoke all on function public.adbiz_bonus_pay(uuid, numeric, text, boolean) from public, anon;
grant execute on function public.adbiz_bonus_pay(uuid, numeric, text, boolean) to authenticated;
revoke all on function public.adbiz_bonus_unpay(uuid) from public, anon;
grant execute on function public.adbiz_bonus_unpay(uuid) to authenticated;
revoke all on function public.adbiz_kassa(uuid) from public, anon;
grant execute on function public.adbiz_kassa(uuid) to authenticated;
revoke all on function public.adbiz_kassa_detail(uuid) from public, anon;
grant execute on function public.adbiz_kassa_detail(uuid) to authenticated;
revoke all on function public.adbiz_bonus(uuid) from public, anon;
grant execute on function public.adbiz_bonus(uuid) to authenticated;
revoke all on function public.adbiz_month_taken(uuid, integer, integer) from public, anon;
grant execute on function public.adbiz_month_taken(uuid, integer, integer) to authenticated;

commit;
notify pgrst, 'reload schema';
