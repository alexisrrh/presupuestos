-- DOC-OBR-1B: separación efectiva de documentos económicos.
-- No habilita Storage, subidas, descargas ni URLs firmadas.

alter table public.work_document_audit_log
  add column if not exists document_type text not null default 'other';

create or replace function public.work_document_is_financial(target_type text)
returns boolean language sql immutable as $$
  select target_type in ('billing','certification');
$$;

create or replace function public.work_document_can_read(target_organization_id uuid, target_type text)
returns boolean language sql stable security definer set search_path = public, auth, pg_temp as $$
  select auth.uid() is not null and (
    public.is_organization_owner(target_organization_id)
    or (
      public.work_document_is_financial(target_type)
      and public.has_worker_capability(target_organization_id, 'work_financial_documents_read')
    )
    or (
      not public.work_document_is_financial(target_type)
      and (public.has_worker_capability(target_organization_id, 'work_documents_manage')
        or public.has_worker_capability(target_organization_id, 'work_documents_read'))
    )
  );
$$;
alter function public.work_document_can_read(uuid,text) owner to postgres;
revoke all on function public.work_document_can_read(uuid,text) from public, anon;
grant execute on function public.work_document_can_read(uuid,text) to authenticated;
revoke all on function public.work_document_can_read(uuid) from public, anon, authenticated;
revoke all on function public.work_document_can_manage(uuid) from public, anon, authenticated;

create or replace function public.work_document_can_manage(target_organization_id uuid, target_type text)
returns boolean language sql stable security definer set search_path = public, auth, pg_temp as $$
  select auth.uid() is not null and (
    public.is_organization_owner(target_organization_id)
    or (
      public.has_worker_capability(target_organization_id, 'work_documents_manage')
      and (
        not public.work_document_is_financial(target_type)
        or public.has_worker_capability(target_organization_id, 'work_financial_documents_read')
      )
    )
  );
$$;
alter function public.work_document_can_manage(uuid,text) owner to postgres;
revoke all on function public.work_document_can_manage(uuid,text) from public, anon;
grant execute on function public.work_document_can_manage(uuid,text) to authenticated;

drop policy if exists work_documents_read on public.work_documents;
create policy work_documents_read on public.work_documents for select to authenticated
  using (public.work_document_can_read(organization_id, document_type));
drop policy if exists work_document_audit_read on public.work_document_audit_log;
create policy work_document_audit_read on public.work_document_audit_log for select to authenticated
  using (public.work_document_can_read(organization_id, document_type));

create or replace function public.create_work_document(payload jsonb)
returns jsonb language plpgsql security definer set search_path = public, auth, pg_temp as $$
declare v_org uuid := nullif(payload->>'organization_id','')::uuid;
  v_work uuid := nullif(payload->>'work_id','')::uuid;
  v_type text := payload->>'document_type'; v_row public.work_documents;
begin
  if not public.work_document_can_manage(v_org, v_type) then raise exception using errcode='42501', message='No autorizado'; end if;
  if not exists (select 1 from public.works where id=v_work and organization_id=v_org) then
    raise exception using errcode='42501', message='La obra no pertenece a la organización';
  end if;
  if nullif(payload->>'title','') is null then raise exception using errcode='22023', message='El título es obligatorio'; end if;
  insert into public.work_documents (organization_id,work_id,document_type,title,original_name,mime_type,byte_size,storage_path,created_by)
  values (v_org,v_work,v_type,payload->>'title',nullif(payload->>'original_name',''),nullif(payload->>'mime_type',''),nullif(payload->>'byte_size','')::bigint,nullif(payload->>'storage_path',''),auth.uid())
  returning * into v_row;
  insert into public.work_document_audit_log(organization_id,work_id,document_id,document_version_id,document_type,actor_id,operation,result)
  values(v_org,v_work,v_row.document_id,v_row.id,v_row.document_type,auth.uid(),'created','allowed');
  return to_jsonb(v_row);
end;
$$;

create or replace function public.create_work_document_version(p_document_id uuid, payload jsonb, p_expected_version integer)
returns jsonb language plpgsql security definer set search_path = public, auth, pg_temp as $$
declare v_old public.work_documents; v_row public.work_documents; v_type text;
begin
  select * into v_old from public.work_documents where document_id=p_document_id order by version desc limit 1 for update;
  if not found then raise exception using errcode='42501', message='Documento no encontrado'; end if;
  v_type := coalesce(payload->>'document_type',v_old.document_type);
  if not public.work_document_can_manage(v_old.organization_id, v_type) then raise exception using errcode='42501', message='No autorizado'; end if;
  if v_old.version <> p_expected_version then raise sqlstate 'PT409' using message='El documento ha cambiado. Actualiza los datos'; end if;
  insert into public.work_documents (document_id,organization_id,work_id,document_type,title,version,status,original_name,mime_type,byte_size,storage_path,previous_version_id,created_by)
  values(v_old.document_id,v_old.organization_id,v_old.work_id,v_type,coalesce(nullif(payload->>'title',''),v_old.title),v_old.version+1,coalesce(payload->>'status',v_old.status),coalesce(payload->>'original_name',v_old.original_name),coalesce(payload->>'mime_type',v_old.mime_type),coalesce(nullif(payload->>'byte_size','')::bigint,v_old.byte_size),coalesce(payload->>'storage_path',v_old.storage_path),v_old.id,auth.uid()) returning * into v_row;
  insert into public.work_document_audit_log(organization_id,work_id,document_id,document_version_id,document_type,actor_id,operation,result)
  values(v_row.organization_id,v_row.work_id,v_row.document_id,v_row.id,v_row.document_type,auth.uid(),'version_created','allowed');
  return to_jsonb(v_row);
end;
$$;

alter function public.create_work_document(jsonb) owner to postgres;
alter function public.create_work_document_version(uuid,jsonb,integer) owner to postgres;
revoke all on function public.create_work_document(jsonb), public.create_work_document_version(uuid,jsonb,integer) from public, anon;
grant execute on function public.create_work_document(jsonb), public.create_work_document_version(uuid,jsonb,integer) to authenticated;
