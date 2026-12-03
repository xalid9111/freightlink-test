-- 0142 — UTEP Reklam: Borclar + telefon nömrəsi (owner, 03.12.2026: "borc
-- əlavə edildikdə telefon nömrəsi qeydi olsun … nömrə məcburi olsun …
-- +994 avtomatik yazılsın"). Forward-only, re-runnable; existing debts stay
-- as they are (phone empty). A NEW debt needs an international number
-- (+ and 7–15 digits, e.g. +994501234567); the app opens WhatsApp with it.
begin;

alter table public.adbiz_debts add column if not exists phone text;
do $$ begin
  if not exists (select 1 from pg_constraint where conname = 'adbiz_debts_phone_chk') then
    alter table public.adbiz_debts add constraint adbiz_debts_phone_chk
      check (phone is null or phone ~ '^[+]?[0-9]{5,20}$');
  end if;
end $$;

-- One function with the phone (a 4-argument twin would make a call without
-- p_phone ambiguous); p_phone keeps a default only so an old call gets a
-- clear 'phone_required' instead of "function not found".
drop function if exists public.adbiz_debt_add(uuid, text, numeric, uuid);
create or replace function public.adbiz_debt_add(p_user uuid, p_title text, p_amount numeric, p_client_key uuid default null,
                                                 p_phone text default null)
returns uuid language plpgsql security definer set search_path = public, pg_temp as $$
declare m adbiz_members; v_id uuid; v_phone text := nullif(regexp_replace(coalesce(p_phone, ''), '[^0-9+]', '', 'g'), '');
begin
  if auth.uid() is null then raise exception 'not_authenticated' using errcode = '28000'; end if;
  if p_title is null or char_length(btrim(p_title)) = 0 or char_length(btrim(p_title)) > 120
     or p_amount is null or p_amount <= 0 or p_amount > 1000000 then
    raise exception 'invalid_argument' using errcode = '22023';
  end if;
  if v_phone is null or v_phone !~ '^[+][1-9][0-9]{6,14}$' then
    raise exception 'phone_required' using errcode = '22023';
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
  insert into adbiz_debts (company_id, user_id, title, amount, client_key, created_by, phone)
  values (m.company_id, p_user, btrim(p_title), round(p_amount, 2), p_client_key, auth.uid(), v_phone)
  returning id into v_id;
  perform public._adbiz_log(m.company_id, 'debt.add', 'debt', v_id::text, null,
    jsonb_build_object('user_id', p_user, 'title', btrim(p_title), 'amount', round(p_amount, 2), 'phone', v_phone));
  return v_id;
end $$;


revoke all on function public.adbiz_debt_add(uuid, text, numeric, uuid, text) from public, anon;
grant execute on function public.adbiz_debt_add(uuid, text, numeric, uuid, text) to authenticated;

commit;
notify pgrst, 'reload schema';
