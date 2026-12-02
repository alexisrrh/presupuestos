import { useCallback, useEffect, useMemo, useRef, useState } from 'react'
import { AlertTriangle, CheckCircle2, Filter, RefreshCw, X } from 'lucide-react'
import { getLaborAlertDetail, LaborAlertError, listLaborAlerts, reviewLaborAlert } from '../services/supabase/laborAlertService'

const statusLabels = {
  pending_review: 'Pendiente de revisión',
  acknowledged: 'En revisión',
  resolved: 'Resuelta',
  dismissed: 'Descartada',
  superseded: 'Reemplazada',
  candidate: 'Candidata',
}

function formatDate(value) {
  if (!value) return '—'
  const parsed = String(value).includes('T') ? new Date(value) : new Date(`${value}T12:00:00`)
  return Number.isNaN(parsed.getTime()) ? '—' : new Intl.DateTimeFormat('es-ES', { timeZone: 'Europe/Madrid', dateStyle: 'medium' }).format(parsed)
}

function StatusBadge({ status }) {
  const tone = status === 'pending_review' ? 'bg-amber-100 text-amber-900' : status === 'resolved' ? 'bg-emerald-100 text-emerald-900' : 'bg-slate-100 text-slate-700'
  return <span className={`inline-flex rounded-full px-2.5 py-1 text-xs font-semibold ${tone}`}>{statusLabels[status] || status}</span>
}

export default function LaborAlerts() {
  const [alerts, setAlerts] = useState([])
  const [selected, setSelected] = useState(null)
  const [status, setStatus] = useState('all')
  const [loading, setLoading] = useState(true)
  const [detailLoading, setDetailLoading] = useState(false)
  const [error, setError] = useState('')
  const [reviewNote, setReviewNote] = useState('')
  const [saving, setSaving] = useState(false)
  const loadSequence = useRef(0)

  const load = useCallback(async () => {
    const sequence = ++loadSequence.current
    setLoading(true)
    setError('')
    try {
      const nextAlerts = await listLaborAlerts({ status })
      if (sequence === loadSequence.current) setAlerts(nextAlerts)
    } catch (err) {
      if (sequence === loadSequence.current) setError(err instanceof LaborAlertError ? err.message : 'No se pudo cargar la bandeja.')
    } finally {
      if (sequence === loadSequence.current) setLoading(false)
    }
  }, [status])

  useEffect(() => {
    const timer = window.setTimeout(() => { load() }, 0)
    return () => window.clearTimeout(timer)
  }, [load])

  const pendingCount = useMemo(() => alerts.filter((alert) => alert.status === 'pending_review').length, [alerts])

  const openAlert = async (alert) => {
    setSelected(alert)
    setReviewNote(alert.review_note || '')
    setDetailLoading(true)
    try {
      setSelected(await getLaborAlertDetail(alert))
    } catch (err) {
      setError(err instanceof LaborAlertError ? err.message : 'No se pudo cargar el detalle.')
    } finally {
      setDetailLoading(false)
    }
  }

  const saveReview = async (nextStatus) => {
    if (!selected || saving) return
    setSaving(true)
    setError('')
    try {
      await reviewLaborAlert(selected.id, selected.revision, nextStatus, reviewNote)
      setSelected(null)
      await load()
    } catch (err) {
      setError(err instanceof LaborAlertError ? err.message : 'No se pudo guardar la revisión.')
    } finally {
      setSaving(false)
    }
  }

  return <section className="space-y-5" aria-labelledby="labor-alerts-title">
    <header className="flex flex-wrap items-end justify-between gap-3">
      <div>
        <p className="text-xs font-semibold uppercase tracking-[0.14em] text-[#60706a]">Administración</p>
        <h1 id="labor-alerts-title" className="mt-1 text-2xl font-semibold text-[#1f2933]">Alertas de personal</h1>
        <p className="mt-2 max-w-2xl text-sm text-[#60706a]">Excepciones detectadas para revisar. No constituyen por sí mismas una ausencia injustificada.</p>
      </div>
      <button type="button" onClick={load} className="inline-flex min-h-11 items-center gap-2 rounded-xl border border-[#174f46] px-4 text-sm font-semibold text-[#174f46]"><RefreshCw size={17} aria-hidden="true" />Actualizar</button>
    </header>
    {error && <p role="alert" className="rounded-xl bg-red-50 p-3 text-sm text-red-800">{error}</p>}
    <div className="grid gap-3 sm:grid-cols-3">
      <div className="rounded-2xl bg-white p-4 shadow-sm"><p className="text-xs uppercase tracking-wide text-[#60706a]">Pendientes</p><p className="mt-1 text-2xl font-bold text-[#7a4a00]">{pendingCount}</p></div>
      <div className="rounded-2xl bg-white p-4 shadow-sm"><p className="text-xs uppercase tracking-wide text-[#60706a]">Alertas visibles</p><p className="mt-1 text-2xl font-bold text-[#174f46]">{alerts.length}</p></div>
      <label className="rounded-2xl bg-white p-4 shadow-sm"><span className="flex items-center gap-2 text-xs uppercase tracking-wide text-[#60706a]"><Filter size={14} aria-hidden="true" />Estado</span><select value={status} onChange={(event) => setStatus(event.target.value)} className="mt-2 min-h-10 w-full rounded-lg border border-[#d8dfdb] px-3 text-sm"><option value="all">Todos</option><option value="pending_review">Pendientes</option><option value="acknowledged">En revisión</option><option value="resolved">Resueltas</option><option value="dismissed">Descartadas</option><option value="superseded">Reemplazadas</option></select></label>
    </div>
    {loading ? <p role="status" className="rounded-2xl bg-white p-6 text-sm text-[#60706a]">Preparando alertas…</p> : alerts.length === 0 ? <div className="rounded-2xl border border-dashed border-[#cbd5d1] bg-white p-8 text-center"><CheckCircle2 className="mx-auto text-[#174f46]" size={28} aria-hidden="true" /><p className="mt-3 font-semibold">No hay alertas para este filtro</p><p className="mt-1 text-sm text-[#60706a]">La plataforma no ha encontrado excepciones pendientes de revisión.</p></div> : <div className="grid gap-3 md:grid-cols-2">{alerts.map((alert) => <button key={alert.id} type="button" onClick={() => openAlert(alert)} className="rounded-2xl border border-[#d8dfdb] bg-white p-4 text-left shadow-sm transition hover:border-[#174f46] focus:outline-none focus:ring-2 focus:ring-[#174f46]"><div className="flex items-start justify-between gap-3"><div className="flex gap-3"><AlertTriangle className="mt-0.5 text-[#d97706]" size={20} aria-hidden="true" /><div><p className="font-semibold">{alert.worker ? `${alert.worker.first_name} ${alert.worker.last_name}` : 'Trabajador'}</p><p className="text-xs text-[#60706a]">{alert.worker?.employee_code || '—'} · {formatDate(alert.period_start)} – {formatDate(alert.period_end)}</p></div></div><StatusBadge status={alert.status} /></div><p className="mt-3 text-sm text-[#374151]">{alert.evidence?.rule === 'three_scheduled_workdays_without_punch' ? 'Tres jornadas programadas sin fichaje registrado' : 'Excepción de calendario pendiente de revisión'}</p><p className="mt-2 text-xs text-[#60706a]">Detectada {formatDate(alert.detected_at)}</p></button>)}</div>}
    {selected && <div className="fixed inset-0 z-50 bg-[#111827]/45" role="presentation" onMouseDown={(event) => { if (event.target === event.currentTarget) setSelected(null) }}><aside role="dialog" aria-modal="true" aria-labelledby="labor-alert-detail-title" className="ml-auto flex h-full w-full max-w-xl flex-col overflow-y-auto bg-white p-5 shadow-2xl sm:p-7"><div className="flex items-start justify-between gap-3"><div><p className="text-xs font-semibold uppercase tracking-wide text-[#60706a]">Detalle de alerta</p><h2 id="labor-alert-detail-title" className="mt-1 text-xl font-semibold">{selected.worker ? `${selected.worker.first_name} ${selected.worker.last_name}` : 'Trabajador'}</h2></div><button type="button" aria-label="Cerrar detalle" onClick={() => setSelected(null)} className="inline-flex h-11 w-11 items-center justify-center rounded-xl border border-[#d8dfdb]"><X size={19} aria-hidden="true" /></button></div>{detailLoading ? <p role="status" className="mt-6 text-sm text-[#60706a]">Cargando evidencia…</p> : <><div className="mt-5 flex flex-wrap items-center gap-2"><StatusBadge status={selected.status} /><span className="text-sm text-[#60706a]">{formatDate(selected.period_start)} – {formatDate(selected.period_end)}</span></div><div className="mt-5 space-y-4 text-sm"><div className="rounded-xl bg-[#f5f7f6] p-4"><p className="font-semibold">Motivo detectado</p><p className="mt-1 text-[#52616b]">{selected.evidence?.rule === 'three_scheduled_workdays_without_punch' ? 'Tres jornadas programadas finalizadas sin fichaje.' : 'Requiere revisión administrativa.'}</p><p className="mt-2 text-xs text-[#60706a]">Fechas: {(selected.evidence_dates || []).map(formatDate).join(', ')}</p></div><div><p className="font-semibold">Evidencia disponible</p><p className="mt-1 text-[#52616b]">{selected.calendar?.length || 0} tramos planificados · {selected.sessions?.length || 0} fichajes · {selected.absences?.length || 0} solicitudes de ausencia · {selected.corrections?.length || 0} correcciones</p></div><div><p className="font-semibold">Historial</p><ul className="mt-2 space-y-2">{(selected.audit || []).map((event) => <li key={event.id} className="rounded-lg border border-[#e5e7eb] p-3"><span className="font-medium">{event.action}</span><span className="ml-2 text-xs text-[#60706a]">{formatDate(event.occurred_at)}</span></li>)}</ul></div></div>{selected.status === 'pending_review' || selected.status === 'acknowledged' ? <div className="mt-auto pt-6"><label className="block text-sm font-semibold" htmlFor="labor-alert-note">Observación administrativa obligatoria</label><textarea id="labor-alert-note" value={reviewNote} onChange={(event) => setReviewNote(event.target.value)} rows={3} className="mt-2 w-full rounded-xl border border-[#d8dfdb] p-3 text-sm" placeholder="Explica la revisión realizada" /><div className="mt-3 flex flex-wrap gap-2"><button type="button" disabled={saving} onClick={() => saveReview('acknowledged')} className="min-h-11 rounded-xl border border-[#174f46] px-4 text-sm font-semibold text-[#174f46]">Marcar en revisión</button><button type="button" disabled={saving} onClick={() => saveReview('resolved')} className="min-h-11 rounded-xl bg-[#174f46] px-4 text-sm font-semibold text-white">Resolver</button><button type="button" disabled={saving} onClick={() => saveReview('dismissed')} className="min-h-11 rounded-xl border border-amber-700 px-4 text-sm font-semibold text-amber-800">Descartar</button></div></div> : null}</>}</aside></div>}
  </section>
}
