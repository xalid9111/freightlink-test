-- 0161: "Hesabı sil" erases the user's content; other people's chats stay. Rolled back.
\set self  '''f0000000-0000-4000-8000-0000000001b2'''
\set real  '''a0000000-0000-4000-8000-000000000021'''
begin;
reset role;
insert into auth.users (instance_id, id, aud, role, email, raw_user_meta_data) values
 ('00000000-0000-0000-0000-000000000000', :self, 'authenticated', 'authenticated', 'erase@t.test', '{"full_name":"Silən"}');
update public.users set phone = '+994501112233', phone_hidden = true, gender = 'male' where id = :self;
insert into public.cargo (id, owner_id, pickup_country, pickup_city, pickup_address, destination_country, destination_city, weight_kg, offered_price, pickup_date, description)
values ('c0000000-0000-4000-8000-0000000001b1', :self, 'Azerbaijan', 'Baku', 'Ev 1', 'Georgia', 'Batumi', 1000, 100, current_date, 'söhbəti var'),
       ('c0000000-0000-4000-8000-0000000001b2', :self, 'Azerbaijan', 'Baku', 'Ev 2', 'Georgia', 'Batumi', 1000, 100, current_date, 'boş');
insert into public.conversations (id, cargo_id, cargo_owner_id, carrier_user_id)
values ('d0000000-0000-4000-8000-0000000001b1', 'c0000000-0000-4000-8000-0000000001b1', :self, :real);
insert into public.messages (conversation_id, sender_id, receiver_id, message)
values ('d0000000-0000-4000-8000-0000000001b1', :self, :real, 'salam'), ('d0000000-0000-4000-8000-0000000001b1', :real, :self, 'buyurun');
set local app.market_trusted = '1';
insert into public.market_listings (id, owner_id, category, brand, model, price, currency, status)
values ('e0000000-0000-4000-8000-0000000001b2', :self, 'truck', 'MAN', 'TGX', 100, 'AZN', 'active');
set local app.market_trusted = '';
insert into public.service_providers (id, owner_id, name, lat, lng, status, categories, phone, description)
values ('5e000000-0000-4000-8000-0000000001b2', :self, 'Öz Servis', 40.5, 49.9, 'approved', '{engine}', '+994501112233', 'mətn');
insert into public.job_vacancies (owner_id, company_name, specialties) values (:self, 'Öz MMC', '{}');
insert into public.job_seeker_profiles (user_id, full_name, specialties) values (:self, 'Özü', '{}');
insert into public.empty_truck_ads (owner_id, from_city, from_country, any_direction, truck_type, free_tons) values (:self, 'Baku', 'Azerbaijan', true, 'tent', 10);
insert into public.fleet_trucks (owner_id, name) values (:self, 'Volvo');
insert into public.fleet_trucks (owner_id, name, driver_id, driver_name) values (:real, 'Başqasının', :self, 'Silən');
insert into public.profile_details (user_id, about) values (:self, 'mənim haqqımda') on conflict (user_id) do update set about = excluded.about;
insert into public.user_favorites (user_id, kind, target_id) values (:self, 'user', :real);
create temp table others on commit drop as select
  (select count(*) from public.cargo where owner_id <> :self) c, (select count(*) from public.market_listings where owner_id <> :self) m,
  (select count(*) from public.service_providers where owner_id is distinct from :self) s, (select count(*) from public.messages) g,
  (select count(*) from public.conversations) v, (select count(*) from public.users) u;

set role authenticated;
select tests.login(:self);
select public.delete_my_account('DELETE');
reset role;
select tests.check(not exists (select 1 from public.cargo where id = 'c0000000-0000-4000-8000-0000000001b2'), 'E1 a load nobody wrote about is deleted');
select tests.check((select is_paused and description is null and pickup_address is null from public.cargo where id = 'c0000000-0000-4000-8000-0000000001b1'),
  'E2 a load with a chat: paused (off the lists), its texts gone');
select tests.check((select count(*) = 2 from public.messages where conversation_id = 'd0000000-0000-4000-8000-0000000001b1')
               and (select g = (select count(*) from public.messages) and v = (select count(*) from public.conversations) from others),
  'E3 every chat and message stays');
select tests.check(not exists (select 1 from public.market_listings where owner_id = :self), 'E4 TIR Bazarı ad deleted');
select tests.check((select status = 'suspended' and name = 'Silinmiş istifadəçi' and phone is null and description is null and lat = 0
                    from public.service_providers where id = '5e000000-0000-4000-8000-0000000001b2'), 'E5 the service: hidden and empty');
select tests.check(not exists (select 1 from public.job_vacancies where owner_id = :self) and not exists (select 1 from public.job_seeker_profiles where user_id = :self)
               and not exists (select 1 from public.empty_truck_ads where owner_id = :self) and not exists (select 1 from public.fleet_trucks where owner_id = :self)
               and not exists (select 1 from public.profile_details where user_id = :self) and not exists (select 1 from public.user_favorites where user_id = :self),
  'E6 job ads, empty truck, own trucks, profile page, favourites deleted');
select tests.check((select driver_id is null and driver_name is null from public.fleet_trucks where name = 'Başqasının'), 'E7 another owner''s truck stays, without him');
select tests.check((select full_name = 'Silinmiş istifadəçi' and phone is null and gender is null and birth_date is null and not is_active from public.users where id = :self)
               and not exists (select 1 from public.hidden_user_phones where user_id = :self)
               and not exists (select 1 from public.hidden_ad_phones where owner_id = :self), 'E8 no number left anywhere');
select tests.check((select c = (select count(*) from public.cargo where owner_id <> :self) and m = (select count(*) from public.market_listings where owner_id <> :self)
                       and s = (select count(*) from public.service_providers where owner_id is distinct from :self) and u = (select count(*) from public.users) from others),
  'E9 other people''s ads untouched');
select tests.check(tests.err($$ set role authenticated; select public._erase_user_content('a0000000-0000-4000-8000-000000000021') $$) is not null, 'E10 server only');
reset role;
select tests.summary('HESAB SİLİNƏNDƏ TƏMİZLƏMƏ (0161)');
rollback;
