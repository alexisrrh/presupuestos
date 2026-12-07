import { useState } from 'react'
import { Clock3, RotateCw, Square } from 'lucide-react'
import { madridWallTimeToIso, toMadridWallTime } from '../../utils/madridWallTime'

const time = new Intl.DateTimeFormat('es-ES', { hour: '2-digit', minute: '2-digit', timeZone: 'Europe/Madrid' })
const day = new Intl.DateTimeFormat('es-ES', { day: 'numeric', month: 'long', timeZone: 'Europe/Madrid' })
const formatTime = (value) => time.format(new Date(value))
const primary = 'employee-clock-action flex min-h-14 w-full items-center justify-center gap-2 rounded-xl bg-[var(--brand-orange)] px-4 text-base font-bold text-[#101a24] transition hover:bg-[var(--brand-orange-hover)] focus-visible:ring-2 focus-visible:ring-[var(--brand-navy)] focus-visible:ring-offset-2 disabled:opacity-60'

export default function ClockCard({ state, status, message, now, onClock, onRefresh, declaredEntry }) {
  const [showDeclaration, setShowDeclaration] = useState(false)
  const [enteredTime, setEnteredTime] = useState('')
  const [reason, setReason] = useState('')
  const [formError, setFormError] = useState('')
  const unknown = status === 'error' || status === 'uncertain'
  if (unknown || status === 'forbidden') {
    return (
      <section role="alert" className="space-y-3 rounded-2xl border border-[var(--brand-border)] bg-white p-5 text-[var(--brand-navy)]">
        <h2 className="font-bold">{unknown ? 'No pudimos comprobar el fichaje' : 'Fichaje no disponible'}</h2>
        <p className="text-sm text-slate-600">{message}</p>
        {unknown && <button type="button" onClick={onRefresh} className="inline-flex min-h-11 items-center gap-2 rounded-xl bg-[var(--brand-navy)] px-4 font-semibold text-white"><RotateCw size={17} aria-hidden="true" />Comprobar estado</button>}
      </section>
    )
  }
  if (!state || status === 'loading') {
    return <p role="status" className="rounded-2xl border border-[var(--brand-border)] bg-white p-5 text-sm text-slate-600">Comprobando tu jornada…</p>
  }

  const open = state.session_status === 'open'
  const pending = status === 'sending'
  const started = open && (declaredEntry?.proposed_clock_in_at || state.clock_in_at)
  const total = started ? Math.max(0, Math.floor((now - new Date(started).getTime()) / 60_000)) : 0
  const hours = String(Math.floor(total / 60)).padStart(2, '0')
  const minutes = String(total % 60).padStart(2, '0')
  const earlierDay = started && day.format(new Date(started)) !== day.format(new Date(now))
  const madridNow = toMadridWallTime(now)
  const currentTime = madridNow.slice(11)
  const declaring = showDeclaration && !open

  function resetForm() {
    setShowDeclaration(false)
    setEnteredTime('')
    setReason('')
    setFormError('')
  }

  async function declare(event) {
    event.preventDefault()
    if (status !== 'ready') return
    setFormError('')
    if (!enteredTime || enteredTime >= currentTime || reason.trim().length < 3) {
      setFormError('Indica una hora anterior de hoy y un motivo.')
      return
    }
    let startedAt
    try { startedAt = madridWallTimeToIso(`${madridNow.slice(0, 10)}T${enteredTime}`) }
    catch (error) { setFormError(error.message); return }
    const result = await onClock({ startedAt, reason: reason.trim() })
    if (result) resetForm()
  }

  return (
    <section aria-label="Estado del fichaje" className="rounded-3xl border border-[var(--brand-border)] bg-white p-5 shadow-sm sm:p-6">
      <span className={`inline-flex items-center gap-2 rounded-full px-3 py-1.5 text-xs font-bold ${open ? 'bg-[#e6f4ec] text-[#185638]' : 'bg-[var(--brand-muted)] text-[var(--brand-navy)]'}`}>
        <span aria-hidden="true" className="size-2 rounded-full bg-current" />{open ? 'Jornada en curso' : 'Sin fichar'}
      </span>
      <p className="mt-5 text-sm font-medium text-slate-600">{open ? (declaredEntry ? 'Tiempo desde la entrada declarada' : 'Tiempo desde la entrada') : 'Hora actual · España peninsular'}</p>
      <p className="mt-1 text-[3.1rem] leading-none font-bold tracking-tight text-[var(--brand-navy)] tabular-nums" role={open ? 'timer' : undefined} aria-label={open ? `${Number(hours)} horas y ${Number(minutes)} minutos` : undefined}>{open ? `${hours}:${minutes}` : currentTime}</p>
      {started && <p className="mt-2 text-sm text-slate-600">{declaredEntry ? 'Entrada declarada a las' : 'Entrada registrada a las'} <strong>{formatTime(started)}</strong>{earlierDay ? ` · ${day.format(new Date(started))}` : ''}</p>}
      {declaredEntry && open && <p className="mt-2 rounded-lg bg-amber-50 p-2 text-sm text-amber-900">Registrada a las {formatTime(declaredEntry.declared_entry_recorded_at)}. Hora declarada pendiente de revisión.</p>}
      {!declaring && <>
        <button type="button" onClick={() => onClock()} disabled={status !== 'ready'} className={`mt-6 ${primary}`}>
          {open ? <Square size={18} aria-hidden="true" /> : <Clock3 size={20} aria-hidden="true" />}
          {pending ? 'Registrando…' : open ? 'Fichar salida' : 'Fichar entrada ahora'}
        </button>
        {!open && <button type="button" onClick={() => setShowDeclaration(true)} disabled={status !== 'ready'} className="mt-3 min-h-11 w-full rounded-xl border border-[var(--brand-border)] px-4 text-sm font-bold disabled:opacity-60">Ya empecé antes</button>}
      </>}
      {declaring && <form onSubmit={declare} className="mt-5 space-y-3 rounded-xl border border-[var(--brand-border)] p-3 sm:p-4">
        <label className="block text-sm font-semibold">Hora real de entrada de hoy
          <input type="time" required value={enteredTime} onChange={(e) => setEnteredTime(e.target.value)} className="mt-1 block min-h-11 w-full min-w-0 rounded-lg border border-[var(--brand-border)] px-3" />
        </label>
        <label className="block text-sm font-semibold">Motivo
          <input required minLength={3} maxLength={500} value={reason} onChange={(e) => setReason(e.target.value)} placeholder="Por ejemplo: olvidé fichar al llegar" className="mt-1 block min-h-11 w-full min-w-0 rounded-lg border border-[var(--brand-border)] px-3" />
        </label>
        <p className="text-sm text-slate-600">Puedes seguir con tu jornada. Administración revisará la diferencia.</p>
        {formError && <p role="alert" className="text-sm font-medium text-red-700">{formError}</p>}
        <button type="submit" disabled={status !== 'ready'} className={primary}>{pending ? 'Registrando…' : 'Registrar entrada'}</button>
        <button type="button" disabled={pending} onClick={resetForm} className="min-h-11 text-sm font-semibold underline">Cancelar</button>
      </form>}
      {message && status === 'ready' && <p role="status" className="mt-3 text-sm font-medium text-[var(--brand-navy)]">{message}</p>}
    </section>
  )
}
