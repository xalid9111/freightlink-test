-- =====================================================================
-- 0155 — Mesajlar: chats started from a TIR Bazarı ad
-- (owner, 14.12.2026: the Mesajlar tabs Şəxsi · Tır Bazarı · Mağaza/Servis
-- · Yüklər — "SQL ilə ayır")
--
-- * conversations.market_listing_id + market_title: the ad a chat started
--   from ("Mesaj yaz" / "Təklif et" on an ad page). Set ONLY by the server
--   (get_or_create_market_conversation), like the service page of 0100.
-- * get_or_create_market_conversation(p_listing): one chat per writer and
--   ad; the receiver is the ad's owner; never one's own ad; only an active
--   or sold ad (or one's admin rights).
-- * get_or_create_direct_conversation: the person-to-person chat is never
--   an ad's chat (its text from 0100 + one line); the user's own insert
--   never carries an ad (the 0100 policy + two lines).
-- * Chats made before this file stay as they are (no row is changed): they
--   remain person-to-person chats.
--
-- Safe: forward-only, re-runnable. Two new nullable columns, an index, a
-- new function, one replaced function, one replaced policy. No row is
-- changed or deleted. One transaction with a final check.
-- =====================================================================

begin;

alter table public.conversations add column if not exists market_listing_id uuid references public.market_listings(id) on delete set null;
alter table public.conversations add column if not exists market_title text;
create index if not exists idx_conversations_market on public.conversations(market_listing_id) where market_listing_id is not null;

-- A user's own insert never carries a page or an ad (only the functions do).
drop policy if exists "conversations_create" on public.conversations;
create policy "conversations_create" on public.conversations
  for insert to authenticated
  with check (
    (auth.uid() = cargo_owner_id or auth.uid() = carrier_user_id)
    and cargo_owner_id <> carrier_user_id
    and (cargo_id is null or cargo_owner_id = (select c.owner_id from public.cargo c where c.id = cargo_id))
    and service_id is null and service_name is null and service_kind is null
    and market_listing_id is null and market_title is null
  );

-- The person-to-person chat: never a page chat, never an ad's chat.
create or replace function public.get_or_create_direct_conversation(p_other uuid)
returns public.conversations
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_me uuid := auth.uid();
  v_conv public.conversations;
begin
  if v_me is null then
    raise exception 'not_authenticated' using errcode = '28000';
  end if;
  if p_other is null or p_other = v_me then
    raise exception 'invalid_user' using errcode = '22023';
  end if;
  if not exists (select 1 from public.users where id = p_other) then
    raise exception 'user_not_found' using errcode = 'P0002';
  end if;
  -- one direct chat per pair, even with two simultaneous taps
  perform pg_advisory_xact_lock(hashtext(least(v_me, p_other)::text || greatest(v_me, p_other)::text));

  select * into v_conv from public.conversations c
  where c.cargo_id is null and c.shipment_id is null and c.service_id is null
    and c.market_listing_id is null and c.market_title is null
    and ((c.cargo_owner_id = v_me and c.carrier_user_id = p_other)
      or (c.cargo_owner_id = p_other and c.carrier_user_id = v_me))
  order by c.created_at
  limit 1;

  if v_conv.id is null then
    insert into public.conversations (cargo_id, cargo_owner_id, carrier_user_id)
    values (null, v_me, p_other)
    returning * into v_conv;
  end if;
  return v_conv;
end;
$$;
grant execute on function public.get_or_create_direct_conversation(uuid) to authenticated;

-- "Mesaj yaz" / "Təklif et" on a TIR Bazarı ad: one chat per writer and
-- ad; the receiver is the ad's owner; the ad's name is the server's.
create or replace function public.get_or_create_market_conversation(p_listing uuid)
returns public.conversations
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_me uuid := auth.uid();
  v_l public.market_listings;
  v_title text;
  v_conv public.conversations;
begin
  if v_me is null then
    raise exception 'not_authenticated' using errcode = '28000';
  end if;
  select * into v_l from public.market_listings where id = p_listing;
  if v_l.id is null or (v_l.status not in ('active', 'sold') and not public.is_admin()) then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  if v_l.owner_id = v_me then
    raise exception 'invalid_user' using errcode = '22023';   -- one's own ad
  end if;
  v_title := nullif(btrim(concat_ws(' ', nullif(btrim(v_l.brand), ''), nullif(btrim(v_l.model), ''),
                                    case when v_l.year is not null then '— ' || v_l.year end)), '');
  v_title := left(coalesce(v_title, '#' || v_l.listing_no), 160);

  perform pg_advisory_xact_lock(hashtext(v_me::text || p_listing::text));
  select * into v_conv from public.conversations c
   where c.market_listing_id = p_listing and c.cargo_id is null and c.shipment_id is null and c.service_id is null
     and ((c.cargo_owner_id = v_me and c.carrier_user_id = v_l.owner_id)
       or (c.cargo_owner_id = v_l.owner_id and c.carrier_user_id = v_me))
   order by c.created_at
   limit 1;

  if v_conv.id is null then
    insert into public.conversations (cargo_id, cargo_owner_id, carrier_user_id, market_listing_id, market_title)
    values (null, v_me, v_l.owner_id, p_listing, v_title)
    returning * into v_conv;
  elsif v_conv.market_title is distinct from v_title then
    update public.conversations set market_title = v_title
     where id = v_conv.id
     returning * into v_conv;
  end if;
  return v_conv;
end;
$$;
revoke all on function public.get_or_create_market_conversation(uuid) from public, anon;
grant execute on function public.get_or_create_market_conversation(uuid) to authenticated;

-- Final check.
do $$
begin
  if (select count(*) from information_schema.columns
       where table_schema = 'public' and table_name = 'conversations'
         and column_name in ('market_listing_id', 'market_title')) <> 2
     or to_regprocedure('public.get_or_create_market_conversation(uuid)') is null
     or to_regprocedure('public.get_or_create_direct_conversation(uuid)') is null
     or not exists (select 1 from pg_policies where tablename = 'conversations' and policyname = 'conversations_create') then
    raise exception '0155: final check failed — nothing changed';
  end if;
end $$;

notify pgrst, 'reload schema';

commit;
