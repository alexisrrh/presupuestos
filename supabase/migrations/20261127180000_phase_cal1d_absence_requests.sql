-- CAL-1D: neutral, auditable absence/vacation requests.
-- No balances, legal entitlements, payroll effects or automatic deductions.
create table if not exists public.absence_types (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.organizations(id) on delete restrict,
  code text not null check (length(trim(code)) between 1 and 80),
  name text not null check (length(trim(name)) between 1 and 160),
  consumes_balance boolean not null default false,
  requires_attachment boolean not null default false,
  is_active boolean not null default true,
  created_by uuid not null references auth.users(id),
  created_at timestamptz not null default now(),
  unique (organization_id, code),
  unique (id, organization_id)
);

create table if not exists public.absence_requests (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.organizations(id) on delete restrict,
  worker_id uuid not null references public.workers(id) on delete restrict,
  absence_type_id uuid not null references public.absence_types(id) on delete restrict,
  start_date date not null,
  end_date date not null,
  timezone text not null check (timezone <> ''),
  reason text not null check (length(trim(reason)) between 1 and 1000),
  status text not null default 'pending' check (status in ('draft','pending','approved','rejected','cancelled','needs_review')),
  requested_by uuid not null references auth.users(id),
  resolved_by uuid references auth.users(id),
  resolved_at timestamptz,
  resolution_reason text,
  revision integer not null default 1 check (revision > 0),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (end_date >= start_date),
  constraint absence_request_org_worker foreign key (worker_id, organization_id)
    references public.workers(id, organization_id) on delete restrict,
  constraint absence_request_org_type foreign key (absence_type_id, organization_id)
    references public.absence_types(id, organization_id) on delete restrict
);

create table if not exists public.absence_request_audit_log (
  id bigint generated always as identity primary key,
  organization_id uuid not null references public.organizations(id) on delete restrict,
  request_id uuid not null references public.absence_requests(id) on delete restrict,
  worker_id uuid not null references public.workers(id) on delete restrict,
  actor_id uuid references auth.users(id) on delete set null,
  action text not null,
  from_status text,
  to_status text,
  revision integer,
  reason text,
  occurred_at timestamptz not null default now()
);

create index if not exists absence_requests_worker_dates_idx on public.absence_requests(worker_id, start_date, end_date);
create index if not exists absence_requests_org_status_idx on public.absence_requests(organization_id, status);

alter table public.absence_types enable row level security;
alter table public.absence_requests enable row level security;
alter table public.absence_request_audit_log enable row level security;

-- CAL-1D needs a worker to resolve its own identity without exposing other workers.
drop policy if exists workers_employee_self_select on public.workers;
create policy workers_employee_self_select on public.workers
  for select to authenticated
  using (user_id = auth.uid() and status = 'active');

create or replace function public.is_active_worker_in_organization(target_organization_id uuid)
returns boolean language sql stable security definer
set search_path = public, auth
as $$
  select exists (
    select 1 from public.workers w
    where w.organization_id = target_organization_id
      and w.user_id = auth.uid()
      and w.status = 'active'
  );
$$;
alter function public.is_active_worker_in_organization(uuid) owner to postgres;
revoke all on function public.is_active_worker_in_organization(uuid) from public, anon;
grant execute on function public.is_active_worker_in_organization(uuid) to authenticated;

drop policy if exists absence_types_read on public.absence_types;
create policy absence_types_read on public.absence_types for select to authenticated using (
  public.can_manage_labor_calendar(organization_id)
  or public.is_active_worker_in_organization(organization_id)
);
drop policy if exists absence_types_insert on public.absence_types;
create policy absence_types_insert on public.absence_types for insert to authenticated with check (
  public.can_manage_labor_calendar(organization_id) and created_by = auth.uid()
);
drop policy if exists absence_requests_read on public.absence_requests;
create policy absence_requests_read on public.absence_requests for select to authenticated using (
  public.can_manage_labor_calendar(organization_id) or public.is_active_worker_owner(worker_id)
);
drop policy if exists absence_requests_insert on public.absence_requests;
create policy absence_requests_insert on public.absence_requests for insert to authenticated with check (
  requested_by = auth.uid()
  and (public.is_active_worker_owner(worker_id) or public.can_manage_labor_calendar(organization_id))
);
drop policy if exists absence_request_audit_read on public.absence_request_audit_log;
create policy absence_request_audit_read on public.absence_request_audit_log for select to authenticated using (
  public.can_manage_labor_calendar(organization_id) or public.is_active_worker_owner(worker_id)
);

revoke all on public.absence_types, public.absence_requests, public.absence_request_audit_log from anon;
grant select on public.absence_types, public.absence_requests, public.absence_request_audit_log to authenticated;
grant insert on public.absence_types, public.absence_requests to authenticated;
revoke update, delete on public.absence_types, public.absence_requests, public.absence_request_audit_log from authenticated;

create or replace function public.audit_absence_request_change()
returns trigger language plpgsql security definer set search_path = public, auth as $$
begin
  insert into public.absence_request_audit_log(organization_id,request_id,worker_id,actor_id,action,from_status,to_status,revision,reason)
  values (new.organization_id,new.id,new.worker_id,auth.uid(),case when tg_op='INSERT' then 'created' else 'status_changed' end,
          case when tg_op='INSERT' then null else old.status end,new.status,new.revision,coalesce(new.resolution_reason,new.reason));
  return new;
end;
$$;
alter function public.audit_absence_request_change() owner to postgres;
revoke all on function public.audit_absence_request_change() from public, anon, authenticated, service_role;
drop trigger if exists absence_requests_audit on public.absence_requests;
create trigger absence_requests_audit after insert or update on public.absence_requests for each row execute function public.audit_absence_request_change();

create or replace function public.create_absence_request(
  p_worker_id uuid, p_absence_type_id uuid, p_start_date date, p_end_date date,
  p_timezone text, p_reason text
) returns public.absence_requests language plpgsql security invoker set search_path = public, auth as $$
declare v_worker public.workers; v_type public.absence_types; v_request public.absence_requests;
begin
  select * into v_worker from public.workers where id=p_worker_id and status='active';
  if not found or not (public.is_active_worker_owner(p_worker_id) or public.can_manage_labor_calendar(v_worker.organization_id)) then
    raise insufficient_privilege;
  end if;
  select * into v_type from public.absence_types where id=p_absence_type_id and organization_id=v_worker.organization_id and is_active;
  if not found then raise exception 'Tipo de ausencia no disponible' using errcode='42501'; end if;
  if p_timezone not in (select name from pg_timezone_names) then
    raise exception 'Zona horaria IANA no válida' using errcode='22023';
  end if;
  insert into public.absence_requests(organization_id,worker_id,absence_type_id,start_date,end_date,timezone,reason,requested_by)
  values(v_worker.organization_id,p_worker_id,p_absence_type_id,p_start_date,p_end_date,p_timezone,trim(p_reason),auth.uid()) returning * into v_request;
  return v_request;
end;
$$;

create or replace function public.resolve_absence_request(
  p_request_id uuid, p_expected_revision integer, p_decision text, p_reason text
) returns public.absence_requests language plpgsql security definer set search_path = public, auth as $$
declare v_request public.absence_requests;
begin
  select * into v_request from public.absence_requests where id=p_request_id;
  if not found or not public.can_manage_labor_calendar(v_request.organization_id) then raise insufficient_privilege; end if;
  if public.is_active_worker_owner(v_request.worker_id) then raise exception 'No se permite autoaprobar una solicitud' using errcode='42501'; end if;
  if p_decision not in ('approved','rejected') then raise exception 'Decisión no válida' using errcode='22023'; end if;
  update public.absence_requests set status=p_decision,resolved_by=auth.uid(),resolved_at=now(),resolution_reason=trim(p_reason),revision=revision+1,updated_at=now()
   where id=p_request_id and status='pending' and revision=p_expected_revision returning * into v_request;
  if not found then raise exception 'Solicitud desfasada o no pendiente' using errcode='40001'; end if;
  return v_request;
end;
$$;
alter function public.resolve_absence_request(uuid,integer,text,text) owner to postgres;

create or replace function public.cancel_absence_request(
  p_request_id uuid, p_expected_revision integer, p_reason text
) returns public.absence_requests language plpgsql security definer set search_path = public, auth as $$
declare v_request public.absence_requests;
begin
  select * into v_request from public.absence_requests where id=p_request_id;
  if not found or not (public.can_manage_labor_calendar(v_request.organization_id) or public.is_active_worker_owner(v_request.worker_id)) then raise insufficient_privilege; end if;
  update public.absence_requests set status='cancelled',resolution_reason=trim(p_reason),revision=revision+1,updated_at=now()
   where id=p_request_id and status='pending' and revision=p_expected_revision returning * into v_request;
  if not found then raise exception 'Solicitud desfasada o no pendiente' using errcode='40001'; end if;
  return v_request;
end;
$$;
alter function public.cancel_absence_request(uuid,integer,text) owner to postgres;

revoke all on function public.create_absence_request(uuid,uuid,date,date,text,text), public.resolve_absence_request(uuid,integer,text,text), public.cancel_absence_request(uuid,integer,text) from public, anon;
grant execute on function public.create_absence_request(uuid,uuid,date,date,text,text), public.resolve_absence_request(uuid,integer,text,text), public.cancel_absence_request(uuid,integer,text) to authenticated;
