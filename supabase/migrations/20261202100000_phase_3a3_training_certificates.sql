-- Formación y certificados: extensión segura del expediente laboral existente.
alter table public.worker_documents
  add column if not exists course_name text,
  add column if not exists training_provider text,
  add column if not exists completed_on date,
  add column if not exists duration_hours numeric(8,2),
  add column if not exists expires_on date,
  add column if not exists certificate_status text not null default 'pending_review',
  add column if not exists review_reason text;

alter table public.worker_documents
  drop constraint if exists worker_documents_certificate_status_check;
alter table public.worker_documents
  add constraint worker_documents_certificate_status_check
  check (certificate_status in ('pending_review','validated','needs_correction'));
alter table public.worker_documents
  drop constraint if exists worker_documents_training_dates_check;
alter table public.worker_documents
  add constraint worker_documents_training_dates_check
  check (expires_on is null or completed_on is null or expires_on >= completed_on);
alter table public.worker_documents
  drop constraint if exists worker_documents_duration_check;
alter table public.worker_documents
  add constraint worker_documents_duration_check
  check (duration_hours is null or duration_hours >= 0);

create index if not exists worker_documents_certificate_status_idx
  on public.worker_documents(worker_id, certificate_status)
  where category = 'certificate';

drop policy if exists worker_documents_read on public.worker_documents;
create policy worker_documents_read on public.worker_documents for select using (
  public.is_organization_owner(organization_id)
  or (category <> 'payslip' and public.has_worker_capability(organization_id, 'labor_documents_manage'))
  or (category = 'payslip' and public.has_worker_capability(organization_id, 'payroll_documents_read'))
  or (status = 'published' and public.is_active_worker_owner(worker_id))
  or (category = 'certificate' and status <> 'archived' and public.is_active_worker_owner(worker_id))
);

drop policy if exists worker_documents_insert on public.worker_documents;
create policy worker_documents_insert on public.worker_documents for insert with check (
  (
    public.is_organization_owner(organization_id)
    or (category <> 'payslip' and public.has_worker_capability(organization_id, 'labor_documents_manage'))
    or (category = 'payslip' and public.has_worker_capability(organization_id, 'payroll_documents_manage'))
    or (category = 'certificate' and public.is_active_worker_owner(worker_id) and created_by = (select auth.uid()))
  )
  and created_by = (select auth.uid())
);

drop policy if exists worker_documents_update on public.worker_documents;
create policy worker_documents_update on public.worker_documents for update using (
  public.is_organization_owner(organization_id)
  or (category <> 'payslip' and public.has_worker_capability(organization_id, 'labor_documents_manage'))
  or (category = 'payslip' and public.has_worker_capability(organization_id, 'payroll_documents_manage'))
) with check (
  organization_id = (select d.organization_id from public.worker_documents d where d.id = worker_documents.id)
);

drop policy if exists labor_documents_objects_select on storage.objects;
create policy labor_documents_objects_select on storage.objects for select using (
  bucket_id = 'labor-documents' and exists (
    select 1 from public.worker_documents d where d.storage_path = name and (
      (d.category <> 'payslip' and (public.is_organization_owner(d.organization_id) or public.has_worker_capability(d.organization_id, 'labor_documents_manage')))
      or (d.category = 'payslip' and (public.is_organization_owner(d.organization_id) or public.has_worker_capability(d.organization_id, 'payroll_documents_read')))
      or (d.status = 'published' and public.is_active_worker_owner(d.worker_id))
      or (d.category = 'certificate' and d.status <> 'archived' and public.is_active_worker_owner(d.worker_id))
    )
  )
);

drop policy if exists labor_documents_objects_insert on storage.objects;
create policy labor_documents_objects_insert on storage.objects for insert with check (
  bucket_id = 'labor-documents' and exists (
    select 1 from public.worker_documents d where d.storage_path = name and (
      (d.category <> 'payslip' and (public.is_organization_owner(d.organization_id) or public.has_worker_capability(d.organization_id, 'labor_documents_manage')))
      or (d.category = 'payslip' and (public.is_organization_owner(d.organization_id) or public.has_worker_capability(d.organization_id, 'payroll_documents_manage')))
      or (d.category = 'certificate' and public.is_active_worker_owner(d.worker_id) and d.created_by = (select auth.uid()))
    )
  )
);
