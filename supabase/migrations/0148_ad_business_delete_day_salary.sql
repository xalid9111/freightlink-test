-- 0148 — UTEP Reklam: deleting a day resets everything of that day (owner,
-- 05.12.2026: "Admin əgər günü silirsə o günə aid hər şey sıfırlansın").
--
-- adbiz_delete_day (0115, owner / Baş admin) already took the day's jobs and
-- rasxod with it (on delete cascade). The salary the worker took for that
-- date (adbiz_salary_payments, 0145) stayed and kept lowering his kassa; now
-- it goes with the day too. Everything is kept whole in the history
-- (adbiz_audit 'day.delete' now also holds 'salary'). Debts are not tied to a
-- day and stay. Re-runnable; no table changed; nothing else changes.
begin;
create or replace function public.adbiz_delete_day(p_day uuid)
returns void language plpgsql security definer set search_path = public, pg_temp as $$
declare d adbiz_days; v_snapshot jsonb;
begin
  if auth.uid() is null then raise exception 'not_authenticated' using errcode = '28000'; end if;
  select * into d from adbiz_days where id = p_day for update;
  if not found then raise exception 'not_found' using errcode = 'P0002'; end if;
  if not public.adbiz_can_manage(d.company_id) then raise exception 'not_allowed' using errcode = '42501'; end if;
  v_snapshot := jsonb_build_object(
    'day', to_jsonb(d),
    'entries', coalesce((select jsonb_agg(to_jsonb(e) order by e.created_at) from adbiz_entries e where e.day_id = d.id), '[]'::jsonb),
    'expenses', coalesce((select jsonb_agg(to_jsonb(x) order by x.created_at) from adbiz_expenses x where x.day_id = d.id), '[]'::jsonb),
    'salary', (select to_jsonb(p) from adbiz_salary_payments p where p.user_id = d.user_id and p.work_date = d.work_date));
  perform public._adbiz_log(d.company_id, 'day.delete', 'day', d.id::text, v_snapshot, null);
  -- The salary taken for that date goes with the day (0148).
  delete from adbiz_salary_payments where user_id = d.user_id and work_date = d.work_date;
  -- Its jobs and rasxod go with it (on delete cascade).
  delete from adbiz_days where id = d.id;
end $$;
commit;
