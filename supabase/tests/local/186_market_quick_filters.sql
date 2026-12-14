-- TIR BAZARI quick filters "Premium" / "Kredit" — 0154. Rolled back.
\set seller '''a0000000-0000-4000-8000-000000000012'''
\set buyer  '''a0000000-0000-4000-8000-000000000021'''
\set q1 '''aa154000-0000-4000-8000-000000000001'''
\set q2 '''aa154000-0000-4000-8000-000000000002'''
\set q3 '''aa154000-0000-4000-8000-000000000003'''

begin;
set role authenticated;
select tests.login(:seller);
-- q1: credit · q2: no credit · q3: an older ad (credit not given).
insert into public.market_listings (id, category, brand, model, year, price, currency, city, photos, credit, availability)
values (:q1, 'truck', 'Volvo', 'FH', 2018, 18800, 'AZN', 'Baku', '{a.jpg}', true, 'on_order'),
       (:q2, 'truck', 'DAF', 'XF', 2019, 50000, 'EUR', 'Baku', '{a.jpg}', false, null),
       (:q3, 'truck', 'MAN', 'TGX', 2017, 30000, 'EUR', 'Baku', '{a.jpg}', null, null);
update public.market_listings set status = 'active' where id in (:q1, :q2, :q3);
reset role;
-- q2's Premium is running (set as a verified payment would, 0066).
alter table public.market_listings disable trigger user;
update public.market_listings set premium_since = now() - interval '1 day', premium_until = now() + interval '4 days' where id = :q2;
alter table public.market_listings enable trigger user;

set role authenticated;
select tests.login(:buyer);
select tests.check((select array_agg(id order by id) from public.market_search_flags(p_credit => true) where id in (:q1, :q2, :q3))
                   = array[:q1]::uuid[], 'Q1 Kredit: only the credit ad');
select tests.check((select array_agg(id order by id) from public.market_search_flags(p_premium_only => true) where id in (:q1, :q2, :q3))
                   = array[:q2]::uuid[], 'Q2 Premium: only the ad whose Premium runs');
select tests.check((select count(*) = 3 from public.market_search_flags() where id in (:q1, :q2, :q3)),
  'Q3 nothing on: the same ads as market_search');
select tests.check((select count(*) = 0 from public.market_search_flags(p_credit => true, p_premium_only => true) where id in (:q1, :q2, :q3)),
  'Q4 both on: both rules');
select tests.check((select array_agg(id) from public.market_search_flags(p_credit => true, p_availability => 'on_order') where id in (:q1, :q2, :q3))
                   = array[:q1]::uuid[], 'Q5 with Sifarişlə and the other filters');
select tests.check((select array_agg(id) from public.market_search_flags(p_limit => 100) where id in (:q1, :q2, :q3))
                   = (select array_agg(id) from public.market_search(p_limit => 100) where id in (:q1, :q2, :q3)),
  'Q6 the same order as market_search');
reset role;

set role anon;
select tests.check((select count(*) = 1 from public.market_search_flags(p_credit => true) where id in (:q1, :q2, :q3)),
  'Q7 a visitor (0107) may use it too');
reset role;
select tests.check((select count(*) = 1 from pg_proc p join pg_namespace n on n.oid = p.pronamespace
                     where n.nspname = 'public' and p.proname = 'market_search'), 'Q8 market_search untouched, still one');
rollback;
