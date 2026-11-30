begin;

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('startup-videos', 'startup-videos', true, 256000, array['video/mp4'])
on conflict (id) do update set public = excluded.public,
  file_size_limit = excluded.file_size_limit, allowed_mime_types = excluded.allowed_mime_types;

create table if not exists public.startup_animations (
  slot text primary key,
  value text,
  check (
    (slot in ('computer_enabled', 'phone_enabled') and value is not null and value in ('true', 'false'))
    or (slot in ('computer_day', 'computer_night', 'phone_day', 'phone_night')
      and (value is null or value = '' or value ~ ('^' || slot || '/[0-9a-f]{32}[.]mp4$')))
  )
);
alter table public.startup_animations enable row level security;
revoke all on public.startup_animations from public, anon, authenticated;
grant select on public.startup_animations to anon, authenticated;
drop policy if exists startup_animations_read on public.startup_animations;
create policy startup_animations_read on public.startup_animations for select to anon, authenticated using (true);

drop policy if exists startup_videos_insert on storage.objects;
create policy startup_videos_insert on storage.objects for insert to authenticated
with check (
  bucket_id = 'startup-videos' and public.is_chief_admin()
  and name ~ '^(computer|phone)_(day|night)/[0-9a-f]{32}[.]mp4$'
);

drop policy if exists startup_videos_admin_read on storage.objects;
create policy startup_videos_admin_read on storage.objects for select to authenticated
using (bucket_id = 'startup-videos' and public.is_chief_admin());

drop policy if exists startup_videos_delete on storage.objects;
create policy startup_videos_delete on storage.objects for delete to authenticated
using (
  bucket_id = 'startup-videos' and public.is_chief_admin()
  and not exists (select 1 from public.startup_animations where value = name)
);

create or replace function public.admin_startup_animation_set(p_slot text, p_value text)
returns void language plpgsql security definer set search_path = public, pg_temp as $$
begin
  if not public.is_chief_admin() then
    raise exception 'chief_admin_only' using errcode = '42501';
  end if;
  if p_slot in ('computer_day', 'computer_night', 'phone_day', 'phone_night')
      and p_value is not null and p_value <> ''
      and not exists (select 1 from storage.objects where bucket_id = 'startup-videos' and name = p_value) then
    raise exception 'startup_video_missing' using errcode = '22023';
  end if;
  insert into public.startup_animations (slot, value) values (p_slot, p_value)
  on conflict (slot) do update set value = excluded.value;
  perform public._admin_log('startup_animation.set', 'startup_animation', p_slot,
    null, jsonb_build_object('value', p_value), null);
end;
$$;
revoke all on function public.admin_startup_animation_set(text, text) from public, anon;
grant execute on function public.admin_startup_animation_set(text, text) to authenticated;

commit;
notify pgrst, 'reload schema';