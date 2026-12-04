begin;

-- Monthly drafts reference workers; clear only the fictitious E2E drafts before
-- replacing their dedicated workers so repeated runs remain idempotent.
delete from public.monthly_control_audit_log
 where organization_id in ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa','bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb');
delete from public.monthly_control_drafts
 where organization_id in ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa','bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb');

delete from public.work_document_audit_log
 where organization_id in ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa','bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb');
delete from public.work_documents
 where organization_id in ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa','bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb');
delete from public.work_audit_log
 where organization_id in ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa','bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb');
delete from public.works
 where organization_id in ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa','bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb');
delete from public.organization_member_capabilities
 where capability in ('work_documents_read','work_documents_manage','work_financial_documents_read')
   and organization_id in ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa','bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb');

-- Auth fixtures are administrative setup only. Application assertions use the
-- authenticated sessions issued by GoTrue, never this postgres connection.
set local session_replication_role = replica;

insert into auth.users (
  instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
  raw_app_meta_data, raw_user_meta_data, created_at, updated_at
)
values
  ('00000000-0000-0000-0000-000000000000', '11111111-1111-1111-1111-111111111111', 'authenticated', 'authenticated', 'owner.e2e@example.test', crypt('E2e-Owner-Password-2026!', gen_salt('bf')), now(), '{"provider":"email","providers":["email"]}', '{"full_name":"Owner E2E"}', now(), now()),
  ('00000000-0000-0000-0000-000000000000', '22222222-2222-2222-2222-222222222222', 'authenticated', 'authenticated', 'admin.e2e@example.test', crypt('E2e-Admin-Password-2026!', gen_salt('bf')), now(), '{"provider":"email","providers":["email"]}', '{"full_name":"Admin E2E"}', now(), now()),
  ('00000000-0000-0000-0000-000000000000', '33333333-3333-3333-3333-333333333333', 'authenticated', 'authenticated', 'employee.e2e@example.test', crypt('E2e-Employee-Password-2026!', gen_salt('bf')), now(), '{"provider":"email","providers":["email"]}', '{"full_name":"Employee E2E"}', now(), now()),
  ('00000000-0000-0000-0000-000000000000', '44444444-4444-4444-4444-444444444444', 'authenticated', 'authenticated', 'owner-b.e2e@example.test', crypt('E2e-Owner-B-Password-2026!', gen_salt('bf')), now(), '{"provider":"email","providers":["email"]}', '{"full_name":"Owner B E2E"}', now(), now()),
  ('00000000-0000-0000-0000-000000000000', '55555555-5555-5555-5555-555555555555', 'authenticated', 'authenticated', 'payroll.e2e@example.test', crypt('E2e-Payroll-Password-2026!', gen_salt('bf')), now(), '{"provider":"email","providers":["email"]}', '{"full_name":"Payroll E2E"}', now(), now())
on conflict (id) do update
set email = excluded.email,
    encrypted_password = excluded.encrypted_password,
    email_confirmed_at = excluded.email_confirmed_at,
    raw_app_meta_data = excluded.raw_app_meta_data,
    raw_user_meta_data = excluded.raw_user_meta_data,
    confirmation_token = '',
    recovery_token = '',
    email_change_token_current = '',
    email_change_token_new = '',
    email_change = '',
    phone_change_token = '',
    phone_change = '',
    reauthentication_token = '',
    updated_at = now();

insert into auth.identities (provider_id, user_id, identity_data, provider, created_at, updated_at)
values
  ('owner.e2e@example.test', '11111111-1111-1111-1111-111111111111', '{"sub":"11111111-1111-1111-1111-111111111111","email":"owner.e2e@example.test"}', 'email', now(), now()),
  ('admin.e2e@example.test', '22222222-2222-2222-2222-222222222222', '{"sub":"22222222-2222-2222-2222-222222222222","email":"admin.e2e@example.test"}', 'email', now(), now()),
  ('employee.e2e@example.test', '33333333-3333-3333-3333-333333333333', '{"sub":"33333333-3333-3333-3333-333333333333","email":"employee.e2e@example.test"}', 'email', now(), now()),
  ('owner-b.e2e@example.test', '44444444-4444-4444-4444-444444444444', '{"sub":"44444444-4444-4444-4444-444444444444","email":"owner-b.e2e@example.test"}', 'email', now(), now()),
  ('payroll.e2e@example.test', '55555555-5555-5555-5555-555555555555', '{"sub":"55555555-5555-5555-5555-555555555555","email":"payroll.e2e@example.test"}', 'email', now(), now())
on conflict (provider, provider_id) do update
set user_id = excluded.user_id,
    identity_data = excluded.identity_data,
    updated_at = now();

set local session_replication_role = origin;

update auth.users
set confirmation_token = '',
    recovery_token = '',
    email_change_token_new = '',
    email_change = '',
    phone_change = '',
    phone_change_token = '',
    email_change_token_current = '',
    reauthentication_token = ''
where id in (
  '11111111-1111-1111-1111-111111111111',
  '22222222-2222-2222-2222-222222222222',
  '33333333-3333-3333-3333-333333333333',
  '44444444-4444-4444-4444-444444444444'
);

-- Reset the dedicated onboarding account from previous local runs only.
-- Reset only the fictitious employee fixture used by worker E2E tests so
-- repeated and isolated runs never inherit an open session.
delete from public.work_session_audit_log
where worker_id in (select id from public.workers where employee_code = 'E2E-EMP');
delete from public.work_sessions
where worker_id in (select id from public.workers where employee_code = 'E2E-EMP');
update public.workers set user_id = null
where employee_code in ('E2E-BASE', 'E2E-UI-001');
delete from public.worker_access_provisions
where worker_id in (select id from public.workers where employee_code in ('E2E-BASE', 'E2E-ACCESS-001', 'E2E-UI-001'));
delete from public.worker_identity_audit_log
where worker_id in (select id from public.workers where employee_code in ('E2E-BASE', 'E2E-ACCESS-001', 'E2E-UI-001'));
delete from public.worker_audit_log
where worker_id in (select id from public.workers where employee_code in ('E2E-BASE', 'E2E-ACCESS-001', 'E2E-UI-001'));
delete from public.work_session_audit_log
where worker_id in (select id from public.workers where employee_code in ('E2E-BASE', 'E2E-ACCESS-001', 'E2E-UI-001'));
delete from public.work_sessions
where worker_id in (select id from public.workers where employee_code in ('E2E-BASE', 'E2E-ACCESS-001', 'E2E-UI-001'));
delete from public.work_session_audit_log
where worker_id = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa3';
delete from public.work_sessions
where worker_id = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa3';
delete from auth.users where email = '00000000t@workers.e2e.invalid';
delete from auth.users where email = '00000008x@workers.e2e.invalid';
delete from auth.users where email = '00000008p@workers.e2e.invalid';
delete from auth.users where email = '00000009d@workers.e2e.invalid';
-- Keep any archived result from a previous onboarding run for auditability,
-- but move its unique identifiers aside so the next fictitious run can create
-- the same deterministic fixture without deleting history.
update public.workers
set employee_code = 'E2E-ACCESS-OLD-' || left(id::text, 8),
    document_normalized = 'OLD-ACCESS-' || left(id::text, 8),
    first_name = 'Histórico',
    last_name = 'Acceso'
where employee_code = 'E2E-ACCESS-001' or employee_code like 'E2E-ACCESS-OLD-%';
delete from public.workers where employee_code = 'E2E-ACCESS-001';

update public.workers
set employee_code = 'E2E-UI-OLD-' || left(id::text, 8),
    document_normalized = 'OLD-UI-' || left(id::text, 8),
    first_name = 'Histórico',
    last_name = 'Trabajador'
where organization_id = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa'
  and (employee_code = 'E2E-UI-001' or employee_code like 'E2E-UI-OLD-%');
delete from public.workers
where organization_id = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa'
  and employee_code = 'E2E-UI-001';

delete from public.worker_audit_log
where worker_id in (
  'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1',
  'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2',
  'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbb1'
);

delete from public.work_session_correction_request_audit_log
where worker_id in ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2', 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbb1');
delete from public.work_session_correction_requests
where worker_id in ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2', 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbb1');
delete from public.work_session_audit_log
where worker_id in ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2', 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbb1');
delete from public.work_sessions
where worker_id in ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2', 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbb1');

insert into public.profiles (id, full_name)
values
  ('11111111-1111-1111-1111-111111111111', 'Owner E2E'),
  ('22222222-2222-2222-2222-222222222222', 'Admin E2E'),
  ('33333333-3333-3333-3333-333333333333', 'Employee E2E'),
  ('44444444-4444-4444-4444-444444444444', 'Owner B E2E'),
  ('55555555-5555-5555-5555-555555555555', 'Payroll E2E')
on conflict (id) do update set full_name = excluded.full_name;

insert into public.organizations (id, name, created_by)
values
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'PRITECA E2E A', '11111111-1111-1111-1111-111111111111'),
  ('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb', 'PRITECA E2E B', '44444444-4444-4444-4444-444444444444')
on conflict (id) do update set name = excluded.name;

insert into public.tenders (id, organization_id, internal_identifier, title, status, created_by)
values
 ('eeeeeeee-eeee-eeee-eeee-eeeeeeeeeee1', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'LIC-OBR-E2E', 'Licitación adjudicada E2E', 'awarded', '11111111-1111-1111-1111-111111111111'),
 ('eeeeeeee-eeee-eeee-eeee-eeeeeeeeeee2', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'LIC-DOC-OBR-E2E', 'Licitación documental adjudicada E2E', 'awarded', '11111111-1111-1111-1111-111111111111')
on conflict (id) do update set internal_identifier = excluded.internal_identifier, status = excluded.status, title = excluded.title;

insert into public.organization_members (organization_id, user_id, role, is_active)
values
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', '11111111-1111-1111-1111-111111111111', 'owner', true),
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', '22222222-2222-2222-2222-222222222222', 'admin', true),
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', '33333333-3333-3333-3333-333333333333', 'employee', true),
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', '55555555-5555-5555-5555-555555555555', 'admin', true),
  ('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb', '44444444-4444-4444-4444-444444444444', 'owner', true)
on conflict (organization_id, user_id) do update
set role = excluded.role, is_active = excluded.is_active;

insert into public.organization_member_capabilities (organization_id, user_id, capability, granted_by)
values ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', '55555555-5555-5555-5555-555555555555', 'payroll_documents_manage', '11111111-1111-1111-1111-111111111111')
on conflict (organization_id, user_id, capability) do update set granted_by = excluded.granted_by, granted_at = now();

insert into public.organization_member_capabilities (organization_id, user_id, capability, granted_by)
values ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', '22222222-2222-2222-2222-222222222222', 'labor_records_manage', '11111111-1111-1111-1111-111111111111')
on conflict (organization_id, user_id, capability) do update set granted_by = excluded.granted_by, granted_at = now();

insert into public.organization_member_capabilities (organization_id, user_id, capability, granted_by)
values ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', '22222222-2222-2222-2222-222222222222', 'works_manage', '11111111-1111-1111-1111-111111111111')
on conflict (organization_id, user_id, capability) do update set granted_by = excluded.granted_by, granted_at = now();

insert into public.organization_member_capabilities (organization_id, user_id, capability, granted_by)
values ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', '22222222-2222-2222-2222-222222222222', 'work_documents_manage', '11111111-1111-1111-1111-111111111111')
on conflict (organization_id, user_id, capability) do update set granted_by = excluded.granted_by, granted_at = now();

insert into public.organization_member_capabilities (organization_id, user_id, capability, granted_by)
values ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', '55555555-5555-5555-5555-555555555555', 'work_financial_documents_read', '11111111-1111-1111-1111-111111111111')
on conflict (organization_id, user_id, capability) do update set granted_by = excluded.granted_by, granted_at = now();

insert into public.workers (
  id, organization_id, user_id, employee_code, document_type, document_normalized,
  first_name, last_name, email, phone, position, status, archived_at, archived_reason, archived_previous_status
)
values
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', null, 'E2E-BASE', 'DNI', '00000000T', 'Base', 'Trabajador', 'base.worker@example.test', '600000001', 'Puesto base E2E', 'active', null, null, null),
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', '33333333-3333-3333-3333-333333333333', 'E2E-EMP', 'DNI', '00000001R', 'Empleado', 'E2E', 'employee.e2e@example.test', '600000002', null, 'active', null, null, null),
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa3', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', '11111111-1111-1111-1111-111111111111', 'E2E-OWNER', 'DNI', '00000002W', 'Owner', 'Trabajador', 'owner.e2e@example.test', '600000004', 'Propietario E2E', 'active', null, null, null),
  ('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbb1', 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb', '44444444-4444-4444-4444-444444444444', 'E2E-B', 'DNI', '00000006A', 'Externo', 'E2E', 'external.worker@example.test', '600000003', null, 'active', null, null, null)
on conflict (id) do update
set employee_code = excluded.employee_code,
    document_type = excluded.document_type,
    document_normalized = excluded.document_normalized,
    first_name = excluded.first_name,
    last_name = excluded.last_name,
    email = excluded.email,
    phone = excluded.phone,
    position = excluded.position,
    user_id = excluded.user_id,
    status = excluded.status,
    archived_at = excluded.archived_at,
    archived_reason = excluded.archived_reason,
    archived_previous_status = excluded.archived_previous_status;

commit;
