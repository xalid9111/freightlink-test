-- 0150 — UTEP Reklam: "Hər gün əlavə" + "Bazar bonusu" (owner, 05.12.2026,
-- approved mockup): "gündəlik əlavə etdiyim məbləğ hər gün üçün qeyd olunaraq
-- hesablansın … bazar günü 10 + 3 … işçi 20 manat götürür, 13 manat hesabında
-- görünür, sabah 16, birisi gün 19"; "3 manat və 10 manat ödənilənə qədər
-- kassaya yazılmır … ay sonunda ödənildikdə kassadan çıxılsın, ödənilmədiyi
-- təqdirdə kassada qalsın"; "gündəlik 20 manat işçinin seçiminə bağlı olsun".
--
--  * adbiz_salary_rates.daily_extra (3 AZN) and .sunday_bonus (a rate saved by
--    the new form: Sunday's daily pay = the weekday amount, sunday_amount = a
--    bonus). Old rate rows keep their meaning (Sunday = sunday_amount, no
--    extra), so every day before the new save counts exactly as before.
--  * Every day the worker opened (adbiz_days row) under a new rate adds
--    daily_extra (+ sunday_amount on a Sunday) to his account
--    ("Hesabda yığılıb"). It stays in the kassa until the Baş admin presses
--    "Ödənildi" (adbiz_bonus_pay): then the balance (through the last counted day) is written to
--    adbiz_bonus_payouts and leaves the kassa; the account starts from 0.
--  * The daily pay (worker's choice, adbiz_salary_take / owed) is unchanged.
-- Forward-only, re-runnable; no data deleted; two columns + one table added.
begin;

alter table public.adbiz_salary_rates add column if not exists daily_extra numeric(12,2) not null default 0;
alter table public.adbiz_salary_rates add column if not exists sunday_bonus boolean not null default false;
do $$ begin
  if not exists (select 1 from pg_constraint where conname = 'adbiz_salary_rates_daily_extra_chk') then
    alter table public.adbiz_salary_rates add constraint adbiz_salary_rates_daily_extra_chk
      check (daily_extra >= 0 and daily_extra <= 100000);
  end if;
end $$;

create table if not exists public.adbiz_bonus_payouts (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.adbiz_companies(id) on delete cascade,
  user_id uuid not null references public.users(id) on delete cascade,
  through_date date not null,
  amount numeric(14,2) not null,
  paid_by uuid references public.users(id) on delete set null,
  paid_at timestamptz not null default now()
);
create index if not exists idx_adbiz_bonus_payouts_user on public.adbiz_bonus_payouts(user_id, paid_at desc);
alter table public.adbiz_bonus_payouts enable row level security;
revoke all on public.adbiz_bonus_payouts from public, anon, authenticated;

-- The rate row in force on a date.
create or replace function public._adbiz_rate_row(p_user uuid, p_date date)
returns public.adbiz_salary_rates language sql stable security definer set search_path = public, pg_temp as $$
  select * from adbiz_salary_rates where user_id = p_user and effective_from <= p_date
   order by effective_from desc limit 1;
$$;
revoke all on function public._adbiz_rate_row(uuid, date) from public, anon, authenticated;

-- The daily pay: a new-style rate pays the weekday amount on Sunday too.
create or replace function public._adbiz_salary_rate(p_user uuid, p_date date)
returns numeric language plpgsql stable security definer set search_path = public, pg_temp as $$
declare r adbiz_salary_rates;
begin
  r := public._adbiz_rate_row(p_user, p_date);
  if r.id is null then
    return case when extract(isodow from p_date) = 7 then 10 else 20 end;
  end if;
  if extract(isodow from p_date) = 7 and not r.sunday_bonus then return r.sunday_amount; end if;
  return r.weekday_amount;
end $$;
revoke all on function public._adbiz_salary_rate(uuid, date) from public, anon, authenticated;

-- Each opened day's addition to the account (new-style rates only).
create or replace function public._adbiz_bonus_days(p_company uuid, p_user uuid)
returns table (work_date date, extra numeric, sunday numeric)
language sql stable security definer set search_path = public, pg_temp as $$
  select d.work_date, r.daily_extra,
         case when extract(isodow from d.work_date) = 7 then r.sunday_amount else 0 end
    from adbiz_days d
    cross join lateral (select * from adbiz_salary_rates x where x.user_id = p_user and x.effective_from <= d.work_date
                         order by x.effective_from desc limit 1) r
   where d.company_id = p_company and d.user_id = p_user and r.sunday_bonus
     and d.work_date > coalesce((select max(p.through_date) from adbiz_bonus_payouts p
                                  where p.company_id = p_company and p.user_id = p_user), date '2000-01-01');
$$;
revoke all on function public._adbiz_bonus_days(uuid, uuid) from public, anon, authenticated;

create or replace function public._adbiz_bonus_balance(p_company uuid, p_user uuid)
returns numeric language sql stable security definer set search_path = public, pg_temp as $$
  select coalesce(sum(extra + sunday), 0) from public._adbiz_bonus_days(p_company, p_user);
$$;
revoke all on function public._adbiz_bonus_balance(uuid, uuid) from public, anon, authenticated;

-- Kassa (0149) + the bonus paid out leaves it (counted as salary).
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
  select coalesce(sum(amount), 0) into v_bonus
    from adbiz_bonus_payouts
   where company_id = p_company and user_id = p_user and (v_last is null or paid_at > v_last);
  return jsonb_build_object('from', coalesce((v_last at time zone 'Asia/Baku')::date, v_base),
                            'cash', v_cash, 'card', v_card, 'expenses', v_exp, 'salary', v_sal + v_unpaid + v_bonus,
                            'bonus_paid', v_bonus,
                            'owed', v_owed, 'owed_days', v_owed_days,
                            'amount', v_cash - v_exp - v_sal - v_unpaid - v_bonus);
end $$;
revoke all on function public._adbiz_kassa_calc(uuid, uuid) from public, anon, authenticated;

-- Salary amounts (0144) + "Hər gün əlavə": the Baş admin only, from today.
create or replace function public.adbiz_salary_set2(p_user uuid, p_weekday numeric, p_sunday numeric, p_extra numeric)
returns void language plpgsql security definer set search_path = public, pg_temp as $$
declare m adbiz_members; v_today date := public._adbiz_today(); v_old jsonb;
begin
  if auth.uid() is null then raise exception 'not_authenticated' using errcode = '28000'; end if;
  if not coalesce(public.is_chief_admin(), false) then raise exception 'not_allowed' using errcode = '42501'; end if;
  if p_weekday is null or p_sunday is null or p_extra is null or p_weekday < 0 or p_sunday < 0 or p_extra < 0
     or p_weekday > 100000 or p_sunday > 100000 or p_extra > 100000 then
    raise exception 'invalid_argument' using errcode = '22023';
  end if;
  select * into m from adbiz_members where user_id = p_user;
  if not found then raise exception 'not_found' using errcode = 'P0002'; end if;
  select jsonb_build_object('weekday', r.weekday_amount, 'sunday', r.sunday_amount, 'extra', r.daily_extra,
                            'sunday_bonus', r.sunday_bonus) into v_old
    from adbiz_salary_rates r where r.user_id = p_user and r.effective_from <= v_today
   order by r.effective_from desc limit 1;
  insert into adbiz_salary_rates (company_id, user_id, effective_from, weekday_amount, sunday_amount, daily_extra, sunday_bonus, set_by)
  values (m.company_id, p_user, v_today, round(p_weekday, 2), round(p_sunday, 2), round(p_extra, 2), true, auth.uid())
  on conflict (user_id, effective_from) do update
    set weekday_amount = excluded.weekday_amount, sunday_amount = excluded.sunday_amount,
        daily_extra = excluded.daily_extra, sunday_bonus = true,
        set_by = excluded.set_by, created_at = now(), company_id = excluded.company_id;
  perform public._adbiz_log(m.company_id, 'salary.set', 'member', p_user::text, v_old,
    jsonb_build_object('weekday', round(p_weekday, 2), 'sunday', round(p_sunday, 2), 'extra', round(p_extra, 2),
                       'sunday_bonus', true, 'from', v_today));
end $$;

-- "Hesabda yığılıb": the worker himself, the company's owner, the Baş admin.
create or replace function public.adbiz_bonus(p_user uuid default null)
returns jsonb language plpgsql stable security definer set search_path = public, pg_temp as $$
declare v_user uuid := coalesce(p_user, auth.uid()); m adbiz_members; v_today date := public._adbiz_today();
        r adbiz_salary_rates; v_days jsonb; v_last jsonb;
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
    from adbiz_bonus_payouts p where p.company_id = m.company_id and p.user_id = v_user
   order by p.paid_at desc limit 1;
  return jsonb_build_object(
    'user_id', v_user,
    'balance', public._adbiz_bonus_balance(m.company_id, v_user),
    'weekday', coalesce(r.weekday_amount, 20),
    'sunday', coalesce(r.sunday_amount, 10),
    'extra', coalesce(r.daily_extra, 0),
    'sunday_bonus', coalesce(r.sunday_bonus, false),
    'salary_today', public._adbiz_salary_rate(v_user, v_today),
    'salary_taken', exists (select 1 from adbiz_salary_payments where user_id = v_user and work_date = v_today),
    'days', v_days,
    'last_payout', v_last);
end $$;

-- "Ödənildi": the Baş admin pays the whole account; it leaves the kassa.
create or replace function public.adbiz_bonus_pay(p_user uuid)
returns numeric language plpgsql security definer set search_path = public, pg_temp as $$
declare m adbiz_members; v_amount numeric; v_through date;
begin
  if auth.uid() is null then raise exception 'not_authenticated' using errcode = '28000'; end if;
  if not coalesce(public.is_chief_admin(), false) then raise exception 'not_allowed' using errcode = '42501'; end if;
  select * into m from adbiz_members where user_id = p_user for update;
  if not found then raise exception 'not_found' using errcode = 'P0002'; end if;
  select coalesce(sum(b.extra + b.sunday), 0), max(b.work_date) into v_amount, v_through
    from public._adbiz_bonus_days(m.company_id, p_user) b;
  if v_amount <= 0 then return 0; end if;  -- nothing to pay; a second tap changes nothing
  -- Paid through the last counted day: a day opened later (today too) counts next time.
  insert into adbiz_bonus_payouts (company_id, user_id, through_date, amount, paid_by)
  values (m.company_id, p_user, v_through, v_amount, auth.uid());
  perform public._adbiz_log(m.company_id, 'bonus.pay', 'member', p_user::text, null,
    jsonb_build_object('amount', v_amount, 'through', v_through));
  return v_amount;
end $$;

-- The worker's kassa page (0149): today's payout counts as paid today.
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
                              where p.user_id = p_user and p.company_id = m.company_id
                                and (p.paid_at at time zone 'Asia/Baku')::date = v_today), 0);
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

-- The panel's rows (0149) also carry the extra, the Sunday meaning and the account.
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
           'bonus_balance', public._adbiz_bonus_balance(p_company, m.user_id))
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

revoke all on function public.adbiz_salary_set2(uuid, numeric, numeric, numeric) from public, anon;
revoke all on function public.adbiz_bonus(uuid) from public, anon;
revoke all on function public.adbiz_bonus_pay(uuid) from public, anon;
revoke all on function public.adbiz_kassa(uuid) from public, anon;
revoke all on function public.adbiz_kassa_detail(uuid) from public, anon;
grant execute on function public.adbiz_salary_set2(uuid, numeric, numeric, numeric) to authenticated;
grant execute on function public.adbiz_bonus(uuid) to authenticated;
grant execute on function public.adbiz_bonus_pay(uuid) to authenticated;
grant execute on function public.adbiz_kassa(uuid) to authenticated;
grant execute on function public.adbiz_kassa_detail(uuid) to authenticated;

commit;
notify pgrst, 'reload schema';
