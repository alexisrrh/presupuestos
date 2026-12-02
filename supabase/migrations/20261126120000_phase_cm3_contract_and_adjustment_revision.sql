-- CM-3: una previsión solo es calculable con contrato completo y revisión del ajuste.

create or replace function public.get_monthly_control_estimate(p_draft_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = public, auth, pg_temp
as $$
declare
  d public.monthly_control_drafts;
  r public.worker_salary_references;
  ref_count integer;
  overlap_count integer;
  contract_count integer;
  partial_contract_count integer;
  adjustment_total numeric(14,2) := 0;
  components jsonb := '[]'::jsonb;
  v_user uuid := auth.uid();
  v_total numeric(14,2);
begin
  if v_user is null then
    raise insufficient_privilege using message = 'Se requiere una sesión autenticada.';
  end if;
  select * into d from public.monthly_control_drafts where id = p_draft_id;
  if not found then raise no_data_found using message = 'Borrador no encontrado.'; end if;
  if not (public.is_organization_owner(d.organization_id)
      or public.has_worker_capability(d.organization_id, 'payroll_documents_read')
      or public.has_worker_capability(d.organization_id, 'payroll_documents_manage')) then
    raise insufficient_privilege using message = 'Se requiere capacidad salarial.';
  end if;

  select count(*) into ref_count from public.worker_salary_references s
   where s.worker_id=d.worker_id and s.valid_from <= d.period_start
     and (s.valid_to is null or s.valid_to >= d.period_end);
  select count(*) into overlap_count from public.worker_salary_references s
   where s.worker_id=d.worker_id and s.valid_from <= d.period_end
     and (s.valid_to is null or s.valid_to >= d.period_start);
  select count(*) into contract_count from public.worker_employment_records e
   where e.worker_id=d.worker_id and e.valid_from <= d.period_start
     and (e.valid_to is null or e.valid_to >= d.period_end)
     and e.hire_date <= d.period_start
     and (e.termination_date is null or e.termination_date >= d.period_end)
     and e.contractual_hours is not null;
  select count(*) into partial_contract_count from public.worker_employment_records e
   where e.worker_id=d.worker_id and e.valid_from <= d.period_end
     and (e.valid_to is null or e.valid_to >= d.period_start);

  if ref_count <> 1 or overlap_count <> 1 or contract_count <> 1 then
    return jsonb_build_object(
      'available', false,
      'label', 'Estimación no disponible — requiere revisión',
      'reason', case
        when contract_count = 0 and partial_contract_count = 0 then 'No existe un contrato vigente que cubra todo el periodo.'
        when contract_count = 0 then 'El contrato comienza, termina o cambia dentro del periodo.'
        when ref_count = 0 then 'No existe una referencia salarial que cubra todo el periodo.'
        else 'Existen varias vigencias salariales para el periodo.' end,
      'currency', 'EUR', 'components', components, 'adjustments', '[]'::jsonb
    );
  end if;

  select * into r from public.worker_salary_references s
   where s.worker_id=d.worker_id and s.valid_from <= d.period_start
     and (s.valid_to is null or s.valid_to >= d.period_end)
   order by s.version desc limit 1;
  if r.pay_type <> 'monthly' then
    return jsonb_build_object(
      'available', false,
      'label', 'Estimación no disponible — requiere revisión',
      'reason', 'Las tarifas diarias u horarias necesitan días u horas retribuibles validados explícitamente.',
      'currency', r.currency,
      'reference', jsonb_build_object('pay_type',r.pay_type,'gross_amount',r.gross_amount,'version',r.version,'valid_from',r.valid_from,'valid_to',r.valid_to),
      'components', components, 'adjustments', '[]'::jsonb
    );
  end if;

  components := jsonb_build_array(jsonb_build_object(
    'label','Salario bruto contractual de referencia','amount',r.gross_amount,
    'origin','contract','version',r.version,'valid_from',r.valid_from,'valid_to',r.valid_to));
  select coalesce(sum(case when a.adjustment_type='decrease' then -a.amount else a.amount end),0),
         coalesce(jsonb_agg(jsonb_build_object('label',a.label,'amount',a.amount,'type',a.adjustment_type,'origin','manual','reason',a.reason,'created_at',a.created_at) order by a.created_at),'[]'::jsonb)
    into adjustment_total, components
    from public.monthly_control_adjustments a
   where a.draft_id=d.id and a.participates_in_estimate and a.adjustment_type <> 'informational';
  components := jsonb_build_array(jsonb_build_object(
    'label','Salario bruto contractual de referencia','amount',r.gross_amount,
    'origin','contract','version',r.version,'valid_from',r.valid_from,'valid_to',r.valid_to)) || coalesce(components,'[]'::jsonb);
  v_total := round(r.gross_amount + adjustment_total,2);
  return jsonb_build_object(
    'available',true,'label','BORRADOR INTERNO — NO ES UNA NÓMINA','currency',r.currency,
    'pay_type',r.pay_type,'reference_amount',r.gross_amount,'adjustment_total',adjustment_total,
    'orientative_total',v_total,'components',components,'calculated_at',now(),'source_version',r.version);
end;
$$;
alter function public.get_monthly_control_estimate(uuid) owner to postgres;
revoke all on function public.get_monthly_control_estimate(uuid) from public, anon;
grant execute on function public.get_monthly_control_estimate(uuid) to authenticated;

create or replace function public.add_monthly_control_estimate_adjustment(
  p_draft_id uuid, p_label text, p_amount numeric, p_adjustment_type text,
  p_participates_in_estimate boolean, p_reason text, p_expected_revision integer
)
returns public.monthly_control_adjustments
language plpgsql
security definer
set search_path = public, auth, pg_temp
as $$
declare d public.monthly_control_drafts; a public.monthly_control_adjustments; v_user uuid := auth.uid();
begin
  select * into d from public.monthly_control_drafts where id=p_draft_id for update;
  if not found or not (public.is_organization_owner(d.organization_id) or public.has_worker_capability(d.organization_id,'payroll_documents_manage')) then
    raise insufficient_privilege using message='Se requiere capacidad salarial.';
  end if;
  if d.revision <> p_expected_revision then
    if current_setting('request.path', true) is not null then
      raise sqlstate 'PT409' using message='El borrador cambió. Actualiza los datos antes de añadir el ajuste.', detail='{"code":"40001"}';
    end if;
    raise serialization_failure using message='El borrador cambió. Actualiza los datos antes de añadir el ajuste.';
  end if;
  if p_adjustment_type not in ('informational','increase','decrease') then raise invalid_parameter_value using message='Tipo de ajuste no válido.'; end if;
  if p_label is null or length(trim(p_label)) not between 1 and 120 or p_reason is null or length(trim(p_reason)) not between 3 and 500 then
    raise invalid_parameter_value using message='El ajuste requiere descripción y motivo.';
  end if;
  if p_participates_in_estimate and p_adjustment_type='informational' then raise invalid_parameter_value using message='Un ajuste informativo no puede participar en la estimación.'; end if;
  insert into public.monthly_control_adjustments(draft_id,organization_id,worker_id,label,amount,reason,adjustment_type,participates_in_estimate,created_by)
   values(d.id,d.organization_id,d.worker_id,trim(p_label),p_amount,trim(p_reason),p_adjustment_type,p_participates_in_estimate,v_user) returning * into a;
  update public.monthly_control_drafts set revision=revision+1,status=case when status in ('reviewed','ready_for_sage') then 'needs_review' else status end,updated_by=v_user,updated_at=now() where id=d.id;
  insert into public.monthly_control_audit_log(organization_id,worker_id,draft_id,actor_id,action,previous_status,next_status,previous_revision,next_revision,reason,source_fingerprint)
   values(d.organization_id,d.worker_id,d.id,v_user,'adjustment_added',d.status,case when d.status in ('reviewed','ready_for_sage') then 'needs_review' else d.status end,d.revision,d.revision+1,p_reason,d.source_fingerprint);
  return a;
end;
$$;
alter function public.add_monthly_control_estimate_adjustment(uuid,text,numeric,text,boolean,text,integer) owner to postgres;
revoke all on function public.add_monthly_control_estimate_adjustment(uuid,text,numeric,text,boolean,text,integer) from public, anon;
grant execute on function public.add_monthly_control_estimate_adjustment(uuid,text,numeric,text,boolean,text,integer) to authenticated;
