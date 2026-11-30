-- TIR BAZARI "Yeni / İşlənmiş" for trailers — 0139. Rolled back.
\set seller '''a0000000-0000-4000-8000-000000000012'''
\set buyer  '''a0000000-0000-4000-8000-000000000021'''
\set t1 '''aa139000-0000-4000-8000-000000000001'''
\set t2 '''aa139000-0000-4000-8000-000000000002'''
\set t3 '''aa139000-0000-4000-8000-000000000003'''

begin;
set role authenticated;
select tests.login(:seller);
-- t1: a new trailer · t2: a used semi-trailer · t3: an older ad (no value).
insert into public.market_listings (id, category, brand, model, year, price, currency, city, photos, item_condition)
values (:t1, 'trailer', 'Krone', 'Profi Liner', 2025, 30000, 'EUR', 'Baku', '{a.jpg}', 'new'),
       (:t2, 'semitrailer', 'Schmitz Cargobull', 'S.KO', 2018, 18000, 'EUR', 'Baku', '{a.jpg}', 'used'),
       (:t3, 'truck', 'DAF', 'XF', 2019, 50000, 'EUR', 'Baku', '{a.jpg}', null);
update public.market_listings set status = 'active' where id in (:t1, :t2, :t3);
select tests.check((select count(*) = 3 from public.market_listings where id in (:t1, :t2, :t3) and status = 'active'),
  'C1 ads with new / used / no value are saved and published');
select tests.check(tests.err($$ update public.market_listings set item_condition = 'broken' where id = 'aa139000-0000-4000-8000-000000000001' $$)
  like '%market_listings_item_condition_check%', 'C2 an unknown value is refused');
update public.market_listings set item_condition = 'used' where id = :t1;
select tests.check((select item_condition = 'used' from public.market_listings where id = :t1),
  'C3 the seller can change it');

select tests.login(:buyer);
select tests.check((select item_condition = 'used' from public.market_listings where id = :t2),
  'C4 another signed-in user reads it on the ad');
select tests.check((select count(*) = 3 from public.market_search() where id in (:t1, :t2, :t3)),
  'C5 the search still finds every ad');
reset role;

set role anon;
select tests.check((select item_condition = 'used' from public.market_listings where id = :t2),
  'C6 a visitor (0107) reads it too');
reset role;
rollback;
