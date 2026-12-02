import { supabase } from '../../lib/supabaseClient'

export class LaborAlertError extends Error {
  constructor(message, code = 'UNKNOWN') {
    super(message)
    this.name = 'LaborAlertError'
    this.code = code
  }
}

function ensureClient() {
  if (!supabase) throw new LaborAlertError('Supabase no está configurado.', 'CONFIG')
  return supabase
}

function normalizeError(error) {
  if (error?.code === '40001' || error?.status === 409) {
    return new LaborAlertError('La alerta cambió mientras la revisabas. Recarga la información.', 'CONFLICT')
  }
  if (error?.code === '42501' || error?.status === 403) {
    return new LaborAlertError('No tienes permiso para revisar alertas de personal.', 'FORBIDDEN')
  }
  return new LaborAlertError(error?.message || 'No se pudo cargar la bandeja de alertas.', error?.code)
}

export async function listLaborAlerts({ status = 'all', workerId = null, from = null, to = null } = {}) {
  const client = ensureClient()
  let query = client.from('labor_alerts').select('id, organization_id, worker_id, alert_type, period_start, period_end, evidence_dates, evidence, source_fingerprint, status, detected_at, detected_by, supersedes_alert_id, revision, review_note, reviewed_by, reviewed_at').order('status', { ascending: true }).order('detected_at', { ascending: false })
  if (status !== 'all') query = query.eq('status', status)
  if (workerId) query = query.eq('worker_id', workerId)
  if (from) query = query.gte('period_end', from)
  if (to) query = query.lte('period_start', to)
  const { data, error } = await query
  if (error) throw normalizeError(error)
  const rows = data || []
  if (!rows.length) return []
  const workerIds = [...new Set(rows.map((row) => row.worker_id))]
  const { data: workers, error: workersError } = await client.from('workers').select('id, first_name, last_name, employee_code, position').in('id', workerIds)
  if (workersError) throw normalizeError(workersError)
  const workersById = new Map((workers || []).map((worker) => [worker.id, worker]))
  return rows.map((row) => ({ ...row, worker: workersById.get(row.worker_id) || null }))
}

export async function getLaborAlertDetail(alert) {
  const client = ensureClient()
  const [auditResult, calendarResult, sessionsResult, absencesResult] = await Promise.all([
    client.from('labor_alert_audit_log').select('id, action, actor_id, details, occurred_at').eq('alert_id', alert.id).order('occurred_at', { ascending: true }),
    Promise.all((alert.evidence_dates || []).map((date) => client.rpc('get_effective_labor_calendar', { p_worker_id: alert.worker_id, p_local_date: date }))),
    client.from('work_sessions').select('id, clock_in_at, clock_out_at, status, revision').eq('worker_id', alert.worker_id).gte('clock_in_at', `${alert.period_start}T00:00:00Z`).lte('clock_in_at', `${alert.period_end}T23:59:59Z`),
    client.from('absence_requests').select('id, start_date, end_date, status, reason, revision').eq('worker_id', alert.worker_id).lte('start_date', alert.period_end).gte('end_date', alert.period_start),
  ])
  if (auditResult.error) throw normalizeError(auditResult.error)
  if (sessionsResult.error) throw normalizeError(sessionsResult.error)
  if (absencesResult.error) throw normalizeError(absencesResult.error)
  const calendar = []
  for (const result of calendarResult) {
    if (result.error) throw normalizeError(result.error)
    calendar.push(...(result.data || []))
  }
  let corrections = []
  const correctionResult = await client.from('work_session_correction_requests').select('id, work_session_id, status, reason, revision, proposed_clock_in_at').eq('worker_id', alert.worker_id).gte('proposed_clock_in_at', `${alert.period_start}T00:00:00Z`).lte('proposed_clock_in_at', `${alert.period_end}T23:59:59Z`)
  if (!correctionResult.error) corrections = correctionResult.data || []
  return { ...alert, audit: auditResult.data || [], calendar, sessions: sessionsResult.data || [], absences: absencesResult.data || [], corrections }
}

export async function reviewLaborAlert(alertId, revision, status, note) {
  const client = ensureClient()
  const { data, error } = await client.rpc('review_labor_alert', {
    p_alert_id: alertId,
    p_expected_revision: revision,
    p_status: status,
    p_review_note: note,
  })
  if (error) throw normalizeError(error)
  return data
}
