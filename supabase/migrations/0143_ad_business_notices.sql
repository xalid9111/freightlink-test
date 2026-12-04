-- 0143 — UTEP Reklam: notices for the company's owner and the Baş admin
-- (owner, 04.12.2026: "işçi borcu silərsə ödənilməsi barədə məlumat
-- yönetici profilində görünsün … Sahibkar və Baş admin … bildiriş sahibkar
-- panelinə gəlsin, basıldıqda sahibkar panelinə keçid … əlavə olunan işlər
-- bildirişdə görünsün, misal üçün: Neuro Reklam +20 AZN").
-- Forward-only, re-runnable; nothing existing is changed or deleted:
--   * a new job (adbiz_entries insert) → "<company> +<amount> AZN" to the
--     company's active owner(s) and every Baş admin, never to the one who
--     wrote it;
--   * a paid (deleted) debt → also to every Baş admin (the owner(s) already
--     get it from adbiz_debt_delete, 0141), never to the one who deleted it.
-- Triggers only add rows to notifications; they never stop the write.
begin;

do $$
begin
  if to_regclass('public.adbiz_debts') is null or to_regclass('public.finance_admins') is null
     or to_regclass('public.founders') is null then
    raise exception '0143: run 0037, 0045 and 0141 first — nothing changed';
  end if;
end $$;

-- Every Baş admin (the rule of is_chief_admin(), for all accounts).
create or replace function public._chief_admin_ids()
returns setof uuid language sql stable security definer set search_path = public, pg_temp as $$
  select u.id from users u
   where u.role = 'admin'
     and (exists (select 1 from finance_admins f where f.user_id = u.id)
          or exists (select 1 from founders f where f.user_id = u.id));
$$;
revoke all on function public._chief_admin_ids() from public, anon, authenticated;

create or replace function public._adbiz_entry_notice()
returns trigger language plpgsql security definer set search_path = public, pg_temp as $$
declare v_company text; v_name text; v_actor uuid; v_amount text;
begin
  begin
    v_actor := coalesce(auth.uid(), new.created_by, new.user_id);
    select btrim(name) into v_company from adbiz_companies where id = new.company_id;
    select coalesce(nullif(btrim(full_name), ''), '') into v_name from users where id = new.user_id;
    v_amount := case when new.amount = trunc(new.amount) then trunc(new.amount)::text else new.amount::text end;
    insert into notifications (user_id, type, title, body, data)
    select r.uid, 'adbiz_entry_new', coalesce(v_company, '') || ' +' || v_amount || ' AZN', new.title,
           jsonb_build_object('company_id', new.company_id, 'company', v_company, 'worker_id', new.user_id,
                              'name', v_name, 'title', new.title, 'amount', new.amount, 'entry_id', new.id)
      from (select m.user_id as uid from adbiz_members m
             where m.company_id = new.company_id and m.role = 'owner' and m.is_active
            union
            select c from public._chief_admin_ids() c) r
     where r.uid <> v_actor;
  exception when others then
    null; -- a notice never stops the job from being saved
  end;
  return new;
end $$;
revoke all on function public._adbiz_entry_notice() from public, anon, authenticated;

drop trigger if exists trg_adbiz_entry_notice on public.adbiz_entries;
create trigger trg_adbiz_entry_notice after insert on public.adbiz_entries
  for each row execute function public._adbiz_entry_notice();

create or replace function public._adbiz_debt_paid_chief_notice()
returns trigger language plpgsql security definer set search_path = public, pg_temp as $$
declare v_company text; v_name text; v_actor uuid;
begin
  begin
    v_actor := coalesce(auth.uid(), new.deleted_by);
    select btrim(name) into v_company from adbiz_companies where id = new.company_id;
    select coalesce(nullif(btrim(full_name), ''), '') into v_name from users where id = v_actor;
    insert into notifications (user_id, type, title, body, data)
    select c, 'adbiz_debt_paid', 'Borc ödənildi', new.title,
           jsonb_build_object('company_id', new.company_id, 'company', v_company, 'worker_id', new.user_id,
                              'name', v_name, 'title', new.title, 'amount', new.amount, 'note', new.delete_note)
      from public._chief_admin_ids() c
     where c <> coalesce(v_actor, '00000000-0000-0000-0000-000000000000'::uuid)
       -- the company's owners already got it from adbiz_debt_delete (0141)
       and not exists (select 1 from adbiz_members m where m.company_id = new.company_id
                          and m.user_id = c and m.role = 'owner' and m.is_active);
  exception when others then
    null;
  end;
  return new;
end $$;
revoke all on function public._adbiz_debt_paid_chief_notice() from public, anon, authenticated;

drop trigger if exists trg_adbiz_debt_paid_chief_notice on public.adbiz_debts;
create trigger trg_adbiz_debt_paid_chief_notice after update of deleted_at on public.adbiz_debts
  for each row when (old.deleted_at is null and new.deleted_at is not null)
  execute function public._adbiz_debt_paid_chief_notice();

commit;
notify pgrst, 'reload schema';
