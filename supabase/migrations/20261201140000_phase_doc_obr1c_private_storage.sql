-- DOC-OBR-1C: almacenamiento privado por obra y versión documental.
-- No crea interfaz ni automatiza conservación/eliminación.

-- Storage API v1.90.1 requires a numeric bucket limit at upload time. This is
-- a technical E2E/runtime ceiling, not a document-retention or business rule.
insert into storage.buckets (id, name, public, file_size_limit)
values ('work-documents', 'work-documents', false, 52428800)
on conflict (id) do update
set public = false,
    file_size_limit = 52428800;

create unique index if not exists work_documents_storage_path_unique
  on public.work_documents(storage_path)
  where storage_path is not null;

drop policy if exists work_documents_storage_select on storage.objects;
create policy work_documents_storage_select
on storage.objects for select to authenticated
using (
  bucket_id = 'work-documents'
  and exists (
    select 1
    from public.work_documents d
    where d.storage_path = storage.objects.name
      and d.status <> 'archived'
      and public.work_document_can_read(d.organization_id, d.document_type)
  )
);

drop policy if exists work_documents_storage_insert on storage.objects;
create policy work_documents_storage_insert
on storage.objects for insert to authenticated
with check (
  bucket_id = 'work-documents'
  and exists (
    select 1
    from public.work_documents d
    where d.storage_path = storage.objects.name
      and d.status <> 'archived'
      and public.work_document_can_manage(d.organization_id, d.document_type)
  )
);

-- No se conceden UPDATE/DELETE sobre objetos en esta subfase. Las versiones
-- nuevas se registran como filas nuevas en work_documents; el archivo físico
-- anterior permanece trazable hasta una política de conservación aprobada.
revoke insert, update, delete on storage.objects from anon, authenticated;
grant insert on storage.objects to authenticated;

comment on table storage.buckets is 'DOC-OBR-1C utiliza el bucket privado work-documents; no se habilitan rutas públicas.';
