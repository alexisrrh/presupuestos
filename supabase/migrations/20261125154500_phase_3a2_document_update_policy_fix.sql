-- Corrige la comprobación de organización al actualizar metadatos documentales.
-- La fila antigua se referencia explícitamente; no se aceptan cambios de organización.
drop policy if exists worker_documents_update on public.worker_documents;
create policy worker_documents_update on public.worker_documents
for update using (
  public.is_organization_owner(organization_id)
  or (category <> 'payslip' and public.has_worker_capability(organization_id, 'labor_documents_manage'))
  or (category = 'payslip' and public.has_worker_capability(organization_id, 'payroll_documents_manage'))
)
with check (
  organization_id = (
    select old_document.organization_id
    from public.worker_documents as old_document
    where old_document.id = worker_documents.id
  )
);
