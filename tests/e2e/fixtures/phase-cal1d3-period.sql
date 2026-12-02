-- Fixtures adicionales reproducibles para CAL-1D.3. Solo datos ficticios.
-- La prueba documental crea este nombre; limpiar solo su rastro ficticio
-- permite repetirla sin tocar documentos de otras suites u organizaciones.
delete from public.worker_document_audit_log
 where document_id in (
   select id from public.worker_documents
   where display_name = 'Contrato visual E2E'
 );
delete from public.worker_documents
 where display_name = 'Contrato visual E2E';

insert into public.absence_types
  (id, organization_id, code, name, consumes_balance, requires_attachment, is_active, created_by)
values
  ('ad100000-0000-0000-0000-000000000001',
   'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'forgotten', 'Fichaje olvidado',
   false, false, true, '11111111-1111-1111-1111-111111111111')
on conflict (id) do update set is_active = true;

begin;
set local role authenticated;
select set_config('request.jwt.claim.sub', '22222222-2222-2222-2222-222222222222', true);
select public.prepare_monthly_control(
  '2026-11-01'::date,
  'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1'::uuid
);
commit;
