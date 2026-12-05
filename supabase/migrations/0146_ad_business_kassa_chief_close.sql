-- 0146 — UTEP Reklam: "Kassa bağlandı" only by the Baş admin (owner,
-- 05.12.2026: "Kassa sadəcə Baş admin tərəfindən bağlana bilər. O seçimi
-- sil"). The worker's button is gone from the app; the server refuses
-- everybody but the Baş admin. Everything else of 0145 is unchanged.
-- Forward-only, re-runnable; no data changed.
begin;

create or replace function public.adbiz_kassa_close(p_user uuid default null)
returns uuid language plpgsql security definer set search_path = public, pg_temp as $$
declare v_user uuid := coalesce(p_user, auth.uid()); m adbiz_members; v_today date := public._adbiz_today();
        v_id uuid; k jsonb;
begin
  if auth.uid() is null then raise exception 'not_authenticated' using errcode = '28000'; end if;
  select * into m from adbiz_members where user_id = v_user for update;
  if not found then raise exception 'not_found' using errcode = 'P0002'; end if;
  if not coalesce(public.is_chief_admin(), false) then
    raise exception 'not_allowed' using errcode = '42501';
  end if;
  select id into v_id from adbiz_kassa_closes
   where user_id = v_user and v2 and closed_at > now() - interval '15 seconds'
   order by closed_at desc limit 1;
  if v_id is not null then return v_id; end if;
  k := public._adbiz_kassa_calc(m.company_id, v_user);
  insert into adbiz_kassa_closes (company_id, user_id, from_date, through_date, cash, expenses, salary, amount, closed_by, v2)
  values (m.company_id, v_user, least((k ->> 'from')::date, v_today), v_today,
          (k ->> 'cash')::numeric, (k ->> 'expenses')::numeric, (k ->> 'salary')::numeric, (k ->> 'amount')::numeric,
          auth.uid(), true)
  returning id into v_id;
  perform public._adbiz_log(m.company_id, 'kassa.close', 'member', v_user::text, null, k || jsonb_build_object('through', v_today));
  return v_id;
end $$;

revoke all on function public.adbiz_kassa_close(uuid) from public, anon;
grant execute on function public.adbiz_kassa_close(uuid) to authenticated;

commit;
notify pgrst, 'reload schema';
