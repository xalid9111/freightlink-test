-- 0153 — UTEP Reklam: Sundays, days opened by an admin, "Geri qaytar"
-- (owner, 06.12.2026, approved): "işçi işə gəlməyib, iş günü admin
-- səhifəsindən açılıbsa gün yazılmasın"; "işçi bazar günləri mənim icazəmlə
-- istirahət edir və hər bazar avtomatik qeyd etdiyim 20 AZN yazılmalıdır"
-- (B: 20 + 3.33); "bazar günü günü özü açsa heç nə yazılmasın"; "bu gündən";
-- "Ödənildi … səhvən basdığımda geri qaytarıla bilsin".
--
--  * adbiz_days.opened_by_admin: a day the owner / Baş admin opened for a
--    worker (adbiz_open_day_for, from now on). Such a day writes nothing to
--    the worker: no daily pay (owed / "Maaşı götür"), no "Hər gün əlavə".
--  * New-style rates (0150, sunday_bonus) from 06.12.2026: EVERY Sunday adds
--    "Hər gün əlavə" + the Sunday amount to the account by itself, whether
--    the worker came or not; a Sunday has no daily pay any more (opened or not).
--    Days before 06.12 and old-style rates count exactly as before.
--  * adbiz_bonus_unpay: the Baş admin takes back the LAST "Ödənildi"
--    (undone_at / undone_by; the row stays): the amount is in the account and
--    the kassa again, its admin bonuses unpaid again. Audited.
-- Forward-only, re-runnable; no data deleted; three columns added.
begin;

alter table public.adbiz_days add column if not exists opened_by_admin boolean not null default false;
alter table public.adbiz_bonus_payouts add column if not exists undone_at timestamptz;
alter table public.adbiz_bonus_payouts add column if not exists undone_by uuid references public.users(id) on delete set null;

-- The Sundays that pay by themselves start on this date.
create or replace function public._adbiz_auto_sunday_from()
returns date language sql immutable as $$ select date '2026-12-06' $$;
revoke all on function public._adbiz_auto_sunday_from() from public, anon, authenticated;

-- The daily pay of a date: a new-style Sunday from 06.12 pays none (the
-- Sunday goes to the account instead).
create or replace function public._adbiz_salary_rate(p_user uuid, p_date date)
returns numeric language plpgsql stable security definer set search_path = public, pg_temp as $$
declare r adbiz_salary_rates;
begin
  r := public._adbiz_rate_row(p_user, p_date);
  if r.id is null then
    return case when extract(isodow from p_date) = 7 then 10 else 20 end;
  end if;
  if extract(isodow from p_date) = 7 and not r.sunday_bonus then return r.sunday_amount; end if;
  if extract(isodow from p_date) = 7 and p_date >= public._adbiz_auto_sunday_from() then return 0; end if;
  return r.weekday_amount;
end $$;
revoke all on function public._adbiz_salary_rate(uuid, date) from public, anon, authenticated;

-- The daily pay of a worker's day: none for a day an admin opened.
create or replace function public._adbiz_day_pay(p_user uuid, p_date date)
returns numeric language sql stable security definer set search_path = public, pg_temp as $$
  select case when exists (select 1 from adbiz_days d where d.user_id = p_user and d.work_date = p_date and d.opened_by_admin)
              then 0 else public._adbiz_salary_rate(p_user, p_date) end;
$$;
revoke all on function public._adbiz_day_pay(uuid, date) from public, anon, authenticated;

-- "Yığılmış maaş" (0149): days with no pay (admin's day, a Sunday) are not owed.
create or replace function public._adbiz_unpaid_days(p_company uuid, p_user uuid)
returns table (work_date date, closed_at timestamptz, amount numeric)
language sql stable security definer set search_path = public, pg_temp as $$
  select x.work_date, x.closed_at, x.amount from (
    select d.work_date,
           coalesce(d.closed_at, ((d.work_date + 1)::timestamp at time zone 'Asia/Baku')) as closed_at,
           case when d.opened_by_admin then 0 else public._adbiz_salary_rate(p_user, d.work_date) end as amount
      from adbiz_days d
     where d.company_id = p_company and d.user_id = p_user
       and d.work_date >= date '2026-12-04'
       and (d.status = 'closed' or d.work_date < public._adbiz_today())
       and not exists (select 1 from adbiz_salary_payments p where p.user_id = p_user and p.work_date = d.work_date)
  ) x where x.amount > 0;
$$;
revoke all on function public._adbiz_unpaid_days(uuid, uuid) from public, anon, authenticated;

-- The account's days (0150): the worker's own opened days (not an admin's,
-- not a Sunday from 06.12) + every Sunday from 06.12 by itself.
create or replace function public._adbiz_bonus_days(p_company uuid, p_user uuid)
returns table (work_date date, extra numeric, sunday numeric)
language sql stable security definer set search_path = public, pg_temp as $$
  with paid as (
    select coalesce(max(p.through_date), date '2000-01-01') as through
      from adbiz_bonus_payouts p
     where p.company_id = p_company and p.user_id = p_user and p.undone_at is null
  ), days as (
    select d.work_date, r.daily_extra as extra,
           case when extract(isodow from d.work_date) = 7 then r.sunday_amount else 0 end as sunday
      from adbiz_days d
      cross join lateral (select * from adbiz_salary_rates x where x.user_id = p_user and x.effective_from <= d.work_date
                           order by x.effective_from desc limit 1) r
     where d.company_id = p_company and d.user_id = p_user and r.sunday_bonus
       and not d.opened_by_admin
       and not (extract(isodow from d.work_date) = 7 and d.work_date >= public._adbiz_auto_sunday_from())
    union all
    select g.day::date, r.daily_extra, r.sunday_amount
      from generate_series(public._adbiz_auto_sunday_from()::timestamp, public._adbiz_today()::timestamp,
                           interval '7 days') as g(day)
      cross join lateral (select * from adbiz_salary_rates x where x.user_id = p_user and x.effective_from <= g.day::date
                           order by x.effective_from desc limit 1) r
     where r.sunday_bonus
       and exists (select 1 from adbiz_members m where m.user_id = p_user and m.company_id = p_company and m.is_active)
  )
  select days.work_date, days.extra, days.sunday from days, paid where days.work_date > paid.through;
$$;
revoke all on function public._adbiz_bonus_days(uuid, uuid) from public, anon, authenticated;

-- The owner / Baş admin opens a day for a worker: marked as the admin's.
create or replace function public.adbiz_open_day_for(p_user uuid, p_date date)
returns uuid language plpgsql security definer set search_path = public, pg_temp as $$
declare m adbiz_members; v_target numeric; v_day uuid;
begin
  if auth.uid() is null then raise exception 'not_authenticated' using errcode = '28000'; end if;
  select * into m from adbiz_members where user_id = p_user;
  if not found or p_date is null or p_date > public._adbiz_today() then raise exception 'invalid_argument' using errcode = '22023'; end if;
  if not public.adbiz_can_manage(m.company_id) then raise exception 'not_allowed' using errcode = '42501'; end if;
  select id into v_day from adbiz_days where user_id = p_user and work_date = p_date;
  if v_day is not null then return v_day; end if;
  select coalesce(m.personal_target, c.daily_target) into v_target from adbiz_companies c where c.id = m.company_id;
  insert into adbiz_days (company_id, user_id, work_date, target, opened_by_admin)
  values (m.company_id, p_user, p_date, coalesce(v_target, 0), p_user <> auth.uid()) returning id into v_day;
  perform public._adbiz_log(m.company_id, 'day.open_for', 'day', v_day::text, null,
    jsonb_build_object('user_id', p_user, 'work_date', p_date, 'opened_by_admin', p_user <> auth.uid()));
  return v_day;
end $$;

-- "Maaşı götür" (0145): nothing to take on a day with no pay.
create or replace function public.adbiz_salary_take(p_user uuid default null)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare v_user uuid := coalesce(p_user, auth.uid()); m adbiz_members; v_today date := public._adbiz_today();
        p adbiz_salary_payments; v_amount numeric;
begin
  if auth.uid() is null then raise exception 'not_authenticated' using errcode = '28000'; end if;
  select * into m from adbiz_members where user_id = v_user;
  if not found then raise exception 'not_found' using errcode = 'P0002'; end if;
  if not ((v_user = auth.uid() and m.is_active) or coalesce(public.is_chief_admin(), false)) then
    raise exception 'not_allowed' using errcode = '42501';
  end if;
  select * into p from adbiz_salary_payments where user_id = v_user and work_date = v_today;
  if found then return jsonb_build_object('amount', p.amount, 'already', true); end if;
  v_amount := public._adbiz_day_pay(v_user, v_today);
  if v_amount <= 0 then return jsonb_build_object('amount', 0, 'already', false); end if;
  insert into adbiz_salary_payments (company_id, user_id, work_date, amount, paid_by)
  values (m.company_id, v_user, v_today, v_amount, auth.uid())
  on conflict (user_id, work_date) do nothing
  returning * into p;
  if p.id is null then
    select * into p from adbiz_salary_payments where user_id = v_user and work_date = v_today;
    return jsonb_build_object('amount', p.amount, 'already', true);
  end if;
  perform public._adbiz_log(m.company_id, 'salary.take', 'member', v_user::text, null,
    jsonb_build_object('date', v_today, 'amount', p.amount));
  return jsonb_build_object('amount', p.amount, 'already', false);
end $$;

-- The worker's kassa (0149): today's pay of his own day.
create or replace function public.adbiz_my_kassa()
returns jsonb language plpgsql stable security definer set search_path = public, pg_temp as $$
declare m adbiz_members; v_today date := public._adbiz_today(); k jsonb;
begin
  if auth.uid() is null then raise exception 'not_authenticated' using errcode = '28000'; end if;
  select * into m from adbiz_members where user_id = auth.uid() and is_active;
  if not found then raise exception 'not_found' using errcode = 'P0002'; end if;
  k := public._adbiz_kassa_calc(m.company_id, auth.uid());
  return jsonb_build_object(
    'amount', k -> 'amount',
    'owed', k -> 'owed', 'owed_days', k -> 'owed_days',
    'salary_today', public._adbiz_day_pay(auth.uid(), v_today),
    'salary_taken', exists (select 1 from adbiz_salary_payments where user_id = auth.uid() and work_date = v_today));
end $$;

-- Kassa (0150): a payout taken back returns to the kassa.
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
  select coalesce(sum(amount), 0) into v_sal
    from adbiz_salary_payments
   where company_id = p_company and user_id = p_user
     and case when v_last is null then work_date >= v_base else paid_at > v_last end;
  select coalesce(sum(u.amount), 0) into v_unpaid
    from public._adbiz_unpaid_days(p_company, p_user) u
   where v_last is null or u.closed_at > v_last;
  select coalesce(sum(u.amount), 0), count(*) into v_owed, v_owed_days
    from public._adbiz_unpaid_days(p_company, p_user) u;
  -- Paid out since the last close and not taken back, minus a payout of an
  -- earlier (closed) period taken back since then.
  select coalesce(sum(amount) filter (where undone_at is null and (v_last is null or paid_at > v_last)), 0)
       - coalesce(sum(amount) filter (where undone_at is not null and v_last is not null
                                        and paid_at <= v_last and undone_at > v_last), 0)
    into v_bonus
    from adbiz_bonus_payouts
   where company_id = p_company and user_id = p_user;
  return jsonb_build_object('from', coalesce((v_last at time zone 'Asia/Baku')::date, v_base),
                            'cash', v_cash, 'card', v_card, 'expenses', v_exp, 'salary', v_sal + v_unpaid + v_bonus,
                            'bonus_paid', v_bonus,
                            'owed', v_owed, 'owed_days', v_owed_days,
                            'amount', v_cash - v_exp - v_sal - v_unpaid - v_bonus);
end $$;
revoke all on function public._adbiz_kassa_calc(uuid, uuid) from public, anon, authenticated;

-- "Ödənildi" (0151): only payouts not taken back count as paid.
create or replace function public.adbiz_bonus_pay(p_user uuid)
returns numeric language plpgsql security definer set search_path = public, pg_temp as $$
declare m adbiz_members; v_days numeric; v_through date; v_admin numeric; v_amount numeric; v_id uuid;
begin
  if auth.uid() is null then raise exception 'not_authenticated' using errcode = '28000'; end if;
  if not coalesce(public.is_chief_admin(), false) then raise exception 'not_allowed' using errcode = '42501'; end if;
  select * into m from adbiz_members where user_id = p_user for update;
  if not found then raise exception 'not_found' using errcode = 'P0002'; end if;
  select coalesce(sum(b.extra + b.sunday), 0), max(b.work_date) into v_days, v_through
    from public._adbiz_bonus_days(m.company_id, p_user) b;
  select coalesce(sum(amount), 0) into v_admin from adbiz_admin_bonuses
   where company_id = m.company_id and user_id = p_user and taken_at is not null and removed_at is null and payout_id is null;
  v_amount := v_days + v_admin;
  if v_amount <= 0 then return 0; end if;  -- nothing to pay; a second tap changes nothing
  v_through := coalesce(v_through,
                        (select max(p.through_date) from adbiz_bonus_payouts p
                          where p.company_id = m.company_id and p.user_id = p_user and p.undone_at is null),
                        date '2000-01-01');
  insert into adbiz_bonus_payouts (company_id, user_id, through_date, amount, paid_by)
  values (m.company_id, p_user, v_through, v_amount, auth.uid())
  returning id into v_id;
  update adbiz_admin_bonuses set payout_id = v_id
   where company_id = m.company_id and user_id = p_user and taken_at is not null and removed_at is null and payout_id is null;
  perform public._adbiz_log(m.company_id, 'bonus.pay', 'member', p_user::text, null,
    jsonb_build_object('amount', v_amount, 'through', v_through, 'admin_bonus', v_admin));
  return v_amount;
end $$;

-- "Geri qaytar": the Baş admin takes back the worker's last "Ödənildi".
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
  update adbiz_admin_bonuses set payout_id = null where payout_id = p.id;
  perform public._adbiz_log(m.company_id, 'bonus.unpay', 'member', p_user::text,
    jsonb_build_object('id', p.id, 'amount', p.amount, 'through', p.through_date, 'paid_at', p.paid_at), null);
  return p.amount;
end $$;

-- "Hesabda yığılıb" (0151) + today's own pay + the days an admin opened
-- (shown to the owner / Baş admin only, never to the worker himself).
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
  select jsonb_build_object('amount', p.amount, 'through', p.through_date, 'paid_at', p.paid_at) into v_last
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

-- The worker's kassa page (0150): a payout taken back is not paid.
create or replace function public.adbiz_kassa_detail(p_user uuid)
returns jsonb language plpgsql stable security definer set search_path = public, pg_temp as $$
declare m adbiz_members; v_today date := public._adbiz_today(); k jsonb;
        t_cash numeric; t_card numeric; t_exp numeric; t_sal numeric; t_closed numeric; v_hist jsonb; v_name text;
        v_last uuid;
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
  select coalesce(sum(amount), 0) into t_sal from adbiz_salary_payments where user_id = p_user and work_date = v_today;
  t_sal := t_sal + coalesce((select sum(u.amount) from public._adbiz_unpaid_days(m.company_id, p_user) u
                              where u.work_date = v_today), 0);
  -- The account paid out today ("Ödənildi", 0150) was paid to the worker today.
  t_sal := t_sal + coalesce((select sum(p.amount) from adbiz_bonus_payouts p
                              where p.user_id = p_user and p.company_id = m.company_id and p.undone_at is null
                                and (p.paid_at at time zone 'Asia/Baku')::date = v_today), 0);
  -- A payout of an earlier day taken back today ("Geri qaytar", 0153) came back today.
  t_sal := t_sal - coalesce((select sum(p.amount) from adbiz_bonus_payouts p
                              where p.user_id = p_user and p.company_id = m.company_id and p.undone_at is not null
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
    'salary_taken', exists (select 1 from adbiz_salary_payments where user_id = p_user and work_date = v_today),
    'sunday_bonus', coalesce((select r.sunday_bonus from adbiz_salary_rates r where r.user_id = p_user
                              and r.effective_from <= v_today order by r.effective_from desc limit 1), false),
    'history', v_hist);
end $$;


-- The panel's rows (0151) + the last payout not taken back ("Geri qaytar").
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
           'last_payout', (select jsonb_build_object('id', p.id, 'amount', p.amount, 'paid_at', p.paid_at)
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

revoke all on function public.adbiz_open_day_for(uuid, date) from public, anon;
revoke all on function public.adbiz_salary_take(uuid) from public, anon;
revoke all on function public.adbiz_my_kassa() from public, anon;
revoke all on function public.adbiz_bonus_pay(uuid) from public, anon;
revoke all on function public.adbiz_bonus_unpay(uuid) from public, anon;
revoke all on function public.adbiz_bonus(uuid) from public, anon;
revoke all on function public.adbiz_kassa_detail(uuid) from public, anon;
revoke all on function public.adbiz_kassa(uuid) from public, anon;
grant execute on function public.adbiz_open_day_for(uuid, date) to authenticated;
grant execute on function public.adbiz_salary_take(uuid) to authenticated;
grant execute on function public.adbiz_my_kassa() to authenticated;
grant execute on function public.adbiz_bonus_pay(uuid) to authenticated;
grant execute on function public.adbiz_bonus_unpay(uuid) to authenticated;
grant execute on function public.adbiz_bonus(uuid) to authenticated;
grant execute on function public.adbiz_kassa_detail(uuid) to authenticated;
grant execute on function public.adbiz_kassa(uuid) to authenticated;

commit;
notify pgrst, 'reload schema';
