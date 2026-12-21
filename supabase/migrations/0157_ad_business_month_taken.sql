-- 0157 — UTEP Reklam: "Bu ay götürdüyü" (owner, 21.12.2026: "işçi ay ərzində
-- nə qədər götürdüyünü görsün, eləcə də Baş admin; admin götürülən pulu
-- düzənləyə bilsin"; answers "1 bəli, 2 B, 3 B, 4 bəli").
--
--  * adbiz_month_taken(p_user, p_year, p_month): the money a worker took in a
--    calendar month (Baku): the daily pay he took ("Maaşı götür", by its day),
--    every "Ödənildi" not taken back (kassadan and kartla, by its date) and
--    the Baş admin's corrections (by their date); plus the closed days whose
--    pay is not taken yet ("Hələ verilməyib", apart, not in the total). The
--    worker sees the total and his own rows, never the corrections (3 B);
--    the owner / Baş admin see everything.
--  * adbiz_pay_adjustments: the Baş admin's correction — + (given more) or −
--    (written too much), a date, kassadan / kartla (2 B: a cash one also
--    leaves / returns to the kassa, like "Ödənildi"), a note (required);
--    added with adbiz_pay_adjust_add, taken back with adbiz_pay_adjust_delete
--    (deleted_at — the row stays); Baş admin only, every change audited.
-- Needs 0156 (payout method). Forward-only, re-runnable; no data deleted;
-- one table added.
begin;

create table if not exists public.adbiz_pay_adjustments (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.adbiz_companies(id) on delete cascade,
  user_id uuid not null references public.users(id) on delete cascade,
  work_date date not null,
  amount numeric(14,2) not null check (amount <> 0 and abs(amount) <= 100000),
  method text not null default 'cash' check (method in ('cash', 'card')),
  note text not null check (char_length(btrim(note)) between 1 and 200),
  created_by uuid references public.users(id) on delete set null,
  created_at timestamptz not null default now(),
  deleted_at timestamptz,
  deleted_by uuid references public.users(id) on delete set null
);
create index if not exists idx_adbiz_pay_adjustments_user on public.adbiz_pay_adjustments(user_id, work_date desc);
alter table public.adbiz_pay_adjustments enable row level security;
revoke all on public.adbiz_pay_adjustments from public, anon, authenticated;

-- A correction (Baş admin only).
create or replace function public.adbiz_pay_adjust_add(p_user uuid, p_date date, p_amount numeric, p_method text, p_note text)
returns uuid language plpgsql security definer set search_path = public, pg_temp as $$
declare m adbiz_members; v_id uuid;
begin
  if auth.uid() is null then raise exception 'not_authenticated' using errcode = '28000'; end if;
  if not coalesce(public.is_chief_admin(), false) then raise exception 'not_allowed' using errcode = '42501'; end if;
  if p_date is null or p_date > public._adbiz_today() or p_amount is null or round(p_amount, 2) = 0
     or abs(p_amount) > 100000 or coalesce(p_method, '') not in ('cash', 'card')
     or char_length(btrim(coalesce(p_note, ''))) not between 1 and 200 then
    raise exception 'invalid_argument' using errcode = '22023';
  end if;
  select * into m from adbiz_members where user_id = p_user;
  if not found then raise exception 'not_found' using errcode = 'P0002'; end if;
  insert into adbiz_pay_adjustments (company_id, user_id, work_date, amount, method, note, created_by)
  values (m.company_id, p_user, p_date, round(p_amount, 2), p_method, btrim(p_note), auth.uid())
  returning id into v_id;
  perform public._adbiz_log(m.company_id, 'pay.adjust', 'member', p_user::text, null,
    jsonb_build_object('id', v_id, 'date', p_date, 'amount', round(p_amount, 2), 'method', p_method, 'note', btrim(p_note)));
  return v_id;
end $$;

-- Take a correction back (Baş admin only); the row stays (deleted_at).
create or replace function public.adbiz_pay_adjust_delete(p_id uuid)
returns void language plpgsql security definer set search_path = public, pg_temp as $$
declare a adbiz_pay_adjustments;
begin
  if auth.uid() is null then raise exception 'not_authenticated' using errcode = '28000'; end if;
  if not coalesce(public.is_chief_admin(), false) then raise exception 'not_allowed' using errcode = '42501'; end if;
  select * into a from adbiz_pay_adjustments where id = p_id for update;
  if not found then raise exception 'not_found' using errcode = 'P0002'; end if;
  if a.deleted_at is not null then return; end if;  -- a second tap changes nothing
  update adbiz_pay_adjustments set deleted_at = now(), deleted_by = auth.uid() where id = p_id;
  perform public._adbiz_log(a.company_id, 'pay.adjust_delete', 'member', a.user_id::text,
    jsonb_build_object('id', a.id, 'date', a.work_date, 'amount', a.amount, 'method', a.method, 'note', a.note), null);
end $$;

-- "Bu ay götürdüyü".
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
   where company_id = m.company_id and user_id = v_user and work_date >= v_from and work_date < v_to and amount > 0;
  select coalesce(sum(amount) filter (where method = 'cash'), 0), coalesce(sum(amount) filter (where method = 'card'), 0)
    into v_cash, v_card from adbiz_bonus_payouts
   where company_id = m.company_id and user_id = v_user and undone_at is null
     and (paid_at at time zone 'Asia/Baku')::date >= v_from and (paid_at at time zone 'Asia/Baku')::date < v_to;
  select coalesce(sum(amount), 0) into v_adj from adbiz_pay_adjustments
   where company_id = m.company_id and user_id = v_user and deleted_at is null and work_date >= v_from and work_date < v_to;
  select coalesce(sum(u.amount), 0) into v_owed from public._adbiz_unpaid_days(m.company_id, v_user) u
   where u.work_date >= v_from and u.work_date < v_to;
  select coalesce(jsonb_agg(x.j order by x.d desc, x.t desc), '[]'::jsonb) into v_items from (
    select p.work_date as d, p.paid_at as t,
           jsonb_build_object('kind', 'salary', 'date', p.work_date, 'amount', p.amount) as j
      from adbiz_salary_payments p
     where p.company_id = m.company_id and p.user_id = v_user and p.work_date >= v_from and p.work_date < v_to and p.amount > 0
    union all
    select (b.paid_at at time zone 'Asia/Baku')::date, b.paid_at,
           jsonb_build_object('kind', 'payout', 'date', (b.paid_at at time zone 'Asia/Baku')::date, 'amount', b.amount, 'method', b.method)
      from adbiz_bonus_payouts b
     where b.company_id = m.company_id and b.user_id = v_user and b.undone_at is null
       and (b.paid_at at time zone 'Asia/Baku')::date >= v_from and (b.paid_at at time zone 'Asia/Baku')::date < v_to
    union all
    select a.work_date, a.created_at,
           jsonb_build_object('kind', 'adjust', 'id', a.id, 'date', a.work_date, 'amount', a.amount, 'method', a.method,
                              'note', a.note,
                              'by', coalesce((select nullif(btrim(u.full_name), '') from users u where u.id = a.created_by), ''))
      from adbiz_pay_adjustments a
     where v_manager and a.company_id = m.company_id and a.user_id = v_user and a.deleted_at is null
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

-- Kassa (0156 + 0157): a cash correction leaves (or, negative, returns to) the kassa.
create or replace function public._adbiz_kassa_calc(p_company uuid, p_user uuid)
returns jsonb language plpgsql stable security definer set search_path = public, pg_temp as $$
declare v_last timestamptz; v_base date := date '2026-12-04'; v_cash numeric; v_card numeric; v_exp numeric; v_sal numeric;
        v_unpaid numeric; v_owed numeric; v_owed_days integer; v_bonus numeric; v_adj numeric;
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
  -- The Baş admin's cash corrections (0157) of this period; one deleted since
  -- the last close that belonged to an earlier period comes back.
  select coalesce(sum(amount) filter (where deleted_at is null and (v_last is null or created_at > v_last)), 0)
       - coalesce(sum(amount) filter (where deleted_at is not null and v_last is not null
                                        and created_at <= v_last and deleted_at > v_last), 0)
    into v_adj
    from adbiz_pay_adjustments
   where company_id = p_company and user_id = p_user and method = 'cash';
  return jsonb_build_object('from', coalesce((v_last at time zone 'Asia/Baku')::date, v_base),
                            'cash', v_cash, 'card', v_card, 'expenses', v_exp, 'salary', v_sal + v_unpaid + v_bonus + v_adj,
                            'bonus_paid', v_bonus,
                            'owed', v_owed, 'owed_days', v_owed_days,
                            'amount', v_cash - v_exp - v_sal - v_unpaid - v_bonus - v_adj);
end $$;
revoke all on function public._adbiz_kassa_calc(uuid, uuid) from public, anon, authenticated;

-- The Kassa page: today's cash corrections count as paid today.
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

revoke all on function public.adbiz_pay_adjust_add(uuid, date, numeric, text, text) from public, anon;
revoke all on function public.adbiz_pay_adjust_delete(uuid) from public, anon;
revoke all on function public.adbiz_month_taken(uuid, integer, integer) from public, anon;
revoke all on function public.adbiz_kassa_detail(uuid) from public, anon;
grant execute on function public.adbiz_pay_adjust_add(uuid, date, numeric, text, text) to authenticated;
grant execute on function public.adbiz_pay_adjust_delete(uuid) to authenticated;
grant execute on function public.adbiz_month_taken(uuid, integer, integer) to authenticated;
grant execute on function public.adbiz_kassa_detail(uuid) to authenticated;

commit;
notify pgrst, 'reload schema';
