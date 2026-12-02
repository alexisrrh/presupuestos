-- CAL-1A correction: avoid dereferencing transition-only fields on other entities.
create or replace function public.audit_labor_calendar_change()
returns trigger language plpgsql security definer set search_path = public, auth as $$
declare v_action text;
begin
  v_action := case when tg_op = 'INSERT' then 'created' else 'updated' end;
  if tg_table_name = 'labor_calendar_assignments' and tg_op = 'UPDATE' then
    if old.status <> new.status then
      v_action := case when new.status = 'inactive' then 'deactivated' else 'reactivated' end;
    end if;
  end if;
  insert into public.labor_calendar_audit_log(organization_id, entity_type, entity_id, actor_id, action, revision, details)
  values (new.organization_id,
    case tg_table_name when 'labor_calendars' then 'calendar' when 'labor_calendar_rules' then 'rule' when 'labor_calendar_assignments' then 'assignment' else 'exception' end,
    new.id, auth.uid(), v_action, new.revision, jsonb_build_object('table', tg_table_name));
  return new;
end;
$$;
alter function public.audit_labor_calendar_change() owner to postgres;
revoke all on function public.audit_labor_calendar_change() from public;
