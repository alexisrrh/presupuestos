-- Seed administrativo reproducible para la regresión integrada local.
-- Solo datos ficticios; no es una migración de producción.
begin;

insert into public.worker_documents
 (organization_id,worker_id,category,display_name,mime_type,byte_size,sha256,storage_path,status,created_by,published_at)
values
 ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa','aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2','contract','HTTP contrato ficticio.pdf','application/pdf',10,repeat('1',64),'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa/aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2/contract/http-contract.pdf','published','11111111-1111-1111-1111-111111111111',now()),
 ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa','aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2','payslip','HTTP nómina ficticia.pdf','application/pdf',10,repeat('2',64),'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa/aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2/payslip/http-payslip.pdf','published','11111111-1111-1111-1111-111111111111',now()),
 ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa','aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2','certificate','HTTP certificado ficticio.pdf','application/pdf',10,repeat('3',64),'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa/aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2/certificate/http-certificate.pdf','published','11111111-1111-1111-1111-111111111111',now())
on conflict (storage_path) do update set status='published', published_at=coalesce(public.worker_documents.published_at, now());

delete from public.work_session_correction_request_audit_log
 where request_id in (select id from public.work_session_correction_requests where worker_id in ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2','bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbb1'));
delete from public.work_session_correction_requests where worker_id in ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2','bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbb1');
delete from public.work_session_audit_log where work_session_id in (select id from public.work_sessions where worker_id in ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2','bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbb1'));
delete from public.work_sessions where worker_id in ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2','bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbb1');

insert into public.work_sessions
 (id,organization_id,worker_id,clock_in_at,clock_out_at,status,clock_in_actor_id,clock_out_actor_id)
values
 ('e2e20000-0000-0000-0000-000000000001','aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa','aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2','2026-11-20 08:00:00+01','2026-11-20 16:00:00+01','closed','33333333-3333-3333-3333-333333333333','33333333-3333-3333-3333-333333333333'),
 ('e2e20000-0000-0000-0000-000000000002','bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb','bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbb1','2026-11-20 08:30:00+01','2026-11-20 17:00:00+01','closed','44444444-4444-4444-4444-444444444444','44444444-4444-4444-4444-444444444444');

-- CM-2 necesita borradores reales para que el panel pueda mostrar las tarjetas.
-- Se prepara mediante la RPC aprobada, con la identidad ficticia del admin,
-- en lugar de insertar borradores directamente.
set local role authenticated;
select set_config('request.jwt.claim.sub','22222222-2222-2222-2222-222222222222', true);
select public.prepare_monthly_control(
  (date_trunc('month', now() at time zone 'Europe/Madrid'))::date,
  null
);

commit;
select 'phase-integrated-official-seed: OK' as result;
