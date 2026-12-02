-- CAL-1A: calendarios laborales versionados y asignaciones seguras.
-- No crea vacaciones, ausencias, avisos ni modifica work_sessions.

create table if not exists public.labor_calendars (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.organizations(id) on delete restrict,
  name text not null check (length(trim(name)) between 1 and 160),
  timezone text not null check (timezone <> ''),
  territorial_scope text not null check (territorial_scope in ('state','autonomous_community','municipal','company','work_center')),
  territory_code text,
  valid_from date not null,
  valid_to date,
  status text not null default 'active' check (status in ('draft','active','archived')),
  revision integer not null default 1 check (revision > 0),
  created_by uuid not null references auth.users(id),
  updated_by uuid not null references auth.users(id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (id, organization_id),
  check (valid_to is null or valid_to >= valid_from),
  check ((territorial_scope = 'state' and territory_code is null) or territorial_scope <> 'state')
);

create table if not exists public.labor_calendar_rules (
  id uuid primary key default gen_random_uuid(),
  calendar_id uuid not null references public.labor_calendars(id) on delete restrict,
  organization_id uuid not null references public.organizations(id) on delete restrict,
  weekday smallint not null check (weekday between 1 and 7),
  sequence_no smallint not null default 1 check (sequence_no > 0),
  is_working_day boolean not null default true,
  start_local time,
  end_local time,
  ends_next_day boolean not null default false,
  created_by uuid not null references auth.users(id),
  updated_by uuid not null references auth.users(id),
  revision integer not null default 1 check (revision > 0),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (calendar_id, weekday, sequence_no),
  constraint labor_rule_org_matches_calendar foreign key (calendar_id, organization_id)
    references public.labor_calendars(id, organization_id) on delete restrict,
  check (is_working_day or (start_local is null and end_local is null and not ends_next_day)),
  check (is_working_day and start_local is not null and end_local is not null or not is_working_day)
);

create table if not exists public.labor_calendar_assignments (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.organizations(id) on delete restrict,
  worker_id uuid not null references public.workers(id) on delete restrict,
  calendar_id uuid not null references public.labor_calendars(id) on delete restrict,
  valid_from date not null,
  valid_to date,
  status text not null default 'active' check (status in ('active','inactive')),
  revision integer not null default 1 check (revision > 0),
  created_by uuid not null references auth.users(id),
  updated_by uuid not null references auth.users(id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (valid_to is null or valid_to >= valid_from),
  constraint labor_assignment_org_matches_worker foreign key (worker_id, organization_id)
    references public.workers(id, organization_id) on delete restrict,
  constraint labor_assignment_org_matches_calendar foreign key (calendar_id, organization_id)
    references public.labor_calendars(id, organization_id) on delete restrict,
  constraint labor_assignment_no_overlap exclude using gist (
    worker_id with =,
    daterange(valid_from, coalesce(valid_to + 1, 'infinity'::date), '[)') with &&
  )
);

create table if not exists public.labor_calendar_exceptions (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.organizations(id) on delete restrict,
  worker_id uuid not null references public.workers(id) on delete restrict,
  calendar_id uuid references public.labor_calendars(id) on delete restrict,
  local_date date not null,
  exception_type text not null check (exception_type in ('working','rest','holiday','shift_override')),
  sequence_no smallint not null default 1 check (sequence_no > 0),
  start_local time,
  end_local time,
  ends_next_day boolean not null default false,
  reason text not null check (length(trim(reason)) between 1 and 500),
  status text not null default 'active' check (status in ('active','cancelled')),
  revision integer not null default 1 check (revision > 0),
  created_by uuid not null references auth.users(id),
  updated_by uuid not null references auth.users(id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (worker_id, local_date, sequence_no),
  constraint labor_exception_org_matches_worker foreign key (worker_id, organization_id)
    references public.workers(id, organization_id) on delete restrict,
  constraint labor_exception_org_matches_calendar foreign key (calendar_id, organization_id)
    references public.labor_calendars(id, organization_id) on delete restrict,
  check (exception_type in ('rest','holiday') and start_local is null and end_local is null and not ends_next_day or exception_type in ('working','shift_override') and start_local is not null and end_local is not null)
);

create table if not exists public.labor_calendar_audit_log (
  id bigint generated always as identity primary key,
  organization_id uuid not null references public.organizations(id) on delete restrict,
  entity_type text not null check (entity_type in ('calendar','rule','assignment','exception')),
  entity_id uuid not null,
  actor_id uuid references auth.users(id) on delete set null,
  action text not null,
  revision integer,
  reason text,
  details jsonb not null default '{}'::jsonb,
  occurred_at timestamptz not null default now()
);

create index if not exists labor_calendars_org_idx on public.labor_calendars(organization_id, valid_from);
create index if not exists labor_calendar_rules_calendar_idx on public.labor_calendar_rules(calendar_id, weekday);
create index if not exists labor_calendar_assignments_worker_idx on public.labor_calendar_assignments(worker_id, valid_from desc);
create index if not exists labor_calendar_exceptions_worker_date_idx on public.labor_calendar_exceptions(worker_id, local_date);

create or replace function public.can_manage_labor_calendar(target_organization_id uuid)
returns boolean language sql stable security invoker set search_path = public, auth as $$
  select public.is_organization_owner(target_organization_id)
      or public.has_worker_capability(target_organization_id, 'labor_records_manage');
$$;
alter function public.can_manage_labor_calendar(uuid) owner to postgres;
revoke all on function public.can_manage_labor_calendar(uuid) from public;
grant execute on function public.can_manage_labor_calendar(uuid) to authenticated;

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

create or replace function public.prevent_labor_calendar_reassignment()
returns trigger language plpgsql as $$
begin
  if tg_table_name = 'labor_calendars' and new.organization_id <> old.organization_id then
    raise exception 'No se permite reasignar el calendario de organización.' using errcode='42501';
  elsif tg_table_name = 'labor_calendar_rules' and (new.organization_id <> old.organization_id or new.calendar_id <> old.calendar_id) then
    raise exception 'No se permite reasignar la regla de calendario.' using errcode='42501';
  elsif tg_table_name = 'labor_calendar_assignments' and (new.organization_id <> old.organization_id or new.worker_id <> old.worker_id or new.calendar_id <> old.calendar_id) then
    raise exception 'No se permite reasignar la asignación histórica.' using errcode='42501';
  elsif tg_table_name = 'labor_calendar_exceptions' and (new.organization_id <> old.organization_id or new.worker_id <> old.worker_id or new.calendar_id is distinct from old.calendar_id) then
    raise exception 'No se permite reasignar la excepción histórica.' using errcode='42501';
  end if;
  return new;
end;
$$;
alter function public.prevent_labor_calendar_reassignment() owner to postgres;
revoke all on function public.prevent_labor_calendar_reassignment() from public;

drop trigger if exists labor_calendars_updated_at on public.labor_calendars;
create trigger labor_calendars_updated_at before update on public.labor_calendars for each row execute function public.set_updated_at();
drop trigger if exists labor_calendar_rules_updated_at on public.labor_calendar_rules;
create trigger labor_calendar_rules_updated_at before update on public.labor_calendar_rules for each row execute function public.set_updated_at();
drop trigger if exists labor_calendar_assignments_updated_at on public.labor_calendar_assignments;
create trigger labor_calendar_assignments_updated_at before update on public.labor_calendar_assignments for each row execute function public.set_updated_at();
drop trigger if exists labor_calendar_exceptions_updated_at on public.labor_calendar_exceptions;
create trigger labor_calendar_exceptions_updated_at before update on public.labor_calendar_exceptions for each row execute function public.set_updated_at();
drop trigger if exists labor_calendars_no_reassignment on public.labor_calendars;
create trigger labor_calendars_no_reassignment before update on public.labor_calendars for each row execute function public.prevent_labor_calendar_reassignment();
drop trigger if exists labor_calendar_rules_no_reassignment on public.labor_calendar_rules;
create trigger labor_calendar_rules_no_reassignment before update on public.labor_calendar_rules for each row execute function public.prevent_labor_calendar_reassignment();
drop trigger if exists labor_calendar_assignments_no_reassignment on public.labor_calendar_assignments;
create trigger labor_calendar_assignments_no_reassignment before update on public.labor_calendar_assignments for each row execute function public.prevent_labor_calendar_reassignment();
drop trigger if exists labor_calendar_exceptions_no_reassignment on public.labor_calendar_exceptions;
create trigger labor_calendar_exceptions_no_reassignment before update on public.labor_calendar_exceptions for each row execute function public.prevent_labor_calendar_reassignment();

drop trigger if exists labor_calendars_audit on public.labor_calendars;
create trigger labor_calendars_audit after insert or update on public.labor_calendars for each row execute function public.audit_labor_calendar_change();
drop trigger if exists labor_calendar_rules_audit on public.labor_calendar_rules;
create trigger labor_calendar_rules_audit after insert or update on public.labor_calendar_rules for each row execute function public.audit_labor_calendar_change();
drop trigger if exists labor_calendar_assignments_audit on public.labor_calendar_assignments;
create trigger labor_calendar_assignments_audit after insert or update on public.labor_calendar_assignments for each row execute function public.audit_labor_calendar_change();
drop trigger if exists labor_calendar_exceptions_audit on public.labor_calendar_exceptions;
create trigger labor_calendar_exceptions_audit after insert or update on public.labor_calendar_exceptions for each row execute function public.audit_labor_calendar_change();

alter table public.labor_calendars enable row level security;
alter table public.labor_calendar_rules enable row level security;
alter table public.labor_calendar_assignments enable row level security;
alter table public.labor_calendar_exceptions enable row level security;
alter table public.labor_calendar_audit_log enable row level security;

create policy labor_calendars_read on public.labor_calendars for select to authenticated using (
  public.can_manage_labor_calendar(organization_id)
  or exists (select 1 from public.labor_calendar_assignments a where a.calendar_id = id and public.is_active_worker_owner(a.worker_id))
);
create policy labor_calendars_insert on public.labor_calendars for insert to authenticated with check (public.can_manage_labor_calendar(organization_id) and created_by = auth.uid() and updated_by = auth.uid());
create policy labor_calendars_update on public.labor_calendars for update to authenticated using (public.can_manage_labor_calendar(organization_id)) with check (public.can_manage_labor_calendar(organization_id) and updated_by = auth.uid());
create policy labor_calendar_rules_read on public.labor_calendar_rules for select to authenticated using (
  public.can_manage_labor_calendar(organization_id)
  or exists (select 1 from public.labor_calendar_assignments a where a.calendar_id = calendar_id and public.is_active_worker_owner(a.worker_id))
);
create policy labor_calendar_rules_insert on public.labor_calendar_rules for insert to authenticated with check (public.can_manage_labor_calendar(organization_id) and created_by = auth.uid() and updated_by = auth.uid());
create policy labor_calendar_rules_update on public.labor_calendar_rules for update to authenticated using (public.can_manage_labor_calendar(organization_id)) with check (public.can_manage_labor_calendar(organization_id) and updated_by = auth.uid());
create policy labor_calendar_assignments_read on public.labor_calendar_assignments for select to authenticated using (public.can_manage_labor_calendar(organization_id) or public.is_active_worker_owner(worker_id));
create policy labor_calendar_assignments_insert on public.labor_calendar_assignments for insert to authenticated with check (public.can_manage_labor_calendar(organization_id) and created_by = auth.uid() and updated_by = auth.uid());
create policy labor_calendar_assignments_update on public.labor_calendar_assignments for update to authenticated using (public.can_manage_labor_calendar(organization_id)) with check (public.can_manage_labor_calendar(organization_id) and updated_by = auth.uid());
create policy labor_calendar_exceptions_read on public.labor_calendar_exceptions for select to authenticated using (public.can_manage_labor_calendar(organization_id) or public.is_active_worker_owner(worker_id));
create policy labor_calendar_exceptions_insert on public.labor_calendar_exceptions for insert to authenticated with check (public.can_manage_labor_calendar(organization_id) and created_by = auth.uid() and updated_by = auth.uid());
create policy labor_calendar_exceptions_update on public.labor_calendar_exceptions for update to authenticated using (public.can_manage_labor_calendar(organization_id)) with check (public.can_manage_labor_calendar(organization_id) and updated_by = auth.uid());
create policy labor_calendar_audit_read on public.labor_calendar_audit_log for select to authenticated using (public.can_manage_labor_calendar(organization_id) or exists (select 1 from public.workers w where w.id = (select a.worker_id from public.labor_calendar_assignments a where a.id = entity_id) and public.is_active_worker_owner(w.id)));

revoke all on public.labor_calendars, public.labor_calendar_rules, public.labor_calendar_assignments, public.labor_calendar_exceptions, public.labor_calendar_audit_log from anon;
grant select, insert, update on public.labor_calendars, public.labor_calendar_rules, public.labor_calendar_assignments, public.labor_calendar_exceptions to authenticated;
grant select on public.labor_calendar_audit_log to authenticated;
revoke delete on public.labor_calendars, public.labor_calendar_rules, public.labor_calendar_assignments, public.labor_calendar_exceptions, public.labor_calendar_audit_log from authenticated;

create or replace function public.create_labor_calendar(
  p_organization_id uuid, p_name text, p_timezone text, p_territorial_scope text, p_territory_code text,
  p_valid_from date, p_valid_to date
) returns uuid language plpgsql security invoker set search_path = public, auth as $$
declare v_id uuid;
begin
  if not public.can_manage_labor_calendar(p_organization_id) then raise insufficient_privilege; end if;
  if p_timezone not in (select name from pg_timezone_names) then raise exception 'Zona horaria IANA no válida' using errcode='22023'; end if;
  insert into public.labor_calendars(organization_id,name,timezone,territorial_scope,territory_code,valid_from,valid_to,created_by,updated_by)
  values(p_organization_id,trim(p_name),p_timezone,p_territorial_scope,p_territory_code,p_valid_from,p_valid_to,auth.uid(),auth.uid()) returning id into v_id;
  return v_id;
end;
$$;
revoke all on function public.create_labor_calendar(uuid,text,text,text,text,date,date) from public;
grant execute on function public.create_labor_calendar(uuid,text,text,text,text,date,date) to authenticated;

create or replace function public.update_labor_calendar(p_id uuid, p_expected_revision integer, p_name text, p_timezone text, p_valid_to date, p_status text, p_reason text)
returns public.labor_calendars language plpgsql security invoker set search_path = public, auth as $$
declare v_row public.labor_calendars;
begin
  select * into v_row from public.labor_calendars where id=p_id;
  if not found then raise exception 'Calendario no encontrado' using errcode='42501'; end if;
  if not public.can_manage_labor_calendar(v_row.organization_id) then raise insufficient_privilege; end if;
  if v_row.revision <> p_expected_revision then raise exception 'Revisión de calendario desfasada' using errcode='40001'; end if;
  update public.labor_calendars set name=trim(p_name), timezone=p_timezone, valid_to=p_valid_to, status=p_status, revision=revision+1, updated_by=auth.uid() where id=p_id returning * into v_row;
  return v_row;
end;
$$;
revoke all on function public.update_labor_calendar(uuid,integer,text,text,date,text,text) from public;
grant execute on function public.update_labor_calendar(uuid,integer,text,text,date,text,text) to authenticated;

create or replace function public.assign_worker_labor_calendar(p_worker_id uuid, p_calendar_id uuid, p_valid_from date, p_valid_to date)
returns uuid language plpgsql security invoker set search_path = public, auth as $$
declare v_id uuid; v_org uuid; v_calendar_org uuid;
begin
  select organization_id into v_org from public.workers where id=p_worker_id and status <> 'archived';
  if v_org is null then raise exception 'Trabajador no disponible' using errcode='42501'; end if;
  select organization_id into v_calendar_org from public.labor_calendars where id=p_calendar_id and status <> 'archived';
  if v_calendar_org is null or v_calendar_org <> v_org or not public.can_manage_labor_calendar(v_org) then raise insufficient_privilege; end if;
  insert into public.labor_calendar_assignments(organization_id,worker_id,calendar_id,valid_from,valid_to,created_by,updated_by)
  values(v_org,p_worker_id,p_calendar_id,p_valid_from,p_valid_to,auth.uid(),auth.uid()) returning id into v_id;
  return v_id;
end;
$$;
revoke all on function public.assign_worker_labor_calendar(uuid,uuid,date,date) from public;
grant execute on function public.assign_worker_labor_calendar(uuid,uuid,date,date) to authenticated;

create or replace function public.deactivate_labor_calendar_assignment(p_id uuid, p_expected_revision integer, p_effective_to date, p_reason text)
returns boolean language plpgsql security invoker set search_path = public, auth as $$
declare v_org uuid; v_revision integer;
begin
  select organization_id,revision into v_org,v_revision from public.labor_calendar_assignments where id=p_id;
  if v_org is null or not public.can_manage_labor_calendar(v_org) then raise insufficient_privilege; end if;
  if v_revision <> p_expected_revision then raise exception 'Revisión de asignación desfasada' using errcode='40001'; end if;
  update public.labor_calendar_assignments set status='inactive', valid_to=coalesce(p_effective_to,valid_to), revision=revision+1, updated_by=auth.uid() where id=p_id;
  return true;
end;
$$;
revoke all on function public.deactivate_labor_calendar_assignment(uuid,integer,date,text) from public;
grant execute on function public.deactivate_labor_calendar_assignment(uuid,integer,date,text) to authenticated;
