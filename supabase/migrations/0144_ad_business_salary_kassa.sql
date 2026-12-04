-- 0144 — UTEP Reklam: işçi maaşı + Kassa (owner, 04.12.2026: "işçi maaşı
-- bölməsini əlavə et. Günlük 20 azn. Bazar günləri 10 azn. Redaktə oluna
-- bilsin … günün yekununda … ayrıca qeyd yarat. Məqsəd kassadakı pulu aşkar
-- etməkdir"; "Kassa bağlandı … pul sabahkı gündən yenə hesablanmağa başlayır").
--
-- 1. Salary per worker: 20 AZN a weekday, 10 AZN on Sunday (Baku date) unless
--    the Baş admin set other amounts (adbiz_salary_set, both editable; counted
--    from the day it is changed, earlier days keep theirs; audited).
-- 2. When a day of a worker is closed (by him, the owner, the Baş admin or at
--    23:59 automatically) its salary is written once into adbiz_day_salaries —
--    a separate record; the existing figures (target, Mənfi, net) are untouched.
-- 3. Kassa per worker since the last "Kassa bağlandı": cash jobs (not paid by
--    card) − his rasxod − salary. Read only by the company's owner and the Baş
--    admin (adbiz_kassa). "Kassa bağlandı" (adbiz_kassa_close): the worker
--    himself or the Baş admin; the amount, the date and who closed it stay in
--    adbiz_kassa_closes; counting starts again from the next day.
--
-- Forward-only, re-runnable; only new tables, functions and one trigger;
-- nothing existing is changed or deleted. No direct reads / writes on the new
-- tables (functions only).
begin;

-- 1) Tables -------------------------------------------------------------------------
create table if not exists public.adbiz_salary_rates (
  id bigserial primary key,
  company_id uuid not null references public.adbiz_companies(id) on delete cascade,
  user_id uuid not null references public.users(id) on delete cascade,
  effective_from date not null,
  weekday_amount numeric(12,2) not null check (weekday_amount >= 0 and weekday_amount <= 100000),
  sunday_amount numeric(12,2) not null check (sunday_amount >= 0 and sunday_amount <= 100000),
  set_by uuid references public.users(id) on delete set null,
  created_at timestamptz not null default now(),
  unique (user_id, effective_from)
);

create table if not exists public.adbiz_day_salaries (
  day_id uuid primary key references public.adbiz_days(id) on delete cascade,
  company_id uuid not null references public.adbiz_companies(id) on delete cascade,
  user_id uuid not null references public.users(id) on delete cascade,
  work_date date not null,
  amount numeric(12,2) not null,
  created_at timestamptz not null default now()
);
create index if not exists idx_adbiz_day_salaries_user on public.adbiz_day_salaries(user_id, work_date);

create table if not exists public.adbiz_kassa_closes (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.adbiz_companies(id) on delete cascade,
  user_id uuid not null references public.users(id) on delete cascade,
  from_date date not null,
  through_date date not null,
  cash numeric(14,2) not null,
  expenses numeric(14,2) not null,
  salary numeric(14,2) not null,
  amount numeric(14,2) not null,
  closed_by uuid references public.users(id) on delete set null,
  closed_at timestamptz not null default now(),
  unique (user_id, through_date)
);
create index if not exists idx_adbiz_kassa_closes_company on public.adbiz_kassa_closes(company_id, closed_at desc);

alter table public.adbiz_salary_rates enable row level security;
alter table public.adbiz_day_salaries enable row level security;
alter table public.adbiz_kassa_closes enable row level security;
revoke all on public.adbiz_salary_rates from public, anon, authenticated;
revoke all on public.adbiz_day_salaries from public, anon, authenticated;
revoke all on public.adbiz_kassa_closes from public, anon, authenticated;
revoke all on sequence public.adbiz_salary_rates_id_seq from public, anon, authenticated;

-- 2) The salary of one day: the rate in force on that date (20 / 10 by default).
create or replace function public._adbiz_salary_rate(p_user uuid, p_date date)
returns numeric language sql stable security definer set search_path = public, pg_temp as $$
  select case when extract(isodow from p_date) = 7
              then coalesce((select sunday_amount from adbiz_salary_rates
                             where user_id = p_user and effective_from <= p_date
                             order by effective_from desc limit 1), 10)
              else coalesce((select weekday_amount from adbiz_salary_rates
                             where user_id = p_user and effective_from <= p_date
                             order by effective_from desc limit 1), 20)
         end;
$$;
revoke all on function public._adbiz_salary_rate(uuid, date) from public, anon, authenticated;

-- 3) A closed day writes its salary once (never blocks the close).
create or replace function public._adbiz_day_salary_trg()
returns trigger language plpgsql security definer set search_path = public, pg_temp as $$
begin
  if new.status = 'closed' then
    begin
      insert into adbiz_day_salaries (day_id, company_id, user_id, work_date, amount)
      values (new.id, new.company_id, new.user_id, new.work_date, public._adbiz_salary_rate(new.user_id, new.work_date))
      on conflict (day_id) do nothing;
    exception when others then null;
    end;
  end if;
  return new;
end $$;
revoke all on function public._adbiz_day_salary_trg() from public, anon, authenticated;

drop trigger if exists trg_adbiz_day_salary on public.adbiz_days;
create trigger trg_adbiz_day_salary
  after insert or update of status on public.adbiz_days
  for each row execute function public._adbiz_day_salary_trg();

-- 4) One worker's kassa since the day after his last close (first time: since
--    his first recorded salary day, else today).
create or replace function public._adbiz_kassa_calc(p_company uuid, p_user uuid)
returns jsonb language plpgsql stable security definer set search_path = public, pg_temp as $$
declare v_from date; v_cash numeric; v_exp numeric; v_sal numeric;
begin
  v_from := coalesce(
    (select max(through_date) + 1 from adbiz_kassa_closes where company_id = p_company and user_id = p_user),
    (select min(work_date) from adbiz_day_salaries where company_id = p_company and user_id = p_user),
    public._adbiz_today());
  select coalesce(sum(e.amount), 0) into v_cash
    from adbiz_entries e join adbiz_days d on d.id = e.day_id
   where d.company_id = p_company and d.user_id = p_user and d.work_date >= v_from and not coalesce(e.paid_card, false);
  select coalesce(sum(x.amount), 0) into v_exp
    from adbiz_expenses x join adbiz_days d on d.id = x.day_id
   where d.company_id = p_company and d.user_id = p_user and d.work_date >= v_from;
  select coalesce(sum(amount), 0) into v_sal
    from adbiz_day_salaries where company_id = p_company and user_id = p_user and work_date >= v_from;
  return jsonb_build_object('from', v_from, 'cash', v_cash, 'expenses', v_exp, 'salary', v_sal,
                            'amount', v_cash - v_exp - v_sal);
end $$;
revoke all on function public._adbiz_kassa_calc(uuid, uuid) from public, anon, authenticated;

-- 5) The owner's panel: every member's kassa, salary rates and the history.
create or replace function public.adbiz_kassa(p_company uuid)
returns jsonb language plpgsql stable security definer set search_path = public, pg_temp as $$
declare v_today date := public._adbiz_today(); v_rows jsonb; v_hist jsonb;
begin
  if auth.uid() is null then raise exception 'not_authenticated' using errcode = '28000'; end if;
  if not public.adbiz_can_manage(p_company) then raise exception 'not_allowed' using errcode = '42501'; end if;
  select coalesce(jsonb_agg(jsonb_build_object(
           'user_id', m.user_id,
           'name', coalesce(nullif(btrim(u.full_name), ''), ''),
           'weekday', coalesce((select r.weekday_amount from adbiz_salary_rates r where r.user_id = m.user_id
                                and r.effective_from <= v_today order by r.effective_from desc limit 1), 20),
           'sunday', coalesce((select r.sunday_amount from adbiz_salary_rates r where r.user_id = m.user_id
                               and r.effective_from <= v_today order by r.effective_from desc limit 1), 10))
           || public._adbiz_kassa_calc(p_company, m.user_id)
           order by coalesce(nullif(btrim(u.full_name), ''), ''), m.user_id), '[]'::jsonb)
    into v_rows
    from adbiz_members m join users u on u.id = m.user_id
   where m.company_id = p_company and m.is_active;
  select coalesce(jsonb_agg(jsonb_build_object(
           'id', k.id, 'user_id', k.user_id,
           'name', coalesce(nullif(btrim(u.full_name), ''), ''),
           'from', k.from_date, 'through', k.through_date,
           'cash', k.cash, 'expenses', k.expenses, 'salary', k.salary, 'amount', k.amount,
           'closed_at', k.closed_at,
           'closed_by_name', coalesce(nullif(btrim(b.full_name), ''), ''))
           order by k.closed_at desc), '[]'::jsonb)
    into v_hist
    from (select * from adbiz_kassa_closes where company_id = p_company order by closed_at desc limit 60) k
    join users u on u.id = k.user_id
    left join users b on b.id = k.closed_by;
  return jsonb_build_object('rows', v_rows, 'history', v_hist);
end $$;

-- 6) Salary amounts: the Baş admin only, both editable, counted from today.
create or replace function public.adbiz_salary_set(p_user uuid, p_weekday numeric, p_sunday numeric)
returns void language plpgsql security definer set search_path = public, pg_temp as $$
declare m adbiz_members; v_today date := public._adbiz_today(); v_old jsonb;
begin
  if auth.uid() is null then raise exception 'not_authenticated' using errcode = '28000'; end if;
  if not coalesce(public.is_chief_admin(), false) then raise exception 'not_allowed' using errcode = '42501'; end if;
  if p_weekday is null or p_sunday is null or p_weekday < 0 or p_sunday < 0
     or p_weekday > 100000 or p_sunday > 100000 then
    raise exception 'invalid_argument' using errcode = '22023';
  end if;
  select * into m from adbiz_members where user_id = p_user;
  if not found then raise exception 'not_found' using errcode = 'P0002'; end if;
  select jsonb_build_object('weekday', r.weekday_amount, 'sunday', r.sunday_amount) into v_old
    from adbiz_salary_rates r where r.user_id = p_user and r.effective_from <= v_today
   order by r.effective_from desc limit 1;
  v_old := coalesce(v_old, jsonb_build_object('weekday', 20, 'sunday', 10));
  insert into adbiz_salary_rates (company_id, user_id, effective_from, weekday_amount, sunday_amount, set_by)
  values (m.company_id, p_user, v_today, round(p_weekday, 2), round(p_sunday, 2), auth.uid())
  on conflict (user_id, effective_from) do update
    set weekday_amount = excluded.weekday_amount, sunday_amount = excluded.sunday_amount,
        set_by = excluded.set_by, created_at = now(), company_id = excluded.company_id;
  perform public._adbiz_log(m.company_id, 'salary.set', 'member', p_user::text, v_old,
    jsonb_build_object('weekday', round(p_weekday, 2), 'sunday', round(p_sunday, 2), 'from', v_today));
end $$;

-- 7) "Kassa bağlandı": the worker himself or the Baş admin. Once a day per
--    worker (a second tap returns the same close).
create or replace function public.adbiz_kassa_close(p_user uuid default null)
returns uuid language plpgsql security definer set search_path = public, pg_temp as $$
declare v_user uuid := coalesce(p_user, auth.uid()); m adbiz_members; v_today date := public._adbiz_today();
        v_id uuid; k jsonb;
begin
  if auth.uid() is null then raise exception 'not_authenticated' using errcode = '28000'; end if;
  select * into m from adbiz_members where user_id = v_user;
  if not found then raise exception 'not_found' using errcode = 'P0002'; end if;
  if not ((v_user = auth.uid() and m.is_active) or coalesce(public.is_chief_admin(), false)) then
    raise exception 'not_allowed' using errcode = '42501';
  end if;
  select id into v_id from adbiz_kassa_closes where user_id = v_user and through_date = v_today;
  if v_id is not null then return v_id; end if;
  k := public._adbiz_kassa_calc(m.company_id, v_user);
  insert into adbiz_kassa_closes (company_id, user_id, from_date, through_date, cash, expenses, salary, amount, closed_by)
  values (m.company_id, v_user, least((k ->> 'from')::date, v_today), v_today,
          (k ->> 'cash')::numeric, (k ->> 'expenses')::numeric, (k ->> 'salary')::numeric, (k ->> 'amount')::numeric,
          auth.uid())
  returning id into v_id;
  perform public._adbiz_log(m.company_id, 'kassa.close', 'member', v_user::text, null, k || jsonb_build_object('through', v_today));
  return v_id;
end $$;

-- 8) The worker's notebook: only whether his kassa was closed today (no amounts).
create or replace function public.adbiz_kassa_state()
returns jsonb language sql stable security definer set search_path = public, pg_temp as $$
  select jsonb_build_object('closed_today', exists (
    select 1 from adbiz_kassa_closes where user_id = auth.uid() and through_date = public._adbiz_today()));
$$;

revoke all on function public.adbiz_kassa(uuid) from public, anon;
revoke all on function public.adbiz_salary_set(uuid, numeric, numeric) from public, anon;
revoke all on function public.adbiz_kassa_close(uuid) from public, anon;
revoke all on function public.adbiz_kassa_state() from public, anon;
grant execute on function public.adbiz_kassa(uuid) to authenticated;
grant execute on function public.adbiz_salary_set(uuid, numeric, numeric) to authenticated;
grant execute on function public.adbiz_kassa_close(uuid) to authenticated;
grant execute on function public.adbiz_kassa_state() to authenticated;

commit;
notify pgrst, 'reload schema';
