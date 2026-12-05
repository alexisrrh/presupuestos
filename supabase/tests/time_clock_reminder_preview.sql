-- Ejecutar solo con las semillas sintéticas; no produce correos ni fichajes.
begin;
update public.workers set email=null where id='aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1';
insert into public.work_session_correction_requests(organization_id,worker_id,requester_id,kind,proposed_clock_in_at,proposed_clock_out_at,reason)
values('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa','aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2','33333333-3333-3333-3333-333333333333',
 'full_day_forgotten','2026-01-07T08:00:00+01','2026-01-07T17:00:00+01','Solicitud sintética');

set local role authenticated;
select set_config('request.jwt.claim.sub','11111111-1111-1111-1111-111111111111',true);
do $$
declare
  org constant uuid := 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa';
  row record;
begin
  select * into row from public.get_time_clock_reminder_preview(org,'2026-01-05','2026-01-11')
    where worker_id='aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2';
  if not found or row.email_status <> 'valid' or row.missing_dates <> array['2026-01-05'::date,'2026-01-06'::date] then
    raise exception 'Se esperaban dos días planificados y no el día con corrección pendiente';
  end if;
  select * into row from public.get_time_clock_reminder_preview(org,'2026-01-05','2026-01-11')
    where worker_id='aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1';
  if not found or row.email_status <> 'missing' or row.email is not null or row.unknown_days < 1 or cardinality(row.missing_dates) <> 0 then
    raise exception 'Sin correo o calendario se debe orientar a Administración, no inferir ausencia';
  end if;
  begin
    perform public.get_time_clock_reminder_preview(org,(now() at time zone 'Europe/Madrid')::date,(now() at time zone 'Europe/Madrid')::date);
    raise exception 'El periodo no debe incluir hoy';
  exception when invalid_parameter_value then null;
  end;
end $$;
select set_config('request.jwt.claim.sub','33333333-3333-3333-3333-333333333333',true);
do $$ begin
  begin
    perform public.get_time_clock_reminder_preview('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa','2026-01-05','2026-01-11');
    raise exception 'Un trabajador no debe ver los contactos del equipo';
  exception when insufficient_privilege then null;
  end;
end $$;
rollback;
