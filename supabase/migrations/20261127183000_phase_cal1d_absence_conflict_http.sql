-- CAL-1D.1: expose only optimistic-concurrency conflicts as HTTP 409.
-- Direct SQL callers retain SQLSTATE 40001; PostgREST receives PT409 with
-- detail code 40001. Authentication, authorization and validation errors keep
-- their original SQLSTATE and HTTP treatment.

create or replace function public.resolve_absence_request(
  p_request_id uuid, p_expected_revision integer, p_decision text, p_reason text
) returns public.absence_requests
language plpgsql security definer set search_path = public, auth as $$
declare v_request public.absence_requests;
begin
  select * into v_request from public.absence_requests where id=p_request_id;
  if not found or not public.can_manage_labor_calendar(v_request.organization_id) then
    raise insufficient_privilege;
  end if;
  if public.is_active_worker_owner(v_request.worker_id) then
    raise exception 'No se permite autoaprobar una solicitud' using errcode='42501';
  end if;
  if p_decision not in ('approved','rejected') then
    raise exception 'Decisión no válida' using errcode='22023';
  end if;
  update public.absence_requests
     set status=p_decision, resolved_by=auth.uid(), resolved_at=now(),
         resolution_reason=trim(p_reason), revision=revision+1, updated_at=now()
   where id=p_request_id and status='pending' and revision=p_expected_revision
   returning * into v_request;
  if not found then
    raise exception 'Solicitud desfasada o no pendiente' using errcode='40001';
  end if;
  return v_request;
exception
  when sqlstate '40001' then
    if nullif(current_setting('request.path', true), '') is not null then
      raise sqlstate 'PT409'
        using message='La solicitud ha cambiado. Actualiza los datos antes de resolver.',
              detail='{"code":"40001"}';
    end if;
    raise;
end;
$$;
alter function public.resolve_absence_request(uuid,integer,text,text) owner to postgres;

create or replace function public.cancel_absence_request(
  p_request_id uuid, p_expected_revision integer, p_reason text
) returns public.absence_requests
language plpgsql security definer set search_path = public, auth as $$
declare v_request public.absence_requests;
begin
  select * into v_request from public.absence_requests where id=p_request_id;
  if not found or not (public.can_manage_labor_calendar(v_request.organization_id)
                       or public.is_active_worker_owner(v_request.worker_id)) then
    raise insufficient_privilege;
  end if;
  update public.absence_requests
     set status='cancelled', resolution_reason=trim(p_reason),
         revision=revision+1, updated_at=now()
   where id=p_request_id and status='pending' and revision=p_expected_revision
   returning * into v_request;
  if not found then
    raise exception 'Solicitud desfasada o no pendiente' using errcode='40001';
  end if;
  return v_request;
exception
  when sqlstate '40001' then
    if nullif(current_setting('request.path', true), '') is not null then
      raise sqlstate 'PT409'
        using message='La solicitud ha cambiado. Actualiza los datos antes de cancelar.',
              detail='{"code":"40001"}';
    end if;
    raise;
end;
$$;
alter function public.cancel_absence_request(uuid,integer,text) owner to postgres;

revoke all on function public.resolve_absence_request(uuid,integer,text,text),
  public.cancel_absence_request(uuid,integer,text) from public, anon;
grant execute on function public.resolve_absence_request(uuid,integer,text,text),
  public.cancel_absence_request(uuid,integer,text) to authenticated;
