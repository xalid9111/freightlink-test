-- 0141 — UTEP Reklam: Borclar (owner, 03.12.2026: "Borc paneli … ödənişi
-- olunana qədər göstərilsin … işçi və sahibkar borcu əlavə edə və silə
-- bilsin … borc silinərsə sahibkar məlumat alsın … işçi silərkən qeyd yazsın").
-- Forward-only, re-runnable; nothing existing is changed or deleted.
-- A debt belongs to one worker's notebook (user_id) in one company; "Sil" =
-- deleted_at (kept for history, never removed); the open debts are shown
-- until deleted. Written only through the functions below.
begin;

create table if not exists public.adbiz_debts (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.adbiz_companies(id) on delete cascade,
  user_id uuid not null references public.users(id) on delete cascade,
  title text not null check (char_length(btrim(title)) between 1 and 120),
  amount numeric(12,2) not null check (amount > 0 and amount <= 1000000),
  client_key uuid unique,
  created_by uuid references public.users(id) on delete set null,
  created_at timestamptz not null default now(),
  deleted_at timestamptz,
  deleted_by uuid references public.users(id) on delete set null,
  delete_note text check (delete_note is null or char_length(delete_note) <= 200)
);
create index if not exists idx_adbiz_debts_open on public.adbiz_debts(company_id, user_id) where deleted_at is null;

alter table public.adbiz_debts enable row level security;
revoke all on public.adbiz_debts from public, anon, authenticated;
grant select on public.adbiz_debts to authenticated;
drop policy if exists adbiz_debts_read on public.adbiz_debts;
create policy adbiz_debts_read on public.adbiz_debts for select to authenticated
  using (public.is_chief_admin()
         or (user_id = auth.uid() and company_id = public.adbiz_my_company())
         or (public.adbiz_my_role() = 'owner' and company_id = public.adbiz_my_company()));

-- Add: the worker into his own notebook, the company's owner / the Baş admin
-- into any worker's notebook of that company. A double tap = one debt.
create or replace function public.adbiz_debt_add(p_user uuid, p_title text, p_amount numeric, p_client_key uuid default null)
returns uuid language plpgsql security definer set search_path = public, pg_temp as $$
declare m adbiz_members; v_id uuid;
begin
  if auth.uid() is null then raise exception 'not_authenticated' using errcode = '28000'; end if;
  if p_title is null or char_length(btrim(p_title)) = 0 or char_length(btrim(p_title)) > 120
     or p_amount is null or p_amount <= 0 or p_amount > 1000000 then
    raise exception 'invalid_argument' using errcode = '22023';
  end if;
  if p_client_key is not null then
    select id into v_id from adbiz_debts where client_key = p_client_key;
    if v_id is not null then return v_id; end if;
  end if;
  select * into m from adbiz_members where user_id = p_user and is_active;
  if not found then raise exception 'not_found' using errcode = 'P0002'; end if;
  if not (p_user = auth.uid() or public.adbiz_can_manage(m.company_id)) then
    raise exception 'not_allowed' using errcode = '42501';
  end if;
  insert into adbiz_debts (company_id, user_id, title, amount, client_key, created_by)
  values (m.company_id, p_user, btrim(p_title), round(p_amount, 2), p_client_key, auth.uid())
  returning id into v_id;
  perform public._adbiz_log(m.company_id, 'debt.add', 'debt', v_id::text, null,
    jsonb_build_object('user_id', p_user, 'title', btrim(p_title), 'amount', round(p_amount, 2)));
  return v_id;
end $$;

-- Delete (= paid): the worker his own debt WITH a note; the owner / Baş admin
-- any debt of the company (note optional). The company's owner(s) get a
-- notice when somebody else deletes it. Kept in the table (deleted_at).
create or replace function public.adbiz_debt_delete(p_debt uuid, p_note text default null)
returns void language plpgsql security definer set search_path = public, pg_temp as $$
declare d adbiz_debts; v_manager boolean; v_note text; v_name text; o record;
begin
  if auth.uid() is null then raise exception 'not_authenticated' using errcode = '28000'; end if;
  select * into d from adbiz_debts where id = p_debt for update;
  if not found or d.deleted_at is not null then raise exception 'not_found' using errcode = 'P0002'; end if;
  v_manager := public.adbiz_can_manage(d.company_id);
  if not (v_manager or d.user_id = auth.uid()) then raise exception 'not_allowed' using errcode = '42501'; end if;
  v_note := nullif(btrim(coalesce(p_note, '')), '');
  if v_note is not null and char_length(v_note) > 200 then raise exception 'invalid_argument' using errcode = '22023'; end if;
  if not v_manager and v_note is null then raise exception 'note_required' using errcode = '22023'; end if;
  update adbiz_debts set deleted_at = now(), deleted_by = auth.uid(), delete_note = v_note where id = d.id;
  perform public._adbiz_log(d.company_id, 'debt.delete', 'debt', d.id::text,
    jsonb_build_object('title', d.title, 'amount', d.amount), jsonb_build_object('note', v_note));
  select coalesce(nullif(btrim(full_name), ''), '') into v_name from users where id = auth.uid();
  for o in select user_id from adbiz_members
           where company_id = d.company_id and role = 'owner' and is_active and user_id <> auth.uid() loop
    insert into notifications (user_id, type, title, body, data)
    values (o.user_id, 'adbiz_debt_paid', 'Borc ödənildi', d.title,
            jsonb_build_object('company_id', d.company_id, 'worker_id', d.user_id, 'name', v_name,
                               'title', d.title, 'amount', d.amount, 'note', v_note));
  end loop;
end $$;

revoke all on function public.adbiz_debt_add(uuid, text, numeric, uuid) from public, anon;
revoke all on function public.adbiz_debt_delete(uuid, text) from public, anon;
grant execute on function public.adbiz_debt_add(uuid, text, numeric, uuid) to authenticated;
grant execute on function public.adbiz_debt_delete(uuid, text) to authenticated;

commit;
notify pgrst, 'reload schema';
