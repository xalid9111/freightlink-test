-- =====================================================================
-- 0161 — "Hesabı sil" also erases what the user put into the app (owner,
-- 26.12.2026, for the App Store / Google Play rules).
--
-- Until now (0119) the name, e-mail, phone, birth date and photo were
-- emptied and the ads only hidden. Now, when a user deletes HIS OWN
-- account:
-- * his loads and TIR Bazarı ads are deleted. One that somebody else's
--   chat, a shipment or a payment hangs on keeps its row (hidden) and only
--   loses its texts, addresses, phone and pictures — the other people's
--   chats are never lost;
-- * his services / shops stay hidden and lose everything personal;
-- * his job ads, job profile, empty truck ads, own trucks (Maşınlarım),
--   profile page, catalogue, favourites, notices, push devices and hidden
--   numbers are deleted;
-- * messages stay for the other side, under "Silinmiş istifadəçi";
-- * payment records and the history of UTEP companies stay.
-- The pictures' files are removed by the app right after this function
-- (Supabase does not let SQL delete files).
--
-- Running this file deletes NOTHING and changes no row: it only replaces
-- the function. An admin's "Sil" (admin_delete_user) works as before.
-- Safe: forward-only, re-runnable.
-- =====================================================================

begin;

create or replace function public._erase_user_content(p_user uuid)
returns void language plpgsql security definer set search_path = public, pg_temp as $$
begin
  if p_user is null then return; end if;
  perform set_config('app.market_trusted', '1', true);

  -- Loads.
  delete from cargo c where c.owner_id = p_user
    and not exists (select 1 from conversations x where x.cargo_id = c.id)
    and not exists (select 1 from shipments x where x.cargo_id = c.id)
    and not exists (select 1 from cargo_promo_orders x where x.cargo_id = c.id)
    and not exists (select 1 from cargo_vip_orders x where x.cargo_id = c.id);
  delete from cargo_contacts where cargo_id in (select id from cargo where owner_id = p_user);
  update cargo set description = null, pickup_address = null, destination_address = null,
    pickup_latitude = null, pickup_longitude = null, destination_latitude = null, destination_longitude = null,
    image_url = null, image_urls = '{}'
  where owner_id = p_user;

  -- TIR Bazarı ads.
  delete from market_listings m where m.owner_id = p_user
    and not exists (select 1 from market_promo_orders x where x.listing_id = m.id)
    and not exists (select 1 from market_vip_orders x where x.listing_id = m.id);
  update market_listings set description = null, phone = null, city = null, lat = null, lng = null, photos = '{}'
  where owner_id = p_user;

  -- Services / shops: the row stays (reviews, payments, the app's right to
  -- remove its pictures), nothing personal in it.
  update service_providers set name = 'Silinmiş istifadəçi', specialty = null, description = null, city = null,
    address = null, lat = 0, lng = 0, phone = null, whatsapp = null, working_hours = null, photos = '{}',
    cover_url = null, logo_url = null
  where owner_id = p_user;

  delete from job_applications where seeker_id = p_user or employer_id = p_user;
  delete from job_vacancies where owner_id = p_user;
  delete from job_seeker_profiles where user_id = p_user;
  delete from empty_truck_ads where owner_id = p_user;

  -- Maşınlarım: his own trucks go; in other people's he is no longer the driver.
  delete from fleet_trucks where owner_id = p_user;
  update fleet_trucks set driver_id = null, driver_name = null where driver_id = p_user;
  update fleet_trucks set pending_driver_id = null where pending_driver_id = p_user;

  -- A park's own bank details he entered as its manager.
  delete from tir_park_pay_details where park_id in (select id from tir_parks where manager_id = p_user);

  delete from profile_details where user_id = p_user;
  delete from profile_catalog_items where user_id = p_user;
  delete from verification_documents where user_id = p_user;
  delete from wa_verify_challenges where user_id = p_user;
  delete from user_favorites where user_id = p_user;
  delete from cargo_favorites where user_id = p_user;
  delete from market_favorites where user_id = p_user;
  delete from notifications where user_id = p_user;
  delete from push_outbox where user_id = p_user;
  delete from push_presence where user_id = p_user;
  delete from push_prefs where user_id = p_user;
  delete from push_subscriptions where user_id = p_user;
  delete from hidden_ad_phones where owner_id = p_user;
  delete from hidden_user_phones where user_id = p_user;
  update drivers set full_name = 'Silinmiş istifadəçi', phone = null, license_no = null where user_id = p_user;
end;
$$;
revoke all on function public._erase_user_content(uuid) from public, anon, authenticated;

-- The same function as 0119, with the erasing added.
create or replace function public.delete_my_account(p_confirm text)
returns void language plpgsql security definer set search_path = public, pg_temp as $$
declare
  v_uid uuid := auth.uid();
  v_mail text;
begin
  if v_uid is null then raise exception 'not_authenticated' using errcode = '28000'; end if;
  if p_confirm is distinct from 'DELETE' then raise exception 'confirm_required' using errcode = '22023'; end if;
  if not exists (select 1 from users where id = v_uid) then raise exception 'not_found' using errcode = 'P0002'; end if;
  if public.is_admin() or public.is_founder(v_uid) then
    raise exception 'admin_cannot_delete' using errcode = '42501';
  end if;

  perform public._admin_log('account.self_delete', 'user', v_uid::text, null, null, 'self');
  v_mail := 'deleted-' || v_uid::text || '@deleted.tirlink.app';
  -- The ads first: a blocked account may not change its own rows.
  perform public._hide_user_ads(v_uid);
  perform public._erase_user_content(v_uid);

  update users set
    full_name = 'Silinmiş istifadəçi',
    email = v_mail,
    phone = null,
    avatar_url = null,
    birth_date = null,
    gender = null,
    is_active = false,
    is_blocked = true,
    block_reason = 'self_deleted',
    updated_at = now()
  where id = v_uid;
  -- Hiding the number may have put it aside once more (0123).
  delete from hidden_user_phones where user_id = v_uid;

  -- The sign-in is closed and the e-mail freed.
  update auth.users set email = v_mail, raw_user_meta_data = '{}'::jsonb, updated_at = now() where id = v_uid;
  if exists (select 1 from information_schema.columns
             where table_schema = 'auth' and table_name = 'users' and column_name = 'banned_until') then
    execute 'update auth.users set banned_until = ''infinity'' where id = $1' using v_uid;
  end if;
  if exists (select 1 from information_schema.columns
             where table_schema = 'auth' and table_name = 'users' and column_name = 'phone') then
    execute 'update auth.users set phone = null where id = $1' using v_uid;
  end if;
  if to_regclass('auth.identities') is not null then
    execute 'delete from auth.identities where user_id = $1' using v_uid;
  end if;
  if to_regclass('auth.sessions') is not null then
    execute 'delete from auth.sessions where user_id = $1' using v_uid;
  end if;
end;
$$;
revoke all on function public.delete_my_account(text) from public, anon;
grant execute on function public.delete_my_account(text) to authenticated;

-- Final check: every table the function touches is there (else nothing changes).
do $$
declare t text;
begin
  foreach t in array array['cargo', 'conversations', 'shipments', 'cargo_promo_orders', 'cargo_vip_orders', 'cargo_contacts',
    'market_listings', 'market_promo_orders', 'market_vip_orders', 'service_providers', 'job_applications', 'job_vacancies',
    'job_seeker_profiles', 'empty_truck_ads', 'fleet_trucks', 'tir_parks', 'tir_park_pay_details', 'profile_details',
    'profile_catalog_items', 'verification_documents', 'wa_verify_challenges', 'user_favorites', 'cargo_favorites',
    'market_favorites', 'notifications', 'push_outbox', 'push_presence', 'push_prefs', 'push_subscriptions',
    'hidden_ad_phones', 'hidden_user_phones', 'drivers'] loop
    if to_regclass('public.' || t) is null then raise exception '0161: table % is missing — nothing changed', t; end if;
  end loop;
end $$;

commit;

notify pgrst, 'reload schema';
