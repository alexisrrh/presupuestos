-- DOC-OBR-1A: núcleo de metadatos documentales por obra.
-- No crea buckets ni expone URLs firmadas; el binario queda fuera de esta subfase.

alter table public.organization_member_capabilities
  drop constraint if exists organization_member_capabilities_capability_check;
alter table public.organization_member_capabilities
  add constraint organization_member_capabilities_capability_check check (capability in (
    'labor_records_manage', 'labor_documents_manage', 'payroll_documents_read',
    'payroll_documents_manage', 'tenders_manage', 'works_manage',
    'work_documents_read', 'work_documents_manage', 'work_financial_documents_read'
  ));

do $$ begin
  if not exists (select 1 from pg_constraint where conname='works_id_organization_unique') then
    alter table public.works add constraint works_id_organization_unique unique (id, organization_id);
  end if;
end $$;

create table if not exists public.work_documents (
  id uuid primary key default gen_random_uuid(),
  document_id uuid not null default gen_random_uuid(),
  organization_id uuid not null references public.organizations(id) on delete restrict,
  work_id uuid not null,
  document_type text not null check (document_type in (
    'contract_award', 'technical_project', 'plan', 'safety_health', 'cae',
    'workplace_opening', 'prevention', 'authorization', 'certificate',
    'minutes', 'certification', 'billing', 'other'
  )),
  title text not null check (length(btrim(title)) between 1 and 200),
  version integer not null default 1 check (version > 0),
  status text not null default 'draft' check (status in ('draft','published','archived')),
  original_name text,
  mime_type text,
  byte_size bigint check (byte_size is null or byte_size >= 0),
  storage_path text,
  previous_version_id uuid references public.work_documents(id) on delete restrict,
  created_by uuid not null references auth.users(id),
  created_at timestamptz not null default now(),
  revision integer not null default 1 check (revision > 0),
  constraint work_documents_work_org_fk foreign key (work_id, organization_id)
    references public.works(id, organization_id) on delete restrict,
  constraint work_documents_storage_path_check check (
    storage_path is null or (
      storage_path !~ '(^/|\.\.|://)' and
      storage_path like organization_id::text || '/' || work_id::text || '/%'
    )
  ),
  unique (document_id, version)
);

create index if not exists work_documents_work_idx
  on public.work_documents(organization_id, work_id, document_type, status);

create table if not exists public.work_document_audit_log (
  id bigint generated always as identity primary key,
  organization_id uuid not null references public.organizations(id) on delete restrict,
  work_id uuid not null,
  document_id uuid not null,
  document_version_id uuid not null references public.work_documents(id) on delete restrict,
  actor_id uuid references auth.users(id) on delete set null,
  operation text not null check (operation in ('created','version_created','status_changed','archived')),
  result text not null check (result in ('allowed','denied')),
  reason text,
  occurred_at timestamptz not null default now(),
  constraint work_document_audit_work_org_fk foreign key (work_id, organization_id)
    references public.works(id, organization_id) on delete restrict
);

alter table public.work_documents enable row level security;
alter table public.work_document_audit_log enable row level security;
alter table public.work_documents force row level security;
alter table public.work_document_audit_log force row level security;

create or replace function public.work_document_can_manage(target_organization_id uuid)
returns boolean language sql stable security definer set search_path = public, auth, pg_temp as $$
  select auth.uid() is not null and (
    public.is_organization_owner(target_organization_id)
    or public.has_worker_capability(target_organization_id, 'work_documents_manage')
  );
$$;
alter function public.work_document_can_manage(uuid) owner to postgres;
revoke all on function public.work_document_can_manage(uuid) from public, anon;
grant execute on function public.work_document_can_manage(uuid) to authenticated;

create or replace function public.work_document_can_read(target_organization_id uuid)
returns boolean language sql stable security definer set search_path = public, auth, pg_temp as $$
  select auth.uid() is not null and (
    public.is_organization_owner(target_organization_id)
    or public.has_worker_capability(target_organization_id, 'work_documents_manage')
    or public.has_worker_capability(target_organization_id, 'work_documents_read')
  );
$$;
alter function public.work_document_can_read(uuid) owner to postgres;
revoke all on function public.work_document_can_read(uuid) from public, anon;
grant execute on function public.work_document_can_read(uuid) to authenticated;

drop policy if exists work_documents_read on public.work_documents;
create policy work_documents_read on public.work_documents for select to authenticated
  using (public.work_document_can_read(organization_id));
drop policy if exists work_document_audit_read on public.work_document_audit_log;
create policy work_document_audit_read on public.work_document_audit_log for select to authenticated
  using (public.work_document_can_read(organization_id));

revoke all on public.work_documents, public.work_document_audit_log from public, anon, authenticated;
grant select on public.work_documents, public.work_document_audit_log to authenticated;

create or replace function public.create_work_document(payload jsonb)
returns jsonb language plpgsql security definer set search_path = public, auth, pg_temp as $$
declare v_org uuid := nullif(payload->>'organization_id','')::uuid;
  v_work uuid := nullif(payload->>'work_id','')::uuid; v_row public.work_documents;
begin
  if not public.work_document_can_manage(v_org) then raise exception using errcode='42501', message='No autorizado'; end if;
  if not exists (select 1 from public.works where id=v_work and organization_id=v_org) then
    raise exception using errcode='42501', message='La obra no pertenece a la organización';
  end if;
  if nullif(payload->>'title','') is null then raise exception using errcode='22023', message='El título es obligatorio'; end if;
  insert into public.work_documents (organization_id,work_id,document_type,title,original_name,mime_type,byte_size,storage_path,created_by)
  values (v_org,v_work,payload->>'document_type',payload->>'title',nullif(payload->>'original_name',''),nullif(payload->>'mime_type',''),nullif(payload->>'byte_size','')::bigint,nullif(payload->>'storage_path',''),auth.uid())
  returning * into v_row;
  insert into public.work_document_audit_log(organization_id,work_id,document_id,document_version_id,actor_id,operation,result)
  values(v_org,v_work,v_row.document_id,v_row.id,auth.uid(),'created','allowed');
  return to_jsonb(v_row);
end;
$$;

create or replace function public.create_work_document_version(p_document_id uuid, payload jsonb, p_expected_version integer)
returns jsonb language plpgsql security definer set search_path = public, auth, pg_temp as $$
declare v_old public.work_documents; v_row public.work_documents;
begin
  select * into v_old from public.work_documents where document_id=p_document_id order by version desc limit 1 for update;
  if not found or not public.work_document_can_manage(v_old.organization_id) then raise exception using errcode='42501', message='No autorizado'; end if;
  if v_old.version <> p_expected_version then raise sqlstate 'PT409' using message='El documento ha cambiado. Actualiza los datos'; end if;
  insert into public.work_documents (document_id,organization_id,work_id,document_type,title,version,status,original_name,mime_type,byte_size,storage_path,previous_version_id,created_by)
  values(v_old.document_id,v_old.organization_id,v_old.work_id,coalesce(payload->>'document_type',v_old.document_type),coalesce(nullif(payload->>'title',''),v_old.title),v_old.version+1,coalesce(payload->>'status',v_old.status),coalesce(payload->>'original_name',v_old.original_name),coalesce(payload->>'mime_type',v_old.mime_type),coalesce(nullif(payload->>'byte_size','')::bigint,v_old.byte_size),coalesce(payload->>'storage_path',v_old.storage_path),v_old.id,auth.uid()) returning * into v_row;
  insert into public.work_document_audit_log(organization_id,work_id,document_id,document_version_id,actor_id,operation,result)
  values(v_row.organization_id,v_row.work_id,v_row.document_id,v_row.id,auth.uid(),'version_created','allowed');
  return to_jsonb(v_row);
end;
$$;

alter function public.create_work_document(jsonb) owner to postgres;
alter function public.create_work_document_version(uuid,jsonb,integer) owner to postgres;
revoke all on function public.create_work_document(jsonb), public.create_work_document_version(uuid,jsonb,integer) from public, anon;
grant execute on function public.create_work_document(jsonb), public.create_work_document_version(uuid,jsonb,integer) to authenticated;

comment on table public.work_documents is 'Metadatos versionados de documentos por obra; DOC-OBR-1A no crea ni expone Storage.';
comment on table public.work_document_audit_log is 'Auditoría append-only de metadatos documentales de obras; sin secretos ni URLs firmadas.';
