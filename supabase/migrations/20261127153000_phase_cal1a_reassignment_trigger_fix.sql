-- CAL-1A correction: inspect transition columns only inside matching table branches.
create or replace function public.prevent_labor_calendar_reassignment()
returns trigger language plpgsql as $$
begin
  if tg_table_name = 'labor_calendars' then
    if new.organization_id <> old.organization_id then raise exception 'No se permite reasignar el calendario de organización.' using errcode='42501'; end if;
  elsif tg_table_name = 'labor_calendar_rules' then
    if new.organization_id <> old.organization_id or new.calendar_id <> old.calendar_id then raise exception 'No se permite reasignar la regla de calendario.' using errcode='42501'; end if;
  elsif tg_table_name = 'labor_calendar_assignments' then
    if new.organization_id <> old.organization_id or new.worker_id <> old.worker_id or new.calendar_id <> old.calendar_id then raise exception 'No se permite reasignar la asignación histórica.' using errcode='42501'; end if;
  elsif tg_table_name = 'labor_calendar_exceptions' then
    if new.organization_id <> old.organization_id or new.worker_id <> old.worker_id or new.calendar_id is distinct from old.calendar_id then raise exception 'No se permite reasignar la excepción histórica.' using errcode='42501'; end if;
  end if;
  return new;
end;
$$;
alter function public.prevent_labor_calendar_reassignment() owner to postgres;
revoke all on function public.prevent_labor_calendar_reassignment() from public;
