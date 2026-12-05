-- 0151 — UTEP Reklam: the Baş admin's bonus (owner, 05.12.2026, approved
-- picture): "Baş admin işçi maaşları kartında işçiyə bonus təyin edir. Və
-- bonus təyin olunubsa bonus butonundan silinir və işçi hesabına avtomatik
-- birləşir"; "işçi bonusu bonus kutucuğunun altından 'bonusu götür' yazısı
-- çıxır. Və işçi basdığında bonus götürülür".
--
--  * adbiz_admin_bonuses: one OPEN bonus per worker (not taken, not removed).
--    adbiz_admin_bonus_set (Baş admin) writes / changes it, adbiz_admin_bonus_
--    remove (Baş admin) takes an open one back (removed_at, kept).
--  * The worker presses "Bonusu götür" (adbiz_admin_bonus_take): the bonus is
--    taken (taken_at) and joins his account ("Hesabda yığılıb") next to the
--    0150 "Hər gün əlavə" + "Bazar bonusu"; it stays in the kassa until the
--    Baş admin presses "Ödənildi" (adbiz_bonus_pay): then it is part of the
--    payout (payout_id) and leaves the kassa with it, never twice.
--  * The worker's daily pay (owed / taken) is unchanged.
-- Forward-only, re-runnable; no data deleted; one table added.
begin;

create table if not exists public.adbiz_admin_bonuses (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.adbiz_companies(id) on delete cascade,
  user_id uuid not null references public.users(id) on delete cascade,
  amount numeric(12,2) not null check (amount > 0 and amount <= 100000),
  set_by uuid references public.users(id) on delete set null,
  set_at timestamptz not null default now(),
  taken_at timestamptz,
  removed_at timestamptz,
  removed_by uuid references public.users(id) on delete set null,
  payout_id uuid references public.adbiz_bonus_payouts(id) on delete set null
);
create unique index if not exists uq_adbiz_admin_bonuses_open
  on public.adbiz_admin_bonuses(user_id) where taken_at is null and removed_at is null;
create index if not exists idx_adbiz_admin_bonuses_user on public.adbiz_admin_bonuses(user_id, set_at desc);
alter table public.adbiz_admin_bonuses enable row level security;
revoke all on public.adbiz_admin_bonuses from public, anon, authenticated;

-- The account (0150) + the admin bonuses taken and not paid yet.
create or replace function public._adbiz_bonus_balance(p_company uuid, p_user uuid)
returns numeric language sql stable security definer set search_path = public, pg_temp as $$
  select coalesce((select sum(extra + sunday) from public._adbiz_bonus_days(p_company, p_user)), 0)
       + coalesce((select sum(amount) from adbiz_admin_bonuses
                    where company_id = p_company and user_id = p_user
                      and taken_at is not null and removed_at is null and payout_id is null), 0);
$$;
revoke all on function public._adbiz_bonus_balance(uuid, uuid) from public, anon, authenticated;

-- The open (not taken) bonus of a worker, null when none.
create or replace function public._adbiz_admin_bonus_open(p_user uuid)
returns numeric language sql stable security definer set search_path = public, pg_temp as $$
  select amount from adbiz_admin_bonuses where user_id = p_user and taken_at is null and removed_at is null limit 1;
$$;
revoke all on function public._adbiz_admin_bonus_open(uuid) from public, anon, authenticated;

-- The Baş admin sets (or changes) a worker's bonus.
create or replace function public.adbiz_admin_bonus_set(p_user uuid, p_amount numeric)
returns void language plpgsql security definer set search_path = public, pg_temp as $$
declare m adbiz_members; v_old numeric;
begin
  if auth.uid() is null then raise exception 'not_authenticated' using errcode = '28000'; end if;
  if not coalesce(public.is_chief_admin(), false) then raise exception 'not_allowed' using errcode = '42501'; end if;
  if p_amount is null or p_amount <= 0 or p_amount > 100000 then raise exception 'invalid_argument' using errcode = '22023'; end if;
  select * into m from adbiz_members where user_id = p_user for update;
  if not found then raise exception 'not_found' using errcode = 'P0002'; end if;
  v_old := public._adbiz_admin_bonus_open(p_user);
  if v_old is null then
    insert into adbiz_admin_bonuses (company_id, user_id, amount, set_by)
    values (m.company_id, p_user, round(p_amount, 2), auth.uid());
  else
    update adbiz_admin_bonuses set amount = round(p_amount, 2), set_by = auth.uid(), set_at = now()
     where user_id = p_user and taken_at is null and removed_at is null;
  end if;
  perform public._adbiz_log(m.company_id, 'admin_bonus.set', 'member', p_user::text,
    case when v_old is null then null else jsonb_build_object('amount', v_old) end,
    jsonb_build_object('amount', round(p_amount, 2)));
end $$;

-- The Baş admin takes an open (not taken) bonus back.
create or replace function public.adbiz_admin_bonus_remove(p_user uuid)
returns void language plpgsql security definer set search_path = public, pg_temp as $$
declare m adbiz_members; v_old numeric;
begin
  if auth.uid() is null then raise exception 'not_authenticated' using errcode = '28000'; end if;
  if not coalesce(public.is_chief_admin(), false) then raise exception 'not_allowed' using errcode = '42501'; end if;
  select * into m from adbiz_members where user_id = p_user for update;
  if not found then raise exception 'not_found' using errcode = 'P0002'; end if;
  v_old := public._adbiz_admin_bonus_open(p_user);
  if v_old is null then return; end if;  -- nothing open (taken already / removed): no change
  update adbiz_admin_bonuses set removed_at = now(), removed_by = auth.uid()
   where user_id = p_user and taken_at is null and removed_at is null;
  perform public._adbiz_log(m.company_id, 'admin_bonus.remove', 'member', p_user::text,
    jsonb_build_object('amount', v_old), null);
end $$;

-- The worker presses "Bonusu götür": it joins his account.
create or replace function public.adbiz_admin_bonus_take()
returns numeric language plpgsql security definer set search_path = public, pg_temp as $$
declare m adbiz_members; v_amount numeric;
begin
  if auth.uid() is null then raise exception 'not_authenticated' using errcode = '28000'; end if;
  select * into m from adbiz_members where user_id = auth.uid() and is_active for update;
  if not found then raise exception 'not_found' using errcode = 'P0002'; end if;
  v_amount := public._adbiz_admin_bonus_open(auth.uid());
  if v_amount is null then return 0; end if;  -- a second tap changes nothing
  update adbiz_admin_bonuses set taken_at = now()
   where user_id = auth.uid() and taken_at is null and removed_at is null;
  perform public._adbiz_log(m.company_id, 'admin_bonus.take', 'member', auth.uid()::text, null,
    jsonb_build_object('amount', v_amount));
  return v_amount;
end $$;

-- "Ödənildi" (0150) + the taken admin bonuses in the same payout.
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
  -- No counted day: the days already paid stay where they were.
  v_through := coalesce(v_through,
                        (select max(p.through_date) from adbiz_bonus_payouts p where p.company_id = m.company_id and p.user_id = p_user),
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

-- "Hesabda yığılıb" (0150) + the open bonus and the taken one.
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
    'last_payout', v_last,
    'admin_open', public._adbiz_admin_bonus_open(v_user),
    'admin_taken', coalesce((select sum(amount) from adbiz_admin_bonuses
                              where company_id = m.company_id and user_id = v_user
                                and taken_at is not null and removed_at is null and payout_id is null), 0));
end $$;

-- The panel's rows (0150) + the open admin bonus.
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
           'admin_open', public._adbiz_admin_bonus_open(m.user_id))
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

revoke all on function public.adbiz_admin_bonus_set(uuid, numeric) from public, anon;
revoke all on function public.adbiz_admin_bonus_remove(uuid) from public, anon;
revoke all on function public.adbiz_admin_bonus_take() from public, anon;
revoke all on function public.adbiz_bonus_pay(uuid) from public, anon;
revoke all on function public.adbiz_bonus(uuid) from public, anon;
revoke all on function public.adbiz_kassa(uuid) from public, anon;
grant execute on function public.adbiz_admin_bonus_set(uuid, numeric) to authenticated;
grant execute on function public.adbiz_admin_bonus_remove(uuid) to authenticated;
grant execute on function public.adbiz_admin_bonus_take() to authenticated;
grant execute on function public.adbiz_bonus_pay(uuid) to authenticated;
grant execute on function public.adbiz_bonus(uuid) to authenticated;
grant execute on function public.adbiz_kassa(uuid) to authenticated;

commit;
notify pgrst, 'reload schema';
