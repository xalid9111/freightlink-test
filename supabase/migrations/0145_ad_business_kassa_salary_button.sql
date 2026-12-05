-- 0145 — UTEP Reklam: Kassa, maaş düymə ilə (owner, 05.12.2026: "Maaşı
-- götürdüm basır … Əməkdaşlığınız üçün təşəkkürlər"; "Kassa bağlandı
-- basılanda kassadan pul götürülmüş sayılır. Kassa 0-dan başlayır …
-- kartla ödənən kassadan çıxılır … bağlanmamış kassa məbləğ olaraq işçi
-- ekranında göstərilir"; "04.12-dən, maaşı ilə").
--
-- 1. The salary leaves the kassa only when the worker presses "Maaşı
--    götürdüm" (once a day; today's amount: weekday / Sunday, 0144's rates).
--    The automatic salary at the day's close (0144 trigger) is switched off;
--    its rows stay in adbiz_day_salaries, unused.
-- 2. "Kassa bağlandı" = the money is taken: the kassa starts again from 0 at
--    that moment (jobs / rasxod / salary written after it count). Closes made
--    with 0144 stay in the history but do not cut the count (v2 = false).
-- 3. A worker without a 0145 close counts from 04.12.2026; 04.12's salary is
--    recorded once for everyone who worked that day.
-- 4. The worker reads only his own kassa amount (adbiz_my_kassa); the owner /
--    Baş admin read the full page (adbiz_kassa_detail).
--
-- Forward-only, re-runnable; no data deleted. One unique rule (one close a
-- day) is lifted so the money can be taken more than once a day.
begin;

create table if not exists public.adbiz_salary_payments (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.adbiz_companies(id) on delete cascade,
  user_id uuid not null references public.users(id) on delete cascade,
  work_date date not null,
  amount numeric(12,2) not null check (amount >= 0),
  paid_by uuid references public.users(id) on delete set null,
  paid_at timestamptz not null default now(),
  unique (user_id, work_date)
);
alter table public.adbiz_salary_payments enable row level security;
revoke all on public.adbiz_salary_payments from public, anon, authenticated;

alter table public.adbiz_kassa_closes add column if not exists v2 boolean not null default false;
alter table public.adbiz_kassa_closes drop constraint if exists adbiz_kassa_closes_user_id_through_date_key;

-- No automatic salary at the day's close any more.
drop trigger if exists trg_adbiz_day_salary on public.adbiz_days;

-- 04.12.2026: the day's salary once for everyone who worked that day.
insert into public.adbiz_salary_payments (company_id, user_id, work_date, amount, paid_at)
select distinct on (d.user_id) d.company_id, d.user_id, d.work_date,
       public._adbiz_salary_rate(d.user_id, d.work_date),
       (timestamp '2026-12-04 23:59:59' at time zone 'Asia/Baku')
  from public.adbiz_days d
 where d.work_date = date '2026-12-04'
on conflict (user_id, work_date) do nothing;

-- The kassa since the last close (0145), else since 04.12.2026.
create or replace function public._adbiz_kassa_calc(p_company uuid, p_user uuid)
returns jsonb language plpgsql stable security definer set search_path = public, pg_temp as $$
declare v_last timestamptz; v_base date := date '2026-12-04'; v_cash numeric; v_card numeric; v_exp numeric; v_sal numeric;
begin
  select max(closed_at) into v_last from adbiz_kassa_closes
   where company_id = p_company and user_id = p_user and v2;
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
  return jsonb_build_object('from', coalesce((v_last at time zone 'Asia/Baku')::date, v_base),
                            'cash', v_cash, 'card', v_card, 'expenses', v_exp, 'salary', v_sal,
                            'amount', v_cash - v_exp - v_sal);
end $$;
revoke all on function public._adbiz_kassa_calc(uuid, uuid) from public, anon, authenticated;

-- "Maaşı götürdüm": the worker himself (or the Baş admin), once a day.
create or replace function public.adbiz_salary_take(p_user uuid default null)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare v_user uuid := coalesce(p_user, auth.uid()); m adbiz_members; v_today date := public._adbiz_today();
        p adbiz_salary_payments;
begin
  if auth.uid() is null then raise exception 'not_authenticated' using errcode = '28000'; end if;
  select * into m from adbiz_members where user_id = v_user;
  if not found then raise exception 'not_found' using errcode = 'P0002'; end if;
  if not ((v_user = auth.uid() and m.is_active) or coalesce(public.is_chief_admin(), false)) then
    raise exception 'not_allowed' using errcode = '42501';
  end if;
  select * into p from adbiz_salary_payments where user_id = v_user and work_date = v_today;
  if found then return jsonb_build_object('amount', p.amount, 'already', true); end if;
  insert into adbiz_salary_payments (company_id, user_id, work_date, amount, paid_by)
  values (m.company_id, v_user, v_today, public._adbiz_salary_rate(v_user, v_today), auth.uid())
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

-- "Kassa bağlandı": the worker himself or the Baş admin; the money is taken,
-- the kassa starts again from 0. A second tap within 15 s = the same close.
create or replace function public.adbiz_kassa_close(p_user uuid default null)
returns uuid language plpgsql security definer set search_path = public, pg_temp as $$
declare v_user uuid := coalesce(p_user, auth.uid()); m adbiz_members; v_today date := public._adbiz_today();
        v_id uuid; k jsonb;
begin
  if auth.uid() is null then raise exception 'not_authenticated' using errcode = '28000'; end if;
  select * into m from adbiz_members where user_id = v_user for update;
  if not found then raise exception 'not_found' using errcode = 'P0002'; end if;
  if not ((v_user = auth.uid() and m.is_active) or coalesce(public.is_chief_admin(), false)) then
    raise exception 'not_allowed' using errcode = '42501';
  end if;
  select id into v_id from adbiz_kassa_closes
   where user_id = v_user and v2 and closed_at > now() - interval '15 seconds'
   order by closed_at desc limit 1;
  if v_id is not null then return v_id; end if;
  k := public._adbiz_kassa_calc(m.company_id, v_user);
  insert into adbiz_kassa_closes (company_id, user_id, from_date, through_date, cash, expenses, salary, amount, closed_by, v2)
  values (m.company_id, v_user, least((k ->> 'from')::date, v_today), v_today,
          (k ->> 'cash')::numeric, (k ->> 'expenses')::numeric, (k ->> 'salary')::numeric, (k ->> 'amount')::numeric,
          auth.uid(), true)
  returning id into v_id;
  perform public._adbiz_log(m.company_id, 'kassa.close', 'member', v_user::text, null, k || jsonb_build_object('through', v_today));
  return v_id;
end $$;

-- The worker's own screen: the open kassa amount + today's salary state.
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
    'salary_today', public._adbiz_salary_rate(auth.uid(), v_today),
    'salary_taken', exists (select 1 from adbiz_salary_payments where user_id = auth.uid() and work_date = v_today));
end $$;

-- The owner's / Baş admin's Kassa page of one worker (owner's picture).
create or replace function public.adbiz_kassa_detail(p_user uuid)
returns jsonb language plpgsql stable security definer set search_path = public, pg_temp as $$
declare m adbiz_members; v_today date := public._adbiz_today(); k jsonb;
        t_cash numeric; t_card numeric; t_exp numeric; t_sal numeric; t_closed numeric; v_hist jsonb; v_name text;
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
  select coalesce(sum(amount), 0) into t_closed from adbiz_kassa_closes
   where user_id = p_user and v2 and (closed_at at time zone 'Asia/Baku')::date = v_today;
  select coalesce(nullif(btrim(full_name), ''), '') into v_name from users where id = p_user;
  select coalesce(jsonb_agg(jsonb_build_object(
           'id', c.id, 'user_id', c.user_id, 'name', v_name,
           'from', c.from_date, 'through', c.through_date, 'amount', c.amount, 'closed_at', c.closed_at,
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
    'weekday', coalesce((select r.weekday_amount from adbiz_salary_rates r where r.user_id = p_user
                         and r.effective_from <= v_today order by r.effective_from desc limit 1), 20),
    'sunday', coalesce((select r.sunday_amount from adbiz_salary_rates r where r.user_id = p_user
                        and r.effective_from <= v_today order by r.effective_from desc limit 1), 10),
    'salary_taken', exists (select 1 from adbiz_salary_payments where user_id = p_user and work_date = v_today),
    'history', v_hist);
end $$;

revoke all on function public.adbiz_salary_take(uuid) from public, anon;
revoke all on function public.adbiz_kassa_close(uuid) from public, anon;
revoke all on function public.adbiz_my_kassa() from public, anon;
revoke all on function public.adbiz_kassa_detail(uuid) from public, anon;
grant execute on function public.adbiz_salary_take(uuid) to authenticated;
grant execute on function public.adbiz_kassa_close(uuid) to authenticated;
grant execute on function public.adbiz_my_kassa() to authenticated;
grant execute on function public.adbiz_kassa_detail(uuid) to authenticated;

commit;
notify pgrst, 'reload schema';
