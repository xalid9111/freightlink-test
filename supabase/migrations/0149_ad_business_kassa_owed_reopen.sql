-- 0149 — UTEP Reklam Kassa (owner, 05.12.2026):
--  1) "İşçi gündəliyini götürmədiyi günləri topla … admin görə bilsin …
--     kassadan çıxılsın": every closed work day (from 04.12.2026) whose salary
--     the worker did not take is owed to him ("Yığılmış maaş"); its salary
--     leaves the kassa all the same (the day's rate, once — a salary taken
--     later for that date replaces it, never twice). adbiz_my_kassa /
--     adbiz_kassa / adbiz_kassa_detail give 'owed' + 'owed_days'.
--  2) "Kassanı aça biləcəyim funksiya": adbiz_kassa_reopen — the Baş admin
--     opens the LAST close again (reopened_at / reopened_by; the row stays in
--     the history, audited 'kassa.reopen'); the kassa counts as before it.
-- Forward-only, re-runnable; no data deleted; two columns added.
begin;

alter table public.adbiz_kassa_closes add column if not exists reopened_at timestamptz;
alter table public.adbiz_kassa_closes add column if not exists reopened_by uuid references public.users(id) on delete set null;

-- A worker's closed days (from 04.12.2026) with no salary taken for that date.
create or replace function public._adbiz_unpaid_days(p_company uuid, p_user uuid)
returns table (work_date date, closed_at timestamptz, amount numeric)
language sql stable security definer set search_path = public, pg_temp as $$
  select d.work_date,
         coalesce(d.closed_at, ((d.work_date + 1)::timestamp at time zone 'Asia/Baku')),
         public._adbiz_salary_rate(p_user, d.work_date)
    from adbiz_days d
   where d.company_id = p_company and d.user_id = p_user
     and d.work_date >= date '2026-12-04'
     and (d.status = 'closed' or d.work_date < public._adbiz_today())
     and not exists (select 1 from adbiz_salary_payments p where p.user_id = p_user and p.work_date = d.work_date);
$$;
revoke all on function public._adbiz_unpaid_days(uuid, uuid) from public, anon, authenticated;

create or replace function public._adbiz_kassa_calc(p_company uuid, p_user uuid)
returns jsonb language plpgsql stable security definer set search_path = public, pg_temp as $$
declare v_last timestamptz; v_base date := date '2026-12-04'; v_cash numeric; v_card numeric; v_exp numeric; v_sal numeric;
        v_unpaid numeric; v_owed numeric; v_owed_days integer;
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
  -- Salary not taken leaves the kassa too (0149), counted when its day closed.
  select coalesce(sum(u.amount), 0) into v_unpaid
    from public._adbiz_unpaid_days(p_company, p_user) u
   where v_last is null or u.closed_at > v_last;
  select coalesce(sum(u.amount), 0), count(*) into v_owed, v_owed_days
    from public._adbiz_unpaid_days(p_company, p_user) u;
  return jsonb_build_object('from', coalesce((v_last at time zone 'Asia/Baku')::date, v_base),
                            'cash', v_cash, 'card', v_card, 'expenses', v_exp, 'salary', v_sal + v_unpaid,
                            'owed', v_owed, 'owed_days', v_owed_days,
                            'amount', v_cash - v_exp - v_sal - v_unpaid);
end $$;
revoke all on function public._adbiz_kassa_calc(uuid, uuid) from public, anon, authenticated;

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
    'salary_today', public._adbiz_salary_rate(auth.uid(), v_today),
    'salary_taken', exists (select 1 from adbiz_salary_payments where user_id = auth.uid() and work_date = v_today));
end $$;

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
    'history', v_hist);
end $$;

-- The panel: as 0144, the history also says which close was opened again.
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
           'closed_at', k.closed_at, 'reopened_at', k.reopened_at,
           'closed_by_name', coalesce(nullif(btrim(b.full_name), ''), ''))
           order by k.closed_at desc), '[]'::jsonb)
    into v_hist
    from (select * from adbiz_kassa_closes where company_id = p_company order by closed_at desc limit 60) k
    join users u on u.id = k.user_id
    left join users b on b.id = k.closed_by;
  return jsonb_build_object('rows', v_rows, 'history', v_hist);
end $$;

-- "Kassa bağlandı" (0146) — a reopened close no longer counts as the last one.
create or replace function public.adbiz_kassa_close(p_user uuid default null)
returns uuid language plpgsql security definer set search_path = public, pg_temp as $$
declare v_user uuid := coalesce(p_user, auth.uid()); m adbiz_members; v_today date := public._adbiz_today();
        v_id uuid; k jsonb;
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
  insert into adbiz_kassa_closes (company_id, user_id, from_date, through_date, cash, expenses, salary, amount, closed_by, v2)
  values (m.company_id, v_user, least((k ->> 'from')::date, v_today), v_today,
          (k ->> 'cash')::numeric, (k ->> 'expenses')::numeric, (k ->> 'salary')::numeric, (k ->> 'amount')::numeric,
          auth.uid(), true)
  returning id into v_id;
  perform public._adbiz_log(m.company_id, 'kassa.close', 'member', v_user::text, null, k || jsonb_build_object('through', v_today));
  return v_id;
end $$;

-- "Kassanı aç": the Baş admin opens the worker's LAST close again.
create or replace function public.adbiz_kassa_reopen(p_close uuid)
returns void language plpgsql security definer set search_path = public, pg_temp as $$
declare c adbiz_kassa_closes;
begin
  if auth.uid() is null then raise exception 'not_authenticated' using errcode = '28000'; end if;
  if not coalesce(public.is_chief_admin(), false) then raise exception 'not_allowed' using errcode = '42501'; end if;
  select * into c from adbiz_kassa_closes where id = p_close for update;
  if not found or not c.v2 then raise exception 'not_found' using errcode = 'P0002'; end if;
  if c.reopened_at is not null then return; end if;  -- a second tap changes nothing
  if exists (select 1 from adbiz_kassa_closes k where k.user_id = c.user_id and k.v2 and k.reopened_at is null
              and k.closed_at > c.closed_at) then
    raise exception 'invalid_argument' using errcode = '22023';  -- only the last close
  end if;
  update adbiz_kassa_closes set reopened_at = now(), reopened_by = auth.uid() where id = c.id;
  perform public._adbiz_log(c.company_id, 'kassa.reopen', 'member', c.user_id::text, to_jsonb(c), null);
end $$;

revoke all on function public.adbiz_my_kassa() from public, anon;
revoke all on function public.adbiz_kassa_detail(uuid) from public, anon;
revoke all on function public.adbiz_kassa(uuid) from public, anon;
revoke all on function public.adbiz_kassa_close(uuid) from public, anon;
revoke all on function public.adbiz_kassa_reopen(uuid) from public, anon;
grant execute on function public.adbiz_my_kassa() to authenticated;
grant execute on function public.adbiz_kassa_detail(uuid) to authenticated;
grant execute on function public.adbiz_kassa(uuid) to authenticated;
grant execute on function public.adbiz_kassa_close(uuid) to authenticated;
grant execute on function public.adbiz_kassa_reopen(uuid) to authenticated;

commit;
notify pgrst, 'reload schema';
