-- =====================================================================
-- 0154 — TIR Bazarı: the quick filters "Premium" and "Kredit"
-- (owner's picture, 14.12.2026: "Premium · Sifarişlə · Kredit" over the
-- search on the new phone design; "Sifarişlə" already works through
-- market_search's p_availability)
--
-- * market_search_flags(...): the same search as market_search (same
--   parameters, same rules, same order — its text copied from 0066) plus
--   two more:
--     p_premium_only = only ads whose Premium is running (0066);
--     p_credit       = true: only ads sold with interest (0140 credit).
--   The app calls it ONLY while one of the two is on; every other search
--   keeps calling market_search, which this file does NOT touch.
-- * security invoker: the row rules (RLS) still decide what is seen;
--   visitors (0107) may call it, like market_search.
--
-- Safe: forward-only, re-runnable. One new function; no table, column,
-- row, policy or other function is changed or removed. One transaction
-- with a final check.
-- =====================================================================

begin;

create or replace function public.market_search_flags(
  p_category text default null,
  p_q text default null,
  p_brand text default null,
  p_model text default null,
  p_city text default null,
  p_min_price numeric default null,
  p_max_price numeric default null,
  p_year_from integer default null,
  p_year_to integer default null,
  p_max_mileage integer default null,
  p_vip_only boolean default false,
  p_limit integer default 20,
  p_offset integer default 0,
  p_body_type text default null,
  p_brands text[] default null,
  p_models text[] default null,
  p_availability text default null,
  p_axle_formula text default null,
  p_equipment text[] default null,
  p_damaged boolean default null,
  p_premium_only boolean default false,
  p_credit boolean default null
) returns setof public.market_listings
language sql stable security invoker set search_path = public, pg_temp as $$
  select l.* from public.market_listings l
  where l.status = 'active'
    and (p_category is null or l.category = p_category)
    and (p_body_type is null or l.body_type = p_body_type)
    and (p_availability is null or coalesce(l.availability, 'in_stock') = p_availability)
    and (p_axle_formula is null or l.axle_formula = p_axle_formula)
    and (p_equipment is null or l.equipment @> p_equipment)
    and (p_damaged is null or l.damaged = p_damaged)
    and ((p_brand is null and p_brands is null)
         or lower(l.brand) = lower(p_brand)
         or public.market_name_key(l.brand) in (select public.market_name_key(x) from unnest(p_brands) x))
    and ((p_model is null and p_models is null)
         or lower(l.model) = lower(p_model)
         or public.market_name_key(l.model) in (select public.market_name_key(x) from unnest(p_models) x))
    and (p_city is null or l.city ilike '%' || p_city || '%')
    and (p_min_price is null or l.price >= p_min_price)
    and (p_max_price is null or l.price <= p_max_price)
    and (p_year_from is null or l.year >= p_year_from)
    and (p_year_to is null or l.year <= p_year_to)
    and (p_max_mileage is null or l.mileage_km <= p_max_mileage)
    and (not coalesce(p_vip_only, false) or public.market_vip_active(l.is_vip, l.vip_until))
    and (nullif(btrim(coalesce(p_q, '')), '') is null
         or l.brand ilike '%' || btrim(p_q) || '%'
         or l.model ilike '%' || btrim(p_q) || '%'
         or l.city ilike '%' || btrim(p_q) || '%'
         or (l.brand || ' ' || coalesce(l.model, '')) ilike '%' || btrim(p_q) || '%')
    -- The two quick filters (the only difference from market_search).
    and (not coalesce(p_premium_only, false) or public.market_premium_active(l.premium_until))
    and (p_credit is null or coalesce(l.credit, false) = p_credit)
  order by public.market_vip_active(l.is_vip, l.vip_until) desc, public.market_lifted_at(l) desc, l.created_at desc
  limit greatest(1, least(coalesce(p_limit, 20), 60))
  offset greatest(0, coalesce(p_offset, 0));
$$;

revoke all on function public.market_search_flags(text, text, text, text, text, numeric, numeric, integer, integer, integer, boolean, integer, integer, text, text[], text[], text, text, text[], boolean, boolean, boolean) from public;
grant execute on function public.market_search_flags(text, text, text, text, text, numeric, numeric, integer, integer, integer, boolean, integer, integer, text, text[], text[], text, text, text[], boolean, boolean, boolean) to authenticated, anon;

-- Final check: the new function is there and market_search is still one.
do $$
begin
  if to_regprocedure('public.market_search_flags(text, text, text, text, text, numeric, numeric, integer, integer, integer, boolean, integer, integer, text, text[], text[], text, text, text[], boolean, boolean, boolean)') is null
     or (select count(*) from pg_proc p join pg_namespace n on n.oid = p.pronamespace
          where n.nspname = 'public' and p.proname = 'market_search') <> 1 then
    raise exception '0154: final check failed — nothing changed';
  end if;
end $$;

notify pgrst, 'reload schema';

commit;
