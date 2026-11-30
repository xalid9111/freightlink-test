-- =====================================================================
-- 0140 — TIR Bazarı: barter, sale with interest (credit), dump body volume
-- (owner, 30.11.2026: "barter və faizlə satış seçilə bilsin … samosval üçün
-- kub seçimi")
--
-- New optional columns of market_listings (empty = not given, so every
-- older ad stays as it is; no row is changed):
-- * barter: true = "Barter mümkündür".
-- * credit: true = "Faizlə (kreditlə) satış".
-- * body_volume_m3: the dump body's volume in cubic metres (1–100).
--
-- Safe: forward-only, re-runnable. No row is changed or deleted; no table,
-- column, constraint, policy or grant is removed. One transaction: applied
-- together or not at all (a check at the end stops it).
-- =====================================================================

begin;

alter table public.market_listings add column if not exists barter boolean;
alter table public.market_listings add column if not exists credit boolean;
alter table public.market_listings add column if not exists body_volume_m3 smallint;

do $$
begin
  if not exists (select 1 from pg_constraint
                  where conrelid = 'public.market_listings'::regclass
                    and conname = 'market_listings_body_volume_check') then
    alter table public.market_listings add constraint market_listings_body_volume_check
      check (body_volume_m3 is null or body_volume_m3 between 1 and 100);
  end if;
end $$;

-- Final check: the three columns and the rule are in place.
do $$
begin
  if (select count(*) from information_schema.columns
       where table_schema = 'public' and table_name = 'market_listings'
         and column_name in ('barter', 'credit', 'body_volume_m3')) <> 3
     or not exists (select 1 from pg_constraint
                     where conrelid = 'public.market_listings'::regclass
                       and conname = 'market_listings_body_volume_check') then
    raise exception '0140: final check failed — nothing changed';
  end if;
end $$;

-- PostgREST sees the new columns at once (sent at commit).
notify pgrst, 'reload schema';

commit;
