import { useState } from 'react'
import { Bell, Mail } from 'lucide-react'
import { previewTimeClockReminders } from '../../services/supabase/timeClockReminderService'
import { asReminderDraft, clockDateLabel, getReminderWindow, madridDay } from '../../utils/timeClockReminders'

const emailLabels = { missing: 'Sin correo registrado', invalid: 'Correo a revisar', shared: 'Correo compartido: revisa la ficha' }
const listDays = days => days.map(clockDateLabel).join(', ')

export default function ClockRemindersPanel({ organizationId }) {
  const [dates, setDates] = useState(getReminderWindow)
  const [rows, setRows] = useState(null)
  const [loading, setLoading] = useState(false)
  const [selected, setSelected] = useState(null)
  const [error, setError] = useState('')
  const [today, setToday] = useState(madridDay)
  const update = (key, value) => {
    setDates(current => ({ ...current, [key]: value }))
    setRows(null); setSelected(null); setError('')
  }

  async function prepare(event) {
    event.preventDefault()
    if (loading) return
    const time = madridDay()
    if (!dates.deadline || dates.deadline < time || !dates.from || !dates.to || dates.from > dates.to || dates.to >= time) {
      setError('El periodo debe haber terminado y la fecha límite no puede haber pasado.')
      return
    }
    setLoading(true); setError(''); setSelected(null); setRows(null); setToday(time)
    try { setRows(await previewTimeClockReminders(organizationId, dates)) }
    catch (problem) { setError(problem.message || 'No se pudieron preparar los recordatorios.') }
    finally { setLoading(false) }
  }

  const withDraft = rows?.filter(row => asReminderDraft(row, dates, today)) || []
  const needsEmail = rows?.filter(row => row.email_status !== 'valid') || []
  const visible = rows?.filter(row => row.missing_dates.length || row.incomplete_dates.length || row.email_status !== 'valid' || row.unknown_days || !row.access_enabled)
  const draft = selected && asReminderDraft(selected, dates, today)

  return (
    <details className="rounded-2xl border border-slate-200 bg-white p-4">
      <summary className="cursor-pointer rounded-lg py-2 font-bold text-[var(--brand-navy)]"><Bell size={17} className="mr-2 inline align-text-bottom" aria-hidden="true" />Recordatorios de fichaje</summary>
      <p className="mb-4 text-sm text-slate-600">Revisa a quién le falta fichar y quién no tiene correo. Obtén un borrador individual para revisar. No se envían correos automáticos.</p>
      <form aria-label="Preparar recordatorios de fichaje" onSubmit={prepare}>
        <fieldset disabled={loading} className="grid gap-3 sm:grid-cols-3">
          <label className="text-sm font-semibold">Desde<input required type="date" value={dates.from} onChange={event => update('from', event.target.value)} className="mt-1 min-h-11 w-full rounded-lg border p-2" /></label>
          <label className="text-sm font-semibold">Hasta<input required type="date" value={dates.to} onChange={event => update('to', event.target.value)} className="mt-1 min-h-11 w-full rounded-lg border p-2" /></label>
          <label className="text-sm font-semibold">Fecha límite para revisar<input required type="date" value={dates.deadline} min={today} onChange={event => update('deadline', event.target.value)} className="mt-1 min-h-11 w-full rounded-lg border p-2" /></label>
        </fieldset>
        <button type="submit" disabled={loading} className="mt-3 min-h-11 rounded-xl bg-[var(--brand-navy)] px-4 font-bold text-white disabled:opacity-50">{loading ? 'Comprobando…' : 'Preparar recordatorios'}</button>
      </form>
      {error && <p role="alert" className="mt-3 rounded-xl bg-red-50 p-3 text-red-800">{error}</p>}
      {rows && <div className="mt-4 space-y-3">
        <p role="status" className="text-sm font-semibold">{withDraft.length} {withDraft.length === 1 ? 'borrador disponible' : 'borradores disponibles'} · {needsEmail.length} {needsEmail.length === 1 ? 'ficha' : 'fichas'} con correo sin registrar o por revisar</p>
        {!visible?.length && <p className="text-sm text-slate-600">No hay incidencias ni contactos pendientes en el periodo revisado.</p>}
        {visible?.map(row => {
          const canDraft = Boolean(asReminderDraft(row, dates, today))
          return <article key={row.worker_id} className="flex flex-wrap items-start justify-between gap-2 rounded-xl border border-slate-200 p-3">
            <div className="min-w-0 break-words">
              <h3 className="font-bold">{row.first_name} {row.last_name}</h3>
              {!!row.missing_dates.length && <p className="text-sm">Sin fichaje en día planificado: {listDays(row.missing_dates)}</p>}
              {!!row.incomplete_dates.length && <p className="text-sm">Falta salida: {listDays(row.incomplete_dates)}</p>}
              {!!row.unknown_days && <p className="text-sm text-slate-600">{row.unknown_days} días sin calendario verificado; no se consideran faltas.</p>}
              {!row.access_enabled && <p className="text-sm text-slate-600">Activa el acceso desde Trabajadores antes de pedir la corrección.</p>}
              {emailLabels[row.email_status] && <p className="text-sm font-semibold text-amber-900">{emailLabels[row.email_status]}. Completa el contacto desde Trabajadores.</p>}
            </div>
            {canDraft && <button type="button" className="min-h-11 rounded-xl border px-3 text-sm font-bold" onClick={() => setSelected(row)}>Ver borrador</button>}
          </article>
        })}
      </div>}
      {draft && <section className="mt-4 space-y-2 rounded-xl border border-slate-200 bg-slate-50 p-4" aria-label="Borrador de correo">
        <h3 className="font-bold">{draft.subject}</h3>
        <p className="break-all text-sm">Para: {draft.recipient}</p>
        <p className="whitespace-pre-line text-sm">{draft.body}</p>
        <div className="flex flex-wrap items-center gap-2">
          <a className="inline-flex min-h-11 items-center gap-2 rounded-xl bg-[var(--brand-navy)] px-3 text-sm font-bold text-white" href={draft.uri}><Mail size={16} aria-hidden="true" />Abrir borrador en correo</a>
          <button type="button" className="min-h-11 px-3 text-sm font-bold" onClick={() => setSelected(null)}>Cerrar borrador</button>
        </div>
      </section>}
    </details>
  )
}
