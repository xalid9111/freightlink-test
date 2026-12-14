-- Chats started from a TIR Bazarı ad — 0155. Rolled back.
\set seller '''a0000000-0000-4000-8000-000000000012'''
\set buyer  '''a0000000-0000-4000-8000-000000000021'''
\set third  '''a0000000-0000-4000-8000-000000000013'''
\set m1 '''aa155000-0000-4000-8000-000000000001'''
\set m2 '''aa155000-0000-4000-8000-000000000002'''

begin;
create temp table ids (k text primary key, id uuid) on commit drop;
grant all on ids to authenticated;
set role authenticated;
select tests.login(:seller);
insert into public.market_listings (id, category, brand, model, year, price, currency, city, photos)
values (:m1, 'truck', 'Volvo', 'FH 500', 2018, 45000, 'AZN', 'Baku', '{a.jpg}'),
       (:m2, 'truck', 'DAF', 'XF', 2019, 50000, 'EUR', 'Baku', '{a.jpg}');
update public.market_listings set status = 'active' where id = :m1;

select tests.login(:buyer);
insert into ids select 'm', (public.get_or_create_market_conversation(:m1)).id;
select tests.check((select market_listing_id = :m1 and market_title = 'Volvo FH 500 — 2018'
                       and cargo_owner_id = :buyer and carrier_user_id = :seller and cargo_id is null and service_id is null
                      from public.conversations where id = (select id from ids where k='m')),
  'M1 the chat remembers the ad (its name); the receiver is the ad''s owner');
select tests.check((public.get_or_create_market_conversation(:m1)).id = (select id from ids where k='m'), 'M2 the same ad: the same chat');
insert into ids select 'd', (public.get_or_create_direct_conversation(:seller)).id;
select tests.check((select id from ids where k='d') <> (select id from ids where k='m')
                   and (select market_listing_id is null from public.conversations where id = (select id from ids where k='d')),
  'M3 the person-to-person chat stays separate');
select tests.check((public.get_or_create_direct_conversation(:seller)).id = (select id from ids where k='d'),
  'M4 the direct chat is found again, never the ad''s chat');
insert into public.messages (conversation_id, sender_id, receiver_id, message)
values ((select id from ids where k='m'), :buyer, :seller, 'Salam, maşın satılır?');
select tests.check(exists (select 1 from public.messages where conversation_id = (select id from ids where k='m')), 'M5 a message goes into the ad''s chat');
select tests.check(tests.err($$ insert into public.conversations (cargo_owner_id, carrier_user_id, market_listing_id, market_title)
  values ('a0000000-0000-4000-8000-000000000021', 'a0000000-0000-4000-8000-000000000012', 'aa155000-0000-4000-8000-000000000001', 'Fake') $$)
  like '%row-level security%', 'M6 a user cannot write an ad into a chat himself');
select tests.check(tests.err(format($$ select public.get_or_create_market_conversation(%L) $$, :m2)) like '%not_found%',
  'M7 a draft ad cannot be written to');

select tests.login(:seller);
select tests.check((select market_title = 'Volvo FH 500 — 2018' from public.conversations where id = (select id from ids where k='m')),
  'M8 the seller sees which ad the chat is about');
select tests.check(tests.err(format($$ select public.get_or_create_market_conversation(%L) $$, :m1)) like '%invalid_user%',
  'M9 not to one''s own ad');
select tests.login(:third);
select tests.check(not exists (select 1 from public.conversations where id = (select id from ids where k='m')), 'M10 others do not see it');
reset role;
select tests.summary('TIR BAZARI SÖHBƏT KONTEKSTİ (0155)');
rollback;
