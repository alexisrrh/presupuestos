-- Fase 3A.1: expediente laboral y metadatos de documentación sensible.
-- Solo metadatos; el contenido binario y las URLs firmadas requieren el
-- servicio Storage privado y no se exponen desde estas tablas.

create extension if not exists btree_gist;

do $$
begin
  if not exists (
    select 1 from pg_constraint
    where conrelid = 'public.workers'::regclass
      and conname = 'workers_id_organization_unique'
  ) then
    alter table public.workers add constraint workers_id_organization_unique unique (id, organization_id);
  end if;
end;
$$;

create table if not exists public.organization_member_capabilities (
  organization_id uuid not null references public.organizations(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  capability text not null check (capability in ('labor_records_manage', 'labor_documents_manage', 'payroll_documents_read', 'payroll_documents_manage')),
  granted_by uuid not null references auth.users(id),
  granted_at timestamptz not null default now(),
  primary key (organization_id, user_id, capability)
);

alter table public.organization_member_capabilities enable row level security;
drop policy if exists member_capabilities_owner_read on public.organization_member_capabilities;
drop policy if exists member_capabilities_owner_write on public.organization_member_capabilities;
create policy member_capabilities_owner_read on public.organization_member_capabilities
  for select using (public.is_organization_owner(organization_id) or user_id = auth.uid());
create policy member_capabilities_owner_write on public.organization_member_capabilities
  for all using (public.is_organization_owner(organization_id))
  with check (public.is_organization_owner(organization_id) and granted_by = auth.uid());
revoke all on public.organization_member_capabilities from anon;
grant select, insert, update, delete on public.organization_member_capabilities to authenticated;

create or replace function public.has_worker_capability(target_organization_id uuid, target_capability text)
returns boolean language sql stable security definer set search_path = public, auth as $$
  select auth.uid() is not null and exists (
    select 1
    from public.organization_member_capabilities c
    join public.organization_members m
      on m.organization_id = c.organization_id and m.user_id = c.user_id
    where c.organization_id = target_organization_id
      and c.user_id = auth.uid()
      and c.capability = target_capability
      and m.is_active
      and m.role in ('owner','admin')
  );
$$;
alter function public.has_worker_capability(uuid, text) owner to postgres;
revoke all on function public.has_worker_capability(uuid, text) from public;
grant execute on function public.has_worker_capability(uuid, text) to authenticated;

create or replace function public.is_active_worker_owner(target_worker_id uuid)
returns boolean language sql stable security definer set search_path = public, auth as $$
  select auth.uid() is not null and exists (
    select 1 from public.workers w
    where w.id = target_worker_id and w.user_id = auth.uid() and w.status = 'active'
  );
$$;
alter function public.is_active_worker_owner(uuid) owner to postgres;
revoke all on function public.is_active_worker_owner(uuid) from public;
grant execute on function public.is_active_worker_owner(uuid) to authenticated;

create table if not exists public.worker_employment_records (
  id uuid primary key default gen_random_uuid(),
  worker_id uuid not null references public.workers(id) on delete restrict,
  organization_id uuid not null references public.organizations(id) on delete restrict,
  contract_type text not null,
  contractual_hours numeric(7,2) not null check (contractual_hours >= 0),
  collective_agreement text,
  professional_category text,
  hire_date date not null,
  termination_date date,
  valid_from date not null,
  valid_to date,
  version integer not null default 1 check (version > 0),
  change_reason text not null,
  created_by uuid not null references auth.users(id),
  created_at timestamptz not null default now(),
  check (termination_date is null or termination_date >= hire_date),
  check (valid_to is null or valid_to >= valid_from),
  check (valid_from >= hire_date),
  unique (worker_id, version),
  constraint worker_employment_org_matches_worker foreign key (worker_id, organization_id)
    references public.workers(id, organization_id) on delete restrict
);

create index if not exists worker_employment_records_worker_idx
  on public.worker_employment_records(worker_id, valid_from desc);

do $$
begin
  if not exists (
    select 1 from pg_constraint
    where conrelid = 'public.worker_employment_records'::regclass
      and conname = 'worker_employment_no_overlapping_validity'
  ) then
    alter table public.worker_employment_records add constraint worker_employment_no_overlapping_validity
      exclude using gist (
        worker_id with =,
        daterange(valid_from, coalesce(valid_to, 'infinity'::date), '[]') with &&
      );
  end if;
end;
$$;

create table if not exists public.worker_employment_audit_log (
  id bigint generated always as identity primary key,
  organization_id uuid not null references public.organizations(id) on delete restrict,
  worker_id uuid not null references public.workers(id) on delete restrict,
  employment_record_id uuid not null references public.worker_employment_records(id) on delete restrict,
  actor_id uuid references auth.users(id) on delete set null,
  action text not null check (action in ('created','superseded')),
  reason text not null,
  occurred_at timestamptz not null default now()
);

create table if not exists public.worker_documents (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.organizations(id) on delete restrict,
  worker_id uuid not null references public.workers(id) on delete restrict,
  category text not null check (category in ('contract','certificate','labor','payslip')),
  period_start date,
  period_end date,
  display_name text not null check (length(trim(display_name)) between 1 and 200),
  mime_type text not null,
  byte_size bigint not null check (byte_size >= 0),
  sha256 text check (sha256 is null or sha256 ~ '^[0-9a-fA-F]{64}$'),
  storage_path text not null check (
    storage_path !~ '(^/|\.\.|://)' and
    storage_path like organization_id::text || '/' || worker_id::text || '/%'
  ),
  status text not null default 'draft' check (status in ('draft','published','archived')),
  revision integer not null default 1 check (revision > 0),
  created_by uuid not null references auth.users(id),
  published_at timestamptz,
  archived_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (period_end is null or period_start is null or period_end >= period_start),
  constraint worker_documents_org_matches_worker foreign key (worker_id, organization_id)
    references public.workers(id, organization_id) on delete restrict
);

create unique index if not exists worker_documents_storage_path_uidx on public.worker_documents(storage_path);
create index if not exists worker_documents_worker_idx on public.worker_documents(worker_id, category, status);
create trigger worker_documents_set_updated_at before update on public.worker_documents
  for each row execute function public.set_updated_at();

create table if not exists public.worker_document_audit_log (
  id bigint generated always as identity primary key,
  organization_id uuid not null references public.organizations(id) on delete restrict,
  worker_id uuid not null references public.workers(id) on delete restrict,
  document_id uuid not null references public.worker_documents(id) on delete restrict,
  actor_id uuid references auth.users(id) on delete set null,
  operation text not null check (operation in ('created','published','downloaded','archived','metadata_updated')),
  result text not null check (result in ('allowed','denied')),
  reason text,
  occurred_at timestamptz not null default now(),
  technical_reference text
);

create or replace function public.audit_worker_document_change()
returns trigger language plpgsql security definer set search_path = public, auth as $$
declare v_operation text;
begin
  v_operation := case
    when tg_op = 'INSERT' then 'created'
    when old.status <> 'published' and new.status = 'published' then 'published'
    when old.status <> 'archived' and new.status = 'archived' then 'archived'
    else 'metadata_updated'
  end;
  insert into public.worker_document_audit_log
    (organization_id, worker_id, document_id, actor_id, operation, result)
  values (new.organization_id, new.worker_id, new.id, auth.uid(), v_operation, 'allowed');
  return new;
end;
$$;
alter function public.audit_worker_document_change() owner to postgres;
revoke all on function public.audit_worker_document_change() from public;
create trigger worker_documents_audit_after_write after insert or update on public.worker_documents
  for each row execute function public.audit_worker_document_change();

alter table public.worker_employment_records enable row level security;
alter table public.worker_employment_audit_log enable row level security;
alter table public.worker_documents enable row level security;
alter table public.worker_document_audit_log enable row level security;

drop policy if exists employment_records_read on public.worker_employment_records;
drop policy if exists employment_records_insert on public.worker_employment_records;
create policy employment_records_read on public.worker_employment_records for select using (
  public.is_organization_owner(organization_id)
  or public.has_worker_capability(organization_id, 'labor_records_manage')
  or public.is_active_worker_owner(worker_id)
);
create policy employment_records_insert on public.worker_employment_records for insert with check (
  (public.is_organization_owner(organization_id) or public.has_worker_capability(organization_id, 'labor_records_manage'))
  and created_by = auth.uid()
);

drop policy if exists employment_audit_read on public.worker_employment_audit_log;
create policy employment_audit_read on public.worker_employment_audit_log for select using (
  public.is_organization_owner(organization_id)
  or public.has_worker_capability(organization_id, 'labor_records_manage')
);

drop policy if exists worker_documents_read on public.worker_documents;
create policy worker_documents_read on public.worker_documents for select using (
  public.is_organization_owner(organization_id)
  or (category <> 'payslip' and public.has_worker_capability(organization_id, 'labor_documents_manage'))
  or (category = 'payslip' and public.has_worker_capability(organization_id, 'payroll_documents_read'))
  or (status = 'published' and public.is_active_worker_owner(worker_id))
);
drop policy if exists worker_documents_insert on public.worker_documents;
create policy worker_documents_insert on public.worker_documents for insert with check (
  (public.is_organization_owner(organization_id) or (category <> 'payslip' and public.has_worker_capability(organization_id, 'labor_documents_manage'))
   or (category = 'payslip' and public.has_worker_capability(organization_id, 'payroll_documents_manage')))
  and created_by = auth.uid()
);
drop policy if exists worker_documents_update on public.worker_documents;
create policy worker_documents_update on public.worker_documents for update using (
  public.is_organization_owner(organization_id)
  or (category <> 'payslip' and public.has_worker_capability(organization_id, 'labor_documents_manage'))
  or (category = 'payslip' and public.has_worker_capability(organization_id, 'payroll_documents_manage'))
) with check (organization_id = (select d.organization_id from public.worker_documents d where d.id = id));

drop policy if exists worker_document_audit_read on public.worker_document_audit_log;
create policy worker_document_audit_read on public.worker_document_audit_log for select using (
  public.is_organization_owner(organization_id)
  or public.has_worker_capability(organization_id, 'labor_documents_manage')
  or (operation = 'downloaded' and public.is_active_worker_owner(worker_id))
);

revoke all on public.organization_member_capabilities,
  public.worker_employment_records, public.worker_employment_audit_log,
  public.worker_documents, public.worker_document_audit_log from anon, authenticated;
grant select, insert, update, delete on public.organization_member_capabilities to authenticated;
grant select, insert on public.worker_employment_records to authenticated;
grant select on public.worker_employment_audit_log to authenticated;
grant select, insert, update on public.worker_documents to authenticated;
grant select on public.worker_document_audit_log to authenticated;

create or replace function public.audit_worker_employment_record()
returns trigger language plpgsql security definer set search_path = public, auth as $$
begin
  insert into public.worker_employment_audit_log (organization_id, worker_id, employment_record_id, actor_id, action, reason)
  values (new.organization_id, new.worker_id, new.id, auth.uid(), 'created', new.change_reason);
  return new;
end;
$$;
alter function public.audit_worker_employment_record() owner to postgres;
revoke all on function public.audit_worker_employment_record() from public;
create trigger worker_employment_audit_after_insert after insert on public.worker_employment_records
  for each row execute function public.audit_worker_employment_record();

comment on table public.worker_documents is 'Metadatos de documentos laborales; el contenido debe vivir en un bucket Storage privado y las URLs firmadas no se almacenan.';
comment on table public.worker_document_audit_log is 'Auditoria append-only de operaciones documentales; nunca incluye URLs firmadas, secretos ni contenido.';
