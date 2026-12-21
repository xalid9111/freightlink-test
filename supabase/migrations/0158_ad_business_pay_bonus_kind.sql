-- 0158 — UTEP Reklam: "Bonus" and "Əlavə" on a correction (owner, 21.12.2026:
-- "düzəliş et pəncərəsinə 2 buton əlavə et (bonus) - (Əlavə) sistem bunları
-- işçi pəncərəsində görsün"; answers "a) bəli, b) bəli görsün, c) işçi
-- yuxarıda sadəcə toplam verilən pulu görsün").
--
--  * adbiz_pay_adjustments.kind: 'bonus' | 'extra' | empty — only on a +
--    correction; empty = a plain correction (as before, hidden from the worker).
--  * adbiz_pay_adjust_add(…, p_kind default null): the same checks as 0157
--    + the kind; an old call without p_kind works as before.
--  * adbiz_month_taken: a bonus / extra row is shown to the worker too (date,
--    amount, kassadan / kartla, the note — "Bonus" / "Əlavə ödəniş" in the
--    app); plain corrections stay the owner's / Baş admin's. The totals and
--    the kassa are unchanged.
-- Needs 0157. Forward-only, re-runnable; no data changed or deleted.
begin;

alter table public.adbiz_pay_adjustments add column if not exists kind text;
do $$ begin
  if not exists (select 1 from pg_constraint where conname = 'adbiz_pay_adjustments_kind_chk') then
    alter table public.adbiz_pay_adjustments add constraint adbiz_pay_adjustments_kind_chk
      check (kind is null or (kind in ('bonus', 'extra') and amount > 0));
  end if;
end $$;

-- The 0157 call (5 arguments) is replaced by one with p_kind (default null),
-- so the app's old call still lands here.
drop function if exists public.adbiz_pay_adjust_add(uuid, date, numeric, text, text);
create or replace function public.adbiz_pay_adjust_add(p_user uuid, p_date date, p_amount numeric, p_method text, p_note text,
                                                       p_kind text default null)
returns uuid language plpgsql security definer set search_path = public, pg_temp as $$
declare m adbiz_members; v_id uuid; v_kind text := nullif(btrim(coalesce(p_kind, '')), '');
begin
  if auth.uid() is null then raise exception 'not_authenticated' using errcode = '28000'; end if;
  if not coalesce(public.is_chief_admin(), false) then raise exception 'not_allowed' using errcode = '42501'; end if;
  if p_date is null or p_date > public._adbiz_today() or p_amount is null or round(p_amount, 2) = 0
     or abs(p_amount) > 100000 or coalesce(p_method, '') not in ('cash', 'card')
     or char_length(btrim(coalesce(p_note, ''))) not between 1 and 200
     or (v_kind is not null and (v_kind not in ('bonus', 'extra') or round(p_amount, 2) <= 0)) then
    raise exception 'invalid_argument' using errcode = '22023';
  end if;
  select * into m from adbiz_members where user_id = p_user;
  if not found then raise exception 'not_found' using errcode = 'P0002'; end if;
  insert into adbiz_pay_adjustments (company_id, user_id, work_date, amount, method, note, kind, created_by)
  values (m.company_id, p_user, p_date, round(p_amount, 2), p_method, btrim(p_note), v_kind, auth.uid())
  returning id into v_id;
  perform public._adbiz_log(m.company_id, 'pay.adjust', 'member', p_user::text, null,
    jsonb_build_object('id', v_id, 'date', p_date, 'amount', round(p_amount, 2), 'method', p_method,
                       'note', btrim(p_note), 'kind', v_kind));
  return v_id;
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

revoke all on function public.adbiz_pay_adjust_add(uuid, date, numeric, text, text, text) from public, anon;
revoke all on function public.adbiz_month_taken(uuid, integer, integer) from public, anon;
grant execute on function public.adbiz_pay_adjust_add(uuid, date, numeric, text, text, text) to authenticated;
grant execute on function public.adbiz_month_taken(uuid, integer, integer) to authenticated;

commit;
notify pgrst, 'reload schema';
