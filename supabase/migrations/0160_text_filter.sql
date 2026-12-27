-- =====================================================================
-- 0160 — Bad words are masked (owner, 26.12.2026: the stores' rules —
-- "söyüş və qadağan olunmuş sözlər üçün süzgəc").
--
-- * blocked_words: the list (server only; nobody reads it through the
--   app). "word" = only that whole word; "word*" = the word with any
--   ending. A word is added or taken off here, in the SQL editor.
-- * A bad word in a message, an ad, a service, a comment or a name is
--   saved as "***". Nothing is refused: the message is still sent, the ad
--   still published.
-- * Only new or changed texts; what is already saved stays as it is.
-- * Should the filter itself fail, the text is saved unchanged.
--
-- Safe: forward-only, re-runnable. One new table, functions, triggers.
-- No existing row changes.
-- =====================================================================

begin;

create table if not exists public.blocked_words (
  word text primary key check (word = lower(btrim(word)) and word ~ '^[[:alpha:] ]{2,40}\*?$'),
  created_at timestamptz not null default now()
);
alter table public.blocked_words enable row level security;
revoke all on public.blocked_words from public, anon, authenticated;

insert into public.blocked_words (word) values
  -- az / tr
  ('siktir*'), ('sikdir*'), ('sikərəm'), ('sikerem'), ('sikerim'), ('amcıq*'), ('amcığ*'), ('amcık*'), ('amciq*'),
  ('qəhbə*'), ('qehbe*'), ('kahpe*'), ('götverən*'), ('götveren*'), ('gotveren*'), ('göt'),
  ('oğraş*'), ('gicdıllaq*'), ('gijdıllaq*'), ('gicdillaq*'), ('peysər*'), ('fahişə*'), ('orospu*'),
  ('yarrak*'), ('yarrağ*'), ('ibne*'), ('piç'), ('dalbayob*'), ('dalbayov*'),
  -- ru
  ('хуй'), ('хуя'), ('хуе*'), ('хуё*'), ('хуйн*'), ('нахуй'), ('похуй'), ('пизд*'), ('ебать'), ('ебан*'), ('ёбан*'),
  ('еблан*'), ('заеб*'), ('заёб*'), ('уебищ*'), ('уёбищ*'), ('долбоеб*'), ('долбоёб*'), ('бляд*'), ('блять'), ('бля'),
  ('мудак*'), ('мудил*'), ('пидор*'), ('пидар*'), ('сука'), ('шлюх*'), ('гандон*'), ('залуп*'),
  ('blyat*'), ('naxuy'), ('nahuy'), ('pidor*'), ('pidaras*'), ('pizdec*'),
  -- en
  ('fuck*'), ('motherfuck*'), ('shit'), ('bullshit'), ('bitch*'), ('cunt*'), ('whore*'), ('asshole*'), ('nigger*'), ('faggot*'),
  -- ka
  ('ყლე*'), ('ბოზი'), ('ბოზო'), ('მოტყნ*'), ('დედამოტყნ*'),
  -- zh
  ('操你妈'), ('傻逼'), ('他妈的')
on conflict (word) do nothing;

-- The text with every blocked word as "***". Big letters count the same
-- (İ too); Chinese is written without spaces, so it is matched anywhere.
create or replace function public._mask_words(p_text text)
returns text language plpgsql stable security definer set search_path = public, pg_temp as $$
declare v_words text; v_han text; r text := p_text;
begin
  if p_text is null or btrim(p_text) = '' then return p_text; end if;
  select string_agg(replace(replace(replace(word, 'i', '[iİ]'), 'ı', '[ıI]'), '*', '\w*'), '|') filter (where word !~ '[一-龥]'),
         string_agg(replace(word, '*', ''), '|') filter (where word ~ '[一-龥]')
    into v_words, v_han from blocked_words;
  if v_words is not null then r := regexp_replace(r, '\m(?:' || v_words || ')\M', '***', 'gi'); end if;
  if v_han is not null then r := regexp_replace(r, '(?:' || v_han || ')', '***', 'g'); end if;
  return r;
end $$;
revoke all on function public._mask_words(text) from public, anon, authenticated;

-- One trigger for every table; its arguments are the text columns.
create or replace function public._mask_words_guard()
returns trigger language plpgsql security definer set search_path = public, pg_temp as $$
declare
  v_new jsonb := to_jsonb(new);
  v_old jsonb := case when tg_op = 'UPDATE' then to_jsonb(old) else '{}'::jsonb end;
  v_patch jsonb := '{}'::jsonb;
  c text; t text; m text;
begin
  foreach c in array tg_argv loop
    t := v_new ->> c;
    if t is null or t is not distinct from (v_old ->> c) then continue; end if;
    m := public._mask_words(t);
    if m is distinct from t then v_patch := v_patch || jsonb_build_object(c, m); end if;
  end loop;
  if v_patch <> '{}'::jsonb then new := jsonb_populate_record(new, v_patch); end if;
  return new;
exception when others then
  return new;   -- the filter never stops a message or an ad
end $$;
revoke all on function public._mask_words_guard() from public, anon, authenticated;

do $$
declare r record; v_args text;
begin
  for r in select * from (values
    ('messages', array['message'], false),
    ('group_messages', array['message'], false),
    ('chat_groups', array['name'], true),
    ('users', array['full_name'], true),
    ('profile_details', array['about'], true),
    ('profile_catalog_items', array['caption'], true),
    ('cargo', array['description'], true),
    ('offers', array['message'], true),
    ('market_listings', array['brand', 'model', 'description'], true),
    ('empty_truck_ads', array['note'], true),
    ('service_providers', array['name', 'specialty', 'description'], true),
    ('service_reviews', array['comment'], true),
    ('tir_parks', array['name', 'note'], true),
    ('tir_park_reviews', array['comment'], true),
    ('job_vacancies', array['company_name', 'conditions'], true),
    ('job_seeker_profiles', array['full_name', 'note'], true),
    ('job_applications', array['message'], true)
  ) v(tbl, cols, on_update) loop
    select string_agg(quote_literal(x), ', ') into v_args from unnest(r.cols) x;
    execute format('drop trigger if exists ab_mask_words on public.%I', r.tbl);
    execute format('create trigger ab_mask_words before insert %s on public.%I for each row execute function public._mask_words_guard(%s)',
      case when r.on_update then 'or update of ' || (select string_agg(quote_ident(x), ', ') from unnest(r.cols) x) else '' end,
      r.tbl, v_args);
  end loop;
end $$;

commit;

notify pgrst, 'reload schema';
