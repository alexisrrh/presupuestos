import { AlertTriangle, ChevronRight, ClipboardList, Download, FileText, LoaderCircle, RefreshCw, X } from 'lucide-react'
import { useCallback, useEffect, useMemo, useRef, useState } from 'react'
import {
  getMonthlyControlCapabilities,
  getMonthlyControlEstimate,
  listMonthlyControlDrafts,
  markMonthlyControlReady,
  monthKey,
  monthStart,
  prepareMonthlyControl,
  reviewMonthlyControl,
  submitMonthlyControl,
  MonthlyControlError,
} from '../services/supabase/monthlyControlService'
import { buildMonthlyControlRows, downloadMonthlyControlCsv, downloadMonthlyControlPdf } from '../services/monthlyControlExportService'
import ClockRemindersPanel from '../components/timeTracking/ClockRemindersPanel'

const STATUS_LABELS = {
  draft: 'Borrador',
  pending_review: 'Pendiente de revisión',
  reviewed: 'Revisado',
  ready_for_sage: 'Preparado para Sage',
  needs_review: 'Requiere nueva revisión',
}

function formatHours(seconds = 0) {
  const hours = Math.floor(Number(seconds || 0) / 3600)
  const minutes = Math.floor((Number(seconds || 0) % 3600) / 60)
  return `${hours} h ${String(minutes).padStart(2, '0')} min`
}

function summaryFromDraft(draft) {
  return draft.prepared_summary || {}
}

function actionFor(status, canManageSalary) {
  if (status === 'draft' || status === 'needs_review') return { key: 'submit', label: 'Enviar a revisión' }
  if (status === 'pending_review') return { key: 'review', label: 'Marcar revisado' }
  if (status === 'reviewed' && canManageSalary) return { key: 'ready', label: 'Preparar para Sage' }
  return null
}

export default function MonthlyControl({ membership }) {
  const enabled = ['owner', 'admin'].includes(membership?.role) && membership?.is_active !== false
  const organizationId = membership?.organization_id
  const membershipRole = membership?.role
  const [month, setMonth] = useState(() => monthKey())
  const [drafts, setDrafts] = useState([])
  const [capabilities, setCapabilities] = useState({ canManageSalary: false, canReadSalary: false })
  const [status, setStatus] = useState('idle')
  const [loadedMonth, setLoadedMonth] = useState(null)
  const requestId = useRef(0)
  const [message, setMessage] = useState('')
  const [selected, setSelected] = useState(null)
  const [selectedEstimate, setSelectedEstimate] = useState(null)
  const [estimateDraftId, setEstimateDraftId] = useState(null)
  const [busyId, setBusyId] = useState(null)
  const [exportOpen, setExportOpen] = useState(false)
  const [exportStatus, setExportStatus] = useState('idle')
  const [exportRows, setExportRows] = useState([])
  const detailCloseRef = useRef(null)

  const load = useCallback(async () => {
    if (!enabled) return
    const request = ++requestId.current
    setStatus('loading')
    setMessage('')
    try {
      const [nextDrafts, nextCapabilities] = await Promise.all([
        listMonthlyControlDrafts(monthStart(month)),
        getMonthlyControlCapabilities(organizationId, membershipRole),
      ])
      if (request !== requestId.current) return
      setDrafts(nextDrafts)
      setLoadedMonth(month)
      setCapabilities(nextCapabilities)
      setStatus('ready')
    } catch (error) {
      if (request !== requestId.current) return
      setLoadedMonth(month)
      setStatus('error')
      setMessage(error.message || 'No se pudo cargar el control mensual.')
    }
  }, [enabled, organizationId, membershipRole, month])

  useEffect(() => {
    const task = window.setTimeout(() => load(), 0)
    return () => window.clearTimeout(task)
  }, [load])

  useEffect(() => {
    if (!selected) return undefined
    detailCloseRef.current?.focus()
    const onKeyDown = (event) => {
      if (event.key === 'Escape') setSelected(null)
    }
    document.addEventListener('keydown', onKeyDown)
    document.body.classList.add('overflow-hidden')
    return () => {
      document.removeEventListener('keydown', onKeyDown)
      document.body.classList.remove('overflow-hidden')
    }
  }, [selected])

  useEffect(() => {
    if (!selected || !capabilities.canReadSalary) {
      return undefined
    }
    let cancelled = false
    getMonthlyControlEstimate(selected.id)
      .then((estimate) => {
        if (!cancelled) {
          setSelectedEstimate(estimate)
          setEstimateDraftId(selected.id)
        }
      })
      .catch((error) => {
        if (!cancelled) {
          setSelectedEstimate({ available: false, label: 'Estimación no disponible — requiere revisión', reason: error.message })
          setEstimateDraftId(selected.id)
        }
      })
    return () => { cancelled = true }
  }, [selected, capabilities.canReadSalary])

  const cards = useMemo(() => drafts.filter((draft) => draft.period_start === monthStart(month)).map((draft) => ({ draft, summary: summaryFromDraft(draft) })), [drafts, month])
  const loading = status === 'loading' || loadedMonth !== month
  const ready = !loading && status === 'ready'
  const canExport = ready && cards.length > 0
  const attentionCount = cards.filter(({ draft, summary }) => draft.status === 'needs_review' || summary.priority === 'needs_review' || summary.open_sessions > 0 || summary.pending_corrections > 0).length

  const handlePrepare = async () => {
    setStatus('loading')
    setMessage('')
    try {
      await prepareMonthlyControl(monthStart(month))
      await load()
    } catch (error) {
      setStatus('error')
      setMessage(error.message || 'No se pudo preparar el resumen mensual.')
    }
  }

  const handleTransition = async (draft, action) => {
    if (!window.confirm(`¿Confirmas «${action.label}» para este trabajador?`)) return
    setBusyId(draft.id)
    setMessage('')
    try {
      if (action.key === 'submit') await submitMonthlyControl(draft.id, draft.revision)
      if (action.key === 'review') await reviewMonthlyControl(draft.id, draft.revision)
      if (action.key === 'ready') await markMonthlyControlReady(draft.id, draft.revision)
      setSelected(null)
      await load()
    } catch (error) {
      setMessage(error.message || 'No se pudo actualizar el estado.')
      if (error instanceof MonthlyControlError && error.code === 'CONFLICT') await load()
    } finally {
      setBusyId(null)
    }
  }

  const handleExportOpen = async () => {
    if (!canExport) return
    setExportOpen(true)
    setExportStatus('loading')
    try {
      const estimates = {}
      if (capabilities.canReadSalary) {
        await Promise.all(cards.map(async ({ draft }) => {
          try { estimates[draft.id] = await getMonthlyControlEstimate(draft.id) } catch { estimates[draft.id] = { available: false } }
        }))
      }
      setExportRows(buildMonthlyControlRows(cards.map(({ draft }) => draft), estimates, capabilities.canReadSalary))
      setExportStatus('ready')
    } catch (error) {
      setExportRows([])
      setExportStatus(error.message || 'No se pudo preparar la exportación.')
    }
  }

  if (!enabled) {
    return <section role="alert" className="rounded-2xl border border-red-200 bg-red-50 p-5 text-red-800">No tienes permiso para consultar el control mensual.</section>
  }

  return (
    <section className="space-y-5" aria-labelledby="monthly-control-title">
      <header className="flex flex-wrap items-end justify-between gap-4">
        <div>
          <p className="text-xs font-semibold uppercase tracking-[0.14em] text-[#60706a]">Administración</p>
          <h1 id="monthly-control-title" className="mt-1 text-2xl font-semibold text-[#1f2933]">Control mensual</h1>
          <p className="mt-2 max-w-2xl text-sm text-[#60706a]">Actualiza el resumen después de resolver incidencias y revisa el resultado antes de exportar. El tiempo entre fichajes no descuenta la comida ni equivale a horas netas de nómina.</p>
        </div>
        <div className="flex flex-wrap items-center gap-2">
          <label className="text-sm font-semibold text-[#374151]">Mes<input aria-label="Mes del control" type="month" value={month} disabled={loading} onChange={(event) => { if (!event.target.value) return; ++requestId.current; setMonth(event.target.value) }} className="ml-2 min-h-11 rounded-xl border border-[#d8dfdb] bg-white px-3" /></label>
          {canExport && <button type="button" onClick={handlePrepare} className="inline-flex min-h-11 items-center gap-2 rounded-xl border border-[#d8dfdb] bg-white px-4 text-sm font-semibold text-[#174f46]"><RefreshCw size={17} aria-hidden="true" />Actualizar resumen</button>}
          {!loading && status === 'error' && <button type="button" onClick={load} className="inline-flex min-h-11 items-center gap-2 rounded-xl border border-[#d8dfdb] bg-white px-4 text-sm font-semibold text-[#174f46]"><RefreshCw size={17} aria-hidden="true" />Reintentar carga</button>}
          <button type="button" onClick={handleExportOpen} disabled={!canExport} aria-describedby={ready && !cards.length ? 'monthly-export-unavailable' : undefined} className="inline-flex min-h-11 items-center gap-2 rounded-xl bg-[#174f46] px-4 text-sm font-bold text-white disabled:opacity-50"><Download size={17} aria-hidden="true" />Exportar</button>
        </div>
      </header>

      {organizationId && <ClockRemindersPanel key={organizationId} organizationId={organizationId} />}

      {canExport && <div className="grid gap-3 sm:grid-cols-3">
        <article className="rounded-2xl bg-white p-5 shadow-sm"><p className="text-sm text-[#60706a]">Trabajadores preparados</p><p className="mt-1 text-2xl font-bold text-[#174f46]">{cards.length}</p></article>
        <article className="rounded-2xl bg-white p-5 shadow-sm"><p className="text-sm text-[#60706a]">Necesitan revisión</p><p className="mt-1 text-2xl font-bold text-amber-700">{attentionCount}</p></article>
        <article className="rounded-2xl bg-white p-5 shadow-sm"><p className="text-sm text-[#60706a]">Periodo</p><p className="mt-1 text-lg font-bold">{month}</p></article>
      </div>}

      {!loading && message && <p role="alert" className="rounded-xl border border-red-200 bg-red-50 p-4 text-sm text-red-800">{message}</p>}
      {loading && <p role="status" className="flex items-center gap-2 rounded-2xl bg-white p-5 text-sm text-[#60706a]"><LoaderCircle className="animate-spin" size={18} aria-hidden="true" />Cargando el resumen del mes…</p>}
      {ready && !cards.length && <div className="rounded-2xl bg-white p-7 text-center shadow-sm"><ClipboardList className="mx-auto mb-3 text-[#174f46]" size={34} aria-hidden="true" /><p className="mb-1 text-sm font-semibold text-[#60706a]">Sin preparar</p><h2 className="text-lg font-semibold">Aún no hay borradores para este mes</h2><p id="monthly-export-unavailable" className="mx-auto mt-2 max-w-md text-sm text-[#60706a]">Primero prepara el resumen. Después podrás revisar incidencias y exportar los borradores.</p><button type="button" onClick={handlePrepare} className="mt-5 min-h-11 rounded-xl bg-[#174f46] px-5 text-sm font-bold text-white">Preparar resumen</button></div>}
      {canExport && <div className="grid gap-4 md:grid-cols-2" aria-label="Resumen mensual por trabajador">{cards.map(({ draft, summary }) => { const action = actionFor(draft.status, capabilities.canManageSalary); const needsReview = draft.status === 'needs_review' || summary.priority === 'needs_review' || summary.open_sessions > 0 || summary.pending_corrections > 0; return <article key={draft.id} className={`rounded-2xl border bg-white p-5 shadow-sm ${needsReview ? 'border-amber-300' : 'border-[#e3e9e5]'}`}><div className="flex items-start justify-between gap-3"><div><p className="text-xs font-semibold uppercase tracking-wide text-[#60706a]">{summary.employee_code || 'Trabajador'}</p><h2 className="mt-1 text-lg font-semibold">{summary.first_name} {summary.last_name}</h2><p className="text-sm text-[#60706a]">{summary.position || 'Puesto no indicado'}</p></div><span className={`rounded-full px-3 py-1 text-xs font-bold ${needsReview ? 'bg-amber-100 text-amber-900' : 'bg-[#eef7f4] text-[#174f46]'}`}>{STATUS_LABELS[draft.status] || draft.status}</span></div><div className="mt-5 grid grid-cols-2 gap-3 sm:grid-cols-4"><div><p className="text-xs text-[#60706a]">Días con entrada</p><p className="mt-1 font-bold">{summary.days_with_activity ?? 0}</p></div><div><p className="text-xs text-[#60706a]">Tiempo entre fichajes</p><p className="mt-1 font-bold">{formatHours(summary.registered_seconds)}</p></div><div><p className="text-xs text-[#60706a]">Incidencias</p><p className="mt-1 font-bold">{summary.pending_corrections ?? 0}</p></div><div><p className="text-xs text-[#60706a]">Incompletas</p><p className="mt-1 font-bold">{summary.incomplete_sessions ?? 0}</p></div></div>{needsReview && <p className="mt-4 flex items-center gap-2 text-sm font-semibold text-amber-800"><AlertTriangle size={17} aria-hidden="true" />Revisa las excepciones antes de confirmar.</p>}<div className="mt-5 flex flex-wrap gap-2"><button type="button" onClick={() => setSelected(draft)} className="inline-flex min-h-11 items-center gap-2 rounded-xl border border-[#174f46] px-4 text-sm font-bold text-[#174f46]">Ver detalle <ChevronRight size={17} aria-hidden="true" /></button>{action && <button type="button" onClick={() => handleTransition(draft, action)} disabled={busyId === draft.id} className="min-h-11 rounded-xl bg-[#174f46] px-4 text-sm font-bold text-white disabled:opacity-50">{busyId === draft.id ? 'Guardando…' : action.label}</button>}</div></article> })}</div>}

      {selected && <div className="fixed inset-0 z-50 bg-[#111827]/45" role="presentation" onMouseDown={(event) => { if (event.target === event.currentTarget) setSelected(null) }}><aside role="dialog" aria-modal="true" aria-labelledby="monthly-detail-title" className="absolute inset-y-0 right-0 w-full max-w-xl overflow-y-auto bg-[#f7faf8] p-5 shadow-2xl sm:p-7"><button ref={detailCloseRef} type="button" onClick={() => setSelected(null)} aria-label="Cerrar detalle del control mensual" className="absolute right-4 top-4 inline-flex h-11 w-11 items-center justify-center rounded-xl border border-[#d8dfdb] bg-white text-[#1f2933]"><X size={20} aria-hidden="true" /></button>{(() => { const summary = summaryFromDraft(selected); const action = actionFor(selected.status, capabilities.canManageSalary); const estimate = estimateDraftId === selected.id ? selectedEstimate : null; const estimateLoading = capabilities.canReadSalary && !estimate; return <><p className="text-xs font-semibold uppercase tracking-[0.14em] text-[#60706a]">Detalle del trabajador</p><h2 id="monthly-detail-title" className="mt-1 pr-14 text-2xl font-semibold">{summary.first_name} {summary.last_name}</h2><p className="mt-1 text-sm text-[#60706a]">{selected.period_start} — {selected.period_end}</p><div className="mt-6 grid gap-3 sm:grid-cols-2"><div className="rounded-2xl bg-white p-4"><p className="text-xs text-[#60706a]">Jornadas registradas</p><p className="mt-1 text-xl font-bold">{summary.days_with_activity ?? 0} días · {formatHours(summary.registered_seconds)}</p><p className="mt-2 text-xs text-[#60706a]">Días con entrada y tiempo entre fichajes, sin descontar pausas.</p></div><div className="rounded-2xl bg-white p-4"><p className="text-xs text-[#60706a]">Contrato</p><p className="mt-1 text-xl font-bold">{summary.contract_available ? 'Disponible' : 'Incompleto'}</p><p className="mt-2 text-xs text-[#60706a]">Origen: contrato</p></div></div><div className="mt-4 rounded-2xl bg-white p-4"><h3 className="font-semibold">Incidencias y correcciones</h3><p className="mt-2 text-sm text-[#60706a]">Pendientes: {summary.pending_corrections ?? 0} · Aprobadas: {summary.approved_corrections ?? 0}</p><p className="mt-2 text-xs text-[#60706a]">Los días sin fichaje se mantienen como «Sin registro» hasta que exista planificación o una incidencia revisada.</p></div>{capabilities.canReadSalary && <div className="mt-4 rounded-2xl bg-white p-4"><h3 className="font-semibold">Estimación</h3>{estimateLoading && <p role="status" className="mt-2 text-sm text-[#60706a]">Cargando referencia…</p>}{!estimateLoading && estimate && <><p className="mt-2 text-sm font-semibold text-[#174f46]">{estimate.label}</p>{estimate.available ? <><p className="mt-2 text-2xl font-bold">{Number(estimate.orientative_total).toFixed(2)} {estimate.currency}</p><p className="mt-1 text-xs text-[#60706a]">Referencia contractual: {Number(estimate.reference_amount).toFixed(2)} {estimate.currency} · Origen: contrato y ajustes manuales</p></> : <p className="mt-2 text-sm text-[#60706a]">{estimate.reason}</p>}</>}</div>}{!capabilities.canReadSalary && <div className="mt-4 rounded-2xl bg-white p-4"><h3 className="font-semibold">Estimación</h3><p className="mt-2 text-sm text-[#60706a]">No disponible para este perfil.</p></div>}<div className="mt-6 flex flex-wrap gap-2">{action && <button type="button" onClick={() => handleTransition(selected, action)} disabled={busyId === selected.id} className="min-h-11 rounded-xl bg-[#174f46] px-4 text-sm font-bold text-white disabled:opacity-50">{busyId === selected.id ? 'Guardando…' : action.label}</button>}<button type="button" onClick={() => setSelected(null)} className="min-h-11 rounded-xl border border-[#d8dfdb] bg-white px-4 text-sm font-bold text-[#174f46]">Cerrar</button></div></> })()}</aside></div>}

      {exportOpen && <div className="fixed inset-0 z-50 flex items-center justify-center bg-[#111827]/45 p-4" role="presentation" onMouseDown={(event) => { if (event.target === event.currentTarget) setExportOpen(false) }}><div role="dialog" aria-modal="true" aria-labelledby="monthly-export-title" className="w-full max-w-lg rounded-2xl bg-white p-6 shadow-2xl"><div className="flex items-start justify-between gap-4"><div><p className="text-xs font-semibold uppercase tracking-[0.14em] text-[#60706a]">Control mensual</p><h2 id="monthly-export-title" className="mt-1 text-xl font-semibold">Exportar {month}</h2></div><button type="button" aria-label="Cerrar exportación" onClick={() => setExportOpen(false)} className="inline-flex h-11 w-11 items-center justify-center rounded-xl border border-[#d8dfdb]"><X size={19} aria-hidden="true" /></button></div>{exportStatus === 'loading' && <p role="status" className="mt-5 text-sm text-[#60706a]">Preparando el resumen autorizado…</p>}{exportStatus !== 'loading' && exportStatus !== 'ready' && <p role="alert" className="mt-5 text-sm text-red-700">{exportStatus}</p>}{exportStatus === 'ready' && <><p className="mt-5 text-sm text-[#374151]">Se exportarán <strong>{exportRows.length}</strong> trabajadores; <strong>{exportRows.filter((row) => row.review_status === 'Revisado').length}</strong> están revisados. Los datos salariales solo aparecen si tu capacidad los autoriza.</p><ul className="mt-3 max-h-36 space-y-1 overflow-auto text-sm text-[#60706a]">{exportRows.filter((row) => row.warnings !== 'Sin advertencias').slice(0, 5).map((row) => <li key={row.worker_id}>⚠️ {row.worker}: {row.warnings}</li>)}</ul><p className="mt-4 rounded-xl bg-[#fff7e6] p-3 text-xs font-semibold text-[#7a4a00]">BORRADOR INTERNO — NO ES UNA NÓMINA</p><div className="mt-5 flex flex-wrap gap-2"><button type="button" onClick={() => downloadMonthlyControlCsv(exportRows, `control-mensual-${month}.csv`)} className="inline-flex min-h-11 items-center gap-2 rounded-xl border border-[#174f46] px-4 text-sm font-bold text-[#174f46]"><Download size={17} aria-hidden="true" />Descargar CSV</button><button type="button" onClick={() => downloadMonthlyControlPdf(exportRows, month, `control-mensual-${month}.pdf`)} className="inline-flex min-h-11 items-center gap-2 rounded-xl bg-[#174f46] px-4 text-sm font-bold text-white"><FileText size={17} aria-hidden="true" />Descargar PDF</button></div></>}</div></div>}
    </section>
  )
}

