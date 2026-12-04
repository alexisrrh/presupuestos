import { jsPDF } from 'jspdf'
import autoTable from 'jspdf-autotable'
import logoUrl from '../assets/branding/PRITECA_logo_OEPM.png'

const CSV_COLUMNS = [
  ['period', 'Periodo'],
  ['worker', 'Trabajador'],
  ['worker_id', 'Identificador interno'],
  ['registered_days', 'Días con entrada registrada'],
  ['registered_hours', 'Tiempo entre fichajes (sin descontar pausas)'],
  ['incomplete_sessions', 'Jornadas incompletas'],
  ['pending_incidents', 'Incidencias pendientes'],
  ['draft_status', 'Estado del borrador'],
  ['review_status', 'Estado de revisión'],
  ['salary_reference', 'Referencia salarial'],
  ['adjustments', 'Ajustes autorizados'],
  ['estimate', 'Estimación bruta orientativa'],
  ['warnings', 'Observaciones y advertencias'],
]

const STATUS_LABELS = {
  draft: 'Borrador',
  pending_review: 'Pendiente de revisión',
  reviewed: 'Revisado',
  ready_for_sage: 'Preparado para Sage',
  needs_review: 'Requiere nueva revisión',
}

function formatHours(seconds = 0) {
  const total = Number(seconds || 0)
  if (!Number.isFinite(total)) return ''
  return `${Math.floor(total / 3600)} h ${String(Math.floor((total % 3600) / 60)).padStart(2, '0')} min`
}

function csvSafe(value) {
  const text = value === null || value === undefined ? '' : String(value)
  const numericAmount = /^[+-]?\d+(?:[.,]\d+)?(?:\s+[A-Z]{3})?$/.test(text)
  const safe = (/^[=@]/.test(text) || (/^[+-]/.test(text) && !numericAmount)) ? `'${text}` : text
  return `"${safe.replaceAll('"', '""')}"`
}

export function buildMonthlyControlRows(drafts = [], estimates = {}, canReadSalary = false) {
  return drafts.map((draft) => {
    const summary = draft.prepared_summary || {}
    const estimate = canReadSalary ? estimates[draft.id] : null
    const warnings = [
      summary.open_sessions > 0 ? 'Jornada abierta' : '',
      summary.incomplete_sessions > 0 ? 'Jornada incompleta' : '',
      summary.pending_corrections > 0 ? 'Incidencias pendientes' : '',
      draft.status === 'needs_review' ? 'Fuentes modificadas después de la revisión' : '',
    ].filter(Boolean).join(' · ')
    return {
      period: `${draft.period_start} — ${draft.period_end}`,
      worker: `${summary.first_name || ''} ${summary.last_name || ''}`.trim() || 'Trabajador',
      worker_id: draft.worker_id,
      registered_days: summary.days_with_activity ?? 0,
      registered_hours: formatHours(summary.registered_seconds),
      incomplete_sessions: summary.incomplete_sessions ?? 0,
      pending_incidents: summary.pending_corrections ?? 0,
      draft_status: STATUS_LABELS[draft.status] || draft.status || '',
      review_status: draft.status === 'reviewed' || draft.status === 'ready_for_sage' ? 'Revisado' : 'Pendiente',
      salary_reference: estimate?.available ? `${Number(estimate.reference_amount).toFixed(2)} ${estimate.currency || 'EUR'}` : '',
      adjustments: estimate?.available ? `${Number(estimate.adjustments_total || 0).toFixed(2)} ${estimate.currency || 'EUR'}` : '',
      estimate: estimate?.available ? `${Number(estimate.orientative_total).toFixed(2)} ${estimate.currency || 'EUR'}` : 'Estimación no disponible',
      warnings: warnings || 'Sin advertencias',
    }
  })
}

export function buildMonthlyControlCsv(rows = []) {
  const header = CSV_COLUMNS.map(([, label]) => csvSafe(label)).join(';')
  const body = rows.map((row) => CSV_COLUMNS.map(([key]) => csvSafe(row[key])).join(';')).join('\r\n')
  return `\uFEFF${header}${body ? `\r\n${body}` : ''}\r\n`
}

export function downloadMonthlyControlCsv(rows, filename = 'control-mensual.csv') {
  const blob = new Blob([buildMonthlyControlCsv(rows)], { type: 'text/csv;charset=utf-8' })
  const url = URL.createObjectURL(blob)
  const anchor = document.createElement('a')
  anchor.href = url
  anchor.download = filename
  anchor.click()
  URL.revokeObjectURL(url)
}

async function imageData(url) {
  try {
    const response = await fetch(url)
    if (!response.ok) return null
    const blob = await response.blob()
    return await new Promise((resolve) => {
      const reader = new FileReader()
      reader.onloadend = () => resolve(reader.result)
      reader.onerror = () => resolve(null)
      reader.readAsDataURL(blob)
    })
  } catch {
    return null
  }
}

export async function downloadMonthlyControlPdf(rows, period, filename = 'control-mensual.pdf') {
  const doc = new jsPDF({ orientation: 'landscape', unit: 'mm', format: 'a4' })
  const logo = await imageData(logoUrl)
  if (logo) doc.addImage(logo, 'PNG', 14, 10, 58, 16)
  doc.setFontSize(16)
  doc.text('Resumen de Control mensual', 14, logo ? 34 : 18)
  doc.setFontSize(10)
  doc.text(`Periodo: ${period}`, 14, logo ? 41 : 25)
  doc.text(`Generado: ${new Intl.DateTimeFormat('es-ES', { dateStyle: 'medium', timeStyle: 'short' }).format(new Date())}`, 14, logo ? 47 : 31)
  doc.setFontSize(9)
  doc.text('BORRADOR INTERNO — NO ES UNA NÓMINA', 205, logo ? 18 : 12, { align: 'right' })
  autoTable(doc, {
    startY: logo ? 54 : 38,
    head: [CSV_COLUMNS.filter(([key]) => key !== 'worker_id').map(([, label]) => label)],
    body: rows.map((row) => CSV_COLUMNS.filter(([key]) => key !== 'worker_id').map(([key]) => row[key] || '')),
    styles: { fontSize: 7, cellPadding: 2 },
    headStyles: { fillColor: [23, 79, 70] },
    didDrawPage: () => {
      doc.setFontSize(8)
      doc.text('El tiempo entre fichajes no descuenta pausas ni equivale a horas netas de nómina.', 14, 200)
    },
  })
  const blob = doc.output('blob')
  const url = URL.createObjectURL(blob)
  const anchor = document.createElement('a')
  anchor.href = url
  anchor.download = filename
  anchor.click()
  URL.revokeObjectURL(url)
}

export { STATUS_LABELS }
