-- =====================================================================
-- 0159 — a start-up logo for day mode (owner, 21.12.2026, choice B:
-- "Admin → Loqolar bölməsinə ayrıca gündüz yükləmə loqosu əlavə olunsun").
--
-- site_logos gets a fourth place:
--   * splash_day — the logo on the white (day mode) start-up screen.
-- null / no row = the app's own built-in day logo. Everything else as 0124:
-- everybody reads, only the Baş admin changes it through
-- admin_site_logo_set, every change in the Audit Log, no direct writes.
--
-- Safe: forward-only, re-runnable; only the allowed place names widen. No
-- row is changed or deleted.
-- =====================================================================

begin;

alter table public.site_logos drop constraint if exists site_logos_slot_check;
alter table public.site_logos add constraint site_logos_slot_check
  check (slot in ('app_icon', 'home_logo', 'splash', 'splash_day'));

create or replace function public.admin_site_logo_set(p_slot text, p_url text)
returns void language plpgsql security definer set search_path = public, pg_temp as $$
declare
  v_old text;
  v_url text := nullif(btrim(coalesce(p_url, '')), '');
begin
  if not public.is_chief_admin() then raise exception 'chief_admin_only' using errcode = '42501'; end if;
  if p_slot is null or p_slot not in ('app_icon', 'home_logo', 'splash', 'splash_day') then
    raise exception 'invalid_slot' using errcode = '22023';
  end if;
  if v_url is not null and (v_url !~ '^https://' or char_length(v_url) > 600) then
    raise exception 'invalid_url' using errcode = '22023';
  end if;
  select url into v_old from site_logos where slot = p_slot;
  insert into site_logos (slot, url, updated_by, updated_at)
  values (p_slot, v_url, auth.uid(), now())
  on conflict (slot) do update set url = excluded.url, updated_by = excluded.updated_by, updated_at = now();
  perform public._admin_log('site_logo.set', 'site_logo', p_slot,
    jsonb_build_object('url', v_old), jsonb_build_object('url', v_url), null);
end;
$$;
revoke all on function public.admin_site_logo_set(text, text) from public, anon;
grant execute on function public.admin_site_logo_set(text, text) to authenticated;

commit;

notify pgrst, 'reload schema';
