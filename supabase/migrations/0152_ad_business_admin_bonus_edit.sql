-- 0152 — UTEP Reklam: the Baş admin edits / deletes a bonus (owner,
-- 05.12.2026, approved mockup): "yüklənmiş olan bonusu silə bilmirəm … Fəxri
-- Abıyev adına basaraq mövcud duruma düzəliş edə, silə bilim".
--
--  * adbiz_admin_bonus_list: a worker's bonuses not paid yet (open = not
--    taken, or taken = in his account), newest first.
--  * adbiz_admin_bonus_edit: a new amount for one of them.
--  * adbiz_admin_bonus_delete: takes one away (removed_at; the row stays in
--    the history) — a taken one leaves his account ("Hesabda yığılıb").
--  * A bonus paid with "Ödənildi" (payout_id) has left the kassa and is never
--    changed here. Baş admin only; every change audited.
-- Forward-only, re-runnable; no data deleted; no table change.
begin;

create or replace function public.adbiz_admin_bonus_list(p_user uuid)
returns jsonb language plpgsql stable security definer set search_path = public, pg_temp as $$
begin
  if auth.uid() is null then raise exception 'not_authenticated' using errcode = '28000'; end if;
  if not coalesce(public.is_chief_admin(), false) then raise exception 'not_allowed' using errcode = '42501'; end if;
  return coalesce((select jsonb_agg(jsonb_build_object(
                     'id', b.id, 'amount', b.amount, 'set_at', b.set_at, 'taken_at', b.taken_at)
                     order by b.set_at desc)
                     from adbiz_admin_bonuses b
                    where b.user_id = p_user and b.removed_at is null and b.payout_id is null), '[]'::jsonb);
end $$;

create or replace function public.adbiz_admin_bonus_edit(p_id uuid, p_amount numeric)
returns void language plpgsql security definer set search_path = public, pg_temp as $$
declare b adbiz_admin_bonuses;
begin
  if auth.uid() is null then raise exception 'not_authenticated' using errcode = '28000'; end if;
  if not coalesce(public.is_chief_admin(), false) then raise exception 'not_allowed' using errcode = '42501'; end if;
  if p_amount is null or p_amount <= 0 or p_amount > 100000 then raise exception 'invalid_argument' using errcode = '22023'; end if;
  select * into b from adbiz_admin_bonuses where id = p_id and removed_at is null and payout_id is null for update;
  if not found then raise exception 'not_found' using errcode = 'P0002'; end if;
  update adbiz_admin_bonuses set amount = round(p_amount, 2) where id = p_id;
  perform public._adbiz_log(b.company_id, 'admin_bonus.edit', 'member', b.user_id::text,
    jsonb_build_object('id', b.id, 'amount', b.amount, 'taken', b.taken_at is not null),
    jsonb_build_object('id', b.id, 'amount', round(p_amount, 2)));
end $$;

create or replace function public.adbiz_admin_bonus_delete(p_id uuid)
returns void language plpgsql security definer set search_path = public, pg_temp as $$
declare b adbiz_admin_bonuses;
begin
  if auth.uid() is null then raise exception 'not_authenticated' using errcode = '28000'; end if;
  if not coalesce(public.is_chief_admin(), false) then raise exception 'not_allowed' using errcode = '42501'; end if;
  select * into b from adbiz_admin_bonuses where id = p_id and removed_at is null and payout_id is null for update;
  if not found then raise exception 'not_found' using errcode = 'P0002'; end if;
  update adbiz_admin_bonuses set removed_at = now(), removed_by = auth.uid() where id = p_id;
  perform public._adbiz_log(b.company_id, 'admin_bonus.delete', 'member', b.user_id::text,
    jsonb_build_object('id', b.id, 'amount', b.amount, 'taken', b.taken_at is not null), null);
end $$;

revoke all on function public.adbiz_admin_bonus_list(uuid) from public, anon;
revoke all on function public.adbiz_admin_bonus_edit(uuid, numeric) from public, anon;
revoke all on function public.adbiz_admin_bonus_delete(uuid) from public, anon;
grant execute on function public.adbiz_admin_bonus_list(uuid) to authenticated;
grant execute on function public.adbiz_admin_bonus_edit(uuid, numeric) to authenticated;
grant execute on function public.adbiz_admin_bonus_delete(uuid) to authenticated;

commit;
notify pgrst, 'reload schema';
