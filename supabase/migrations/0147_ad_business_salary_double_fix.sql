-- 0147 — UTEP Reklam: the salary taken twice (owner, 05.12.2026: "175 manatlıq
-- iş görülüb, 65 manatı karta vurulub, kassada qalıb 110 AZN. 20 manat işçi
-- götürüb. Hazırki kassa 90 AZN olmalıdır").
--
-- 0145 recorded 04.12's salary (20 AZN) for Fəxri Abıyev; on 05.12 the old
-- "Maaşı götürdüm" button (removed in 0146) recorded 05.12's salary as well,
-- so the kassa showed 70 instead of 90 and closing today's day asked nothing
-- ("already taken"). This takes back ONLY that one 05.12 row of his — written
-- by himself, before any kassa close after it; the whole row is kept in the
-- history (adbiz_audit 'salary.undo'). Today's salary is then asked again when
-- he closes the day. Re-runnable (a second run finds nothing); nothing else
-- changes.
begin;
with gone as (
  delete from public.adbiz_salary_payments p
   using public.users u
   where u.id = p.user_id
     and u.full_name ilike '%ab_yev%'
     and p.work_date = date '2026-12-05'
     and p.paid_by = p.user_id
     and not exists (select 1 from public.adbiz_kassa_closes k
                      where k.user_id = p.user_id and k.v2 and k.closed_at > p.paid_at)
  returning p.*
)
insert into public.adbiz_audit (company_id, actor_id, action, entity, entity_id, old_value, new_value)
select g.company_id, null, 'salary.undo', 'member', g.user_id::text, to_jsonb(g),
       jsonb_build_object('reason', 'taken twice (04.12 + 05.12), owner 05.12.2026')
  from gone g;
commit;
