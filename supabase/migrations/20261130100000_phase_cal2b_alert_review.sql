-- CAL-2B: revisión administrativa de alertas CAL-2A.
-- El histórico de detección se conserva; solo se actualiza el estado controlado.

alter table public.labor_alerts
  add column if not exists review_note text,
  add column if not exists reviewed_by uuid references auth.users(id) on delete set null,
  add column if not exists reviewed_at timestamptz;

alter table public.labor_alerts
  drop constraint if exists labor_alerts_review_note_length;
alter table public.labor_alerts
  add constraint labor_alerts_review_note_length
  check (review_note is null or length(trim(review_note)) between 1 and 1000);

create or replace function public.review_labor_alert(
  p_alert_id uuid,
  p_expected_revision integer,
  p_status text,
  p_review_note text
)
returns public.labor_alerts
language plpgsql
security definer
set search_path = public, auth, pg_catalog
as $$
declare
  v_alert public.labor_alerts;
  v_next public.labor_alerts;
begin
  if p_status not in ('acknowledged','resolved','dismissed') then
    raise exception 'Estado de revisión no válido' using errcode = '22023';
  end if;
  if p_review_note is null or length(trim(p_review_note)) < 1 then
    raise exception 'La observación es obligatoria' using errcode = '22023';
  end if;

  select * into v_alert from public.labor_alerts where id = p_alert_id;
  if not found or not public.can_manage_labor_calendar(v_alert.organization_id) then
    raise insufficient_privilege;
  end if;
  if v_alert.revision <> p_expected_revision then
    raise exception 'La alerta cambió mientras la revisabas' using errcode = '40001';
  end if;
  if v_alert.status in ('superseded','resolved','dismissed') then
    raise exception 'La alerta ya no admite esta transición' using errcode = '40901';
  end if;

  update public.labor_alerts a
     set status = p_status,
         review_note = trim(p_review_note),
         reviewed_by = auth.uid(),
         reviewed_at = now(),
         revision = a.revision + 1
   where a.id = p_alert_id
     and a.revision = p_expected_revision
     and a.status not in ('superseded','resolved','dismissed')
  returning * into v_next;

  if not found then
    raise exception 'La alerta cambió mientras la revisabas' using errcode = '40001';
  end if;

  insert into public.labor_alert_audit_log(alert_id, organization_id, worker_id, actor_id, action, details)
  values (
    v_next.id, v_next.organization_id, v_next.worker_id, auth.uid(), p_status,
    jsonb_build_object('note', v_next.review_note, 'revision', v_next.revision)
  );
  return v_next;
end;
$$;

alter function public.review_labor_alert(uuid, integer, text, text) owner to postgres;
revoke all on function public.review_labor_alert(uuid, integer, text, text) from public, anon;
grant execute on function public.review_labor_alert(uuid, integer, text, text) to authenticated;
