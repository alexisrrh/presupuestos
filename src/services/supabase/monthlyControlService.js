import { supabase } from '../../lib/supabaseClient'

export class MonthlyControlError extends Error {
  constructor(message, code = 'UNKNOWN') {
    super(message)
    this.name = 'MonthlyControlError'
    this.code = code
  }
}

function normalizeError(error) {
  if (error?.code === '40001' || error?.code === 'PT409' || error?.status === 409) {
    return new MonthlyControlError(
      'El borrador cambió mientras lo revisabas. Recarga la información antes de continuar.',
      'CONFLICT',
    )
  }
  if (error?.code === '42501') {
    return new MonthlyControlError('No tienes permiso para realizar esta acción.', 'FORBIDDEN')
  }
  return new MonthlyControlError(error?.message || 'No se pudo completar la operación.', error?.code)
}

function ensureClient() {
  if (!supabase) throw new MonthlyControlError('Supabase no está configurado.', 'CONFIG')
  return supabase
}

export function monthKey(date = new Date()) {
  return new Intl.DateTimeFormat('en-CA', {
    timeZone: 'Europe/Madrid',
    year: 'numeric',
    month: '2-digit',
  }).format(date)
}

export function monthStart(month) {
  return `${month}-01`
}

export async function listMonthlyControlDrafts(periodStart) {
  const client = ensureClient()
  const { data, error } = await client
    .from('monthly_control_drafts')
    .select('id, organization_id, worker_id, period_start, period_end, status, revision, prepared_summary, observations, updated_at')
    .eq('period_start', periodStart)
    .order('status', { ascending: true })
  if (error) throw normalizeError(error)
  return data || []
}

export async function prepareMonthlyControl(periodStart, workerId = null) {
  const client = ensureClient()
  const { data, error } = await client.rpc('prepare_monthly_control', {
    p_period_start: periodStart,
    p_worker_id: workerId,
  })
  if (error) throw normalizeError(error)
  return data
}

export async function getMonthlyControlCapabilities(organizationId, membershipRole = null) {
  const client = ensureClient()
  const [manage, read, owner] = await Promise.all([
    client.rpc('has_worker_capability', { target_organization_id: organizationId, target_capability: 'payroll_documents_manage' }),
    client.rpc('has_worker_capability', { target_organization_id: organizationId, target_capability: 'payroll_documents_read' }),
    client.rpc('is_organization_owner', { target_organization_id: organizationId }),
  ])
  if (manage.error || read.error || owner.error) throw normalizeError(manage.error || read.error || owner.error)
  const isOwner = membershipRole === 'owner' || Boolean(owner.data)
  return { canManageSalary: Boolean(manage.data) || isOwner, canReadSalary: Boolean(read.data) || isOwner }
}

async function transition(functionName, draftId, expectedRevision, observations) {
  const client = ensureClient()
  const { data, error } = await client.rpc(functionName, {
    p_draft_id: draftId,
    p_expected_revision: expectedRevision,
    p_observations: observations || null,
  })
  if (error) throw normalizeError(error)
  return data
}

export function submitMonthlyControl(draftId, revision, observations) {
  return transition('submit_monthly_control_for_review', draftId, revision, observations)
}

export function reviewMonthlyControl(draftId, revision, observations) {
  return transition('review_monthly_control', draftId, revision, observations)
}

export function markMonthlyControlReady(draftId, revision, observations) {
  return transition('mark_monthly_control_ready_for_sage', draftId, revision, observations)
}

export async function getMonthlyControlEstimate(draftId) {
  const client = ensureClient()
  const { data, error } = await client.rpc('get_monthly_control_estimate', { p_draft_id: draftId })
  if (error) throw normalizeError(error)
  return data || { available: false, label: 'Estimación no disponible — requiere revisión' }
}

export async function addMonthlyControlEstimateAdjustment({
  draftId,
  label,
  amount,
  adjustmentType = 'increase',
  participatesInEstimate = true,
  reason,
  expectedRevision = null,
}) {
  const client = ensureClient()
  const args = {
    p_draft_id: draftId,
    p_label: label,
    p_amount: amount,
    p_adjustment_type: adjustmentType,
    p_participates_in_estimate: participatesInEstimate,
    p_reason: reason,
  }
  if (expectedRevision !== null && expectedRevision !== undefined) {
    args.p_expected_revision = expectedRevision
  }
  const { data, error } = await client.rpc('add_monthly_control_estimate_adjustment', args)
  if (error) throw normalizeError(error)
  return data
}

\n