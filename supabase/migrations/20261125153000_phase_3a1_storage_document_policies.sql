-- Fase 3A.1: políticas Storage para documentos laborales privados.
-- No concede permisos de tabla adicionales ni hace públicos los objetos.

insert into storage.buckets (id, name, public)
values ('labor-documents', 'labor-documents', false)
on conflict (id) do update set public = false;

drop policy if exists labor_documents_objects_select on storage.objects;
create policy labor_documents_objects_select
on storage.objects for select
using (
  bucket_id = 'labor-documents'
  and exists (
    select 1
    from public.worker_documents d
    where d.storage_path = name
      and (
        (
          d.category <> 'payslip'
          and (
            public.is_organization_owner(d.organization_id)
            or public.has_worker_capability(d.organization_id, 'labor_documents_manage')
          )
        )
        or (
          d.category = 'payslip'
          and (
            public.is_organization_owner(d.organization_id)
            or public.has_worker_capability(d.organization_id, 'payroll_documents_read')
          )
        )
        or (
          d.status = 'published'
          and public.is_active_worker_owner(d.worker_id)
        )
      )
  )
);

drop policy if exists labor_documents_objects_insert on storage.objects;
create policy labor_documents_objects_insert
on storage.objects for insert
with check (
  bucket_id = 'labor-documents'
  and exists (
    select 1
    from public.worker_documents d
    where d.storage_path = name
      and (
        (
          d.category <> 'payslip'
          and (
            public.is_organization_owner(d.organization_id)
            or public.has_worker_capability(d.organization_id, 'labor_documents_manage')
          )
        )
        or (
          d.category = 'payslip'
          and (
            public.is_organization_owner(d.organization_id)
            or public.has_worker_capability(d.organization_id, 'payroll_documents_manage')
          )
        )
      )
  )
);

drop policy if exists labor_documents_objects_update on storage.objects;
create policy labor_documents_objects_update
on storage.objects for update
using (
  bucket_id = 'labor-documents'
  and exists (
    select 1
    from public.worker_documents d
    where d.storage_path = name
      and (
        (
          d.category <> 'payslip'
          and (
            public.is_organization_owner(d.organization_id)
            or public.has_worker_capability(d.organization_id, 'labor_documents_manage')
          )
        )
        or (
          d.category = 'payslip'
          and (
            public.is_organization_owner(d.organization_id)
            or public.has_worker_capability(d.organization_id, 'payroll_documents_manage')
          )
        )
      )
  )
)
with check (bucket_id = 'labor-documents');

\n