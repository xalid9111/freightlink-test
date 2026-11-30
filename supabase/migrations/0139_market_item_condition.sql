-- =====================================================================
-- 0139 — TIR Bazarı: "Yeni" / "İşlənmiş" for trailers (owner, 30.11.2026)
--
-- A trailer (Qoşqu) or semi-trailer (Yarımqoşqu) has no engine: its sale
-- form no longer asks for mileage, horsepower, gearbox, engine or fuel,
-- but whether it is new or used.
--
-- New optional column of market_listings:
-- * item_condition: 'new' (Yeni) or 'used' (İşlənmiş); empty = not given,
--   so every older ad stays as it is.
--
-- Safe: forward-only, re-runnable. No row is changed or deleted; no table,
-- column, constraint, policy or grant is removed. One transaction: applied
-- together or not at all (a check at the end stops it).
-- =====================================================================

begin;

alter table public.market_listings add column if not exists item_condition text;

do $$
begin
  if not exists (select 1 from pg_constraint
                  where conrelid = 'public.market_listings'::regclass
                    and conname = 'market_listings_item_condition_check') then
    alter table public.market_listings add constraint market_listings_item_condition_check
      check (item_condition is null or item_condition in ('new', 'used'));
  end if;
end $$;

-- Final check: the column and its rule are in place.
do $$
begin
  if not exists (select 1 from information_schema.columns
                  where table_schema = 'public' and table_name = 'market_listings'
                    and column_name = 'item_condition')
     or not exists (select 1 from pg_constraint
                     where conrelid = 'public.market_listings'::regclass
                       and conname = 'market_listings_item_condition_check') then
    raise exception '0139: final check failed — nothing changed';
  end if;
end $$;

-- PostgREST sees the new column at once (sent at commit).
notify pgrst, 'reload schema';

commit;
