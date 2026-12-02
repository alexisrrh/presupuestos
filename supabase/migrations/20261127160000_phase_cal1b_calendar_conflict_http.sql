-- CAL-1B: map only the optimistic-concurrency conflict at the HTTP boundary.
-- Direct SQL callers retain SQLSTATE 40001; PostgREST receives PT409.
create or replace function public.update_labor_calendar(
  p_id uuid,
  p_expected_revision integer,
  p_name text,
  p_timezone text,
  p_valid_to date,
  p_status text,
  p_reason text
)
returns public.labor_calendars
language plpgsql
security invoker
set search_path = public, auth
as $$
declare
  v_row public.labor_calendars;
begin
  select * into v_row
    from public.labor_calendars
   where id = p_id;

  if not found then
    raise exception 'Calendario no encontrado' using errcode = '42501';
  end if;

  if not public.can_manage_labor_calendar(v_row.organization_id) then
    raise insufficient_privilege;
  end if;

  update public.labor_calendars
     set name = trim(p_name),
         timezone = p_timezone,
         valid_to = p_valid_to,
         status = p_status,
         revision = revision + 1,
         updated_by = auth.uid()
   where id = p_id
     and revision = p_expected_revision
  returning * into v_row;

  if not found then
    raise exception 'Revisión de calendario desfasada'
      using errcode = '40001';
  end if;

  return v_row;
exception
  when sqlstate '40001' then
    -- PostgREST exposes request.path for RPC calls. Keep direct psql callers
    -- on the SQLSTATE contract used by the concurrency suites.
    if nullif(current_setting('request.path', true), '') is not null then
      raise sqlstate 'PT409'
        using message = 'El calendario ha cambiado. Actualiza los datos antes de guardar.',
              detail = '{"code":"40001"}';
    end if;
    raise;
end;
$$;

revoke all on function public.update_labor_calendar(uuid, integer, text, text, date, text, text)
  from public, anon, authenticated;
grant execute on function public.update_labor_calendar(uuid, integer, text, text, date, text, text)
  to authenticated;
