-- TIR BAZARI barter / sale on credit / dump body m³ — 0140. Rolled back.
\set seller '''a0000000-0000-4000-8000-000000000012'''
\set buyer  '''a0000000-0000-4000-8000-000000000021'''
\set b1 '''aa140000-0000-4000-8000-000000000001'''
\set b2 '''aa140000-0000-4000-8000-000000000002'''

begin;
set role authenticated;
select tests.login(:seller);
-- b1: a dump trailer, barter + credit, 30 m³ · b2: an older-style ad (no values).
insert into public.market_listings (id, category, body_type, brand, model, year, price, currency, city, photos, barter, credit, body_volume_m3)
values (:b1, 'semitrailer', 'dump', 'Schmitz Cargobull', 'S.KI', 2018, 18000, 'EUR', 'Baku', '{a.jpg}', true, true, 30),
       (:b2, 'truck', null, 'DAF', 'XF', 2019, 50000, 'EUR', 'Baku', '{a.jpg}', null, null, null);
update public.market_listings set status = 'active' where id in (:b1, :b2);
select tests.check((select barter and credit and body_volume_m3 = 30 from public.market_listings where id = :b1),
  'B1 barter, credit and the m³ are saved');
select tests.check((select barter is null and credit is null and body_volume_m3 is null from public.market_listings where id = :b2),
  'B2 an ad without them stays empty');
select tests.check(tests.err($$ update public.market_listings set body_volume_m3 = 0 where id = 'aa140000-0000-4000-8000-000000000001' $$)
  like '%market_listings_body_volume_check%', 'B3 a volume under 1 m³ is refused');
select tests.check(tests.err($$ update public.market_listings set body_volume_m3 = 101 where id = 'aa140000-0000-4000-8000-000000000001' $$)
  like '%market_listings_body_volume_check%', 'B4 a volume over 100 m³ is refused');
update public.market_listings set barter = false where id = :b1;
select tests.check((select barter = false from public.market_listings where id = :b1), 'B5 the seller can turn barter off');

select tests.login(:buyer);
select tests.check((select credit and body_volume_m3 = 30 from public.market_listings where id = :b1),
  'B6 another signed-in user reads them on the ad');
select tests.check((select count(*) = 2 from public.market_search() where id in (:b1, :b2)),
  'B7 the search still finds both ads');
reset role;

set role anon;
select tests.check((select credit from public.market_listings where id = :b1), 'B8 a visitor (0107) reads them too');
reset role;
rollback;
