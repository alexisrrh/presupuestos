import { useEffect, useRef, useState } from 'react'
import { ChevronDown, ChevronUp, Clock3, RotateCw, Square } from 'lucide-react'
import { madridWallTimeToIso, toMadridWallTime } from '../../utils/madridWallTime'

const time = new Intl.DateTimeFormat('es-ES', { hour: '2-digit', minute: '2-digit', timeZone: 'Europe/Madrid' })
const day = new Intl.DateTimeFormat('es-ES', { day: 'numeric', month: 'long', timeZone: 'Europe/Madrid' })
const formatTime = (value) => time.format(new Date(value))
const pad = (value) => String(value).padStart(2, '0')
const primary = 'employee-clock-action flex min-h-14 w-full items-center justify-center gap-2 rounded-xl bg-[var(--brand-orange)] px-4 text-base font-bold text-[#101a24] transition hover:bg-[var(--brand-orange-hover)] focus-visible:ring-2 focus-visible:ring-[var(--brand-navy)] focus-visible:ring-offset-2 disabled:opacity-60'

function TimeWheel({ label, value, max, onChange, disabled }) {
  const dial = useRef(null)
  const drag = useRef(null)
  const step = (amount) => (value + amount + max + 1) % (max + 1)
  useEffect(() => {
    const wheel = dial.current
    if (!wheel || disabled) return
    const onWheel = (event) => {
      if (!event.deltaY) return
      event.preventDefault()
      onChange((value + (event.deltaY > 0 ? 1 : -1) + max + 1) % (max + 1))
    }
    wheel.addEventListener('wheel', onWheel, { passive: false })
    return () => wheel.removeEventListener('wheel', onWheel)
  }, [value, max, onChange, disabled])
  const down = (event) => {
    if (disabled || event.button !== 0) return
    drag.current = { pointerId: event.pointerId, y: event.clientY, value }
    event.currentTarget.setPointerCapture(event.pointerId)
  }
  const move = (event) => {
    const start = drag.current
    if (disabled || start?.pointerId !== event.pointerId) return
    const amount = Math.trunc((start.y - event.clientY) / 22)
    const next = ((start.value + amount) % (max + 1) + max + 1) % (max + 1)
    if (next !== value) onChange(next)
  }
  const key = (event) => {
    if (disabled || !['ArrowUp', 'ArrowDown', 'Home', 'End'].includes(event.key)) return
    event.preventDefault()
    onChange(event.key === 'Home' ? 0 : event.key === 'End' ? max : step(event.key === 'ArrowUp' ? 1 : -1))
  }
  return <div className="grid min-w-0 justify-items-center text-[var(--brand-navy)]">
    <button type="button" aria-label={`Subir ${label.toLowerCase()}`} disabled={disabled} onClick={() => onChange(step(1))} className="grid size-11 place-items-center rounded-lg hover:bg-slate-100"><ChevronUp size={18} aria-hidden="true" /></button>
    <div ref={dial} role="spinbutton" aria-label={label} aria-valuenow={value} aria-valuemin={0} aria-valuemax={max} aria-disabled={disabled}
      tabIndex={disabled ? -1 : 0} onKeyDown={key} onPointerDown={down} onPointerMove={move}
      onPointerUp={() => { drag.current = null }} onPointerCancel={() => { drag.current = null }} onLostPointerCapture={() => { drag.current = null }}
      className="grid w-full min-w-0 touch-none select-none place-items-center rounded-xl border border-[var(--brand-border)] bg-[var(--brand-muted)] py-2 text-4xl font-bold leading-none tabular-nums focus-visible:ring-2 focus-visible:ring-[var(--brand-navy)]">
      {pad(value)}
    </div>
    <button type="button" aria-label={`Bajar ${label.toLowerCase()}`} disabled={disabled} onClick={() => onChange(step(-1))} className="grid size-11 place-items-center rounded-lg hover:bg-slate-100"><ChevronDown size={18} aria-hidden="true" /></button>
    <span aria-hidden="true" className="text-xs font-medium text-slate-600">{label}</span>
  </div>
}

export default function ClockCard({ state, status, message, now, onClock, onRefresh, declaredEntry }) {
  const [picked, setPicked] = useState(null)
  const [reason, setReason] = useState('')
  const [formError, setFormError] = useState('')
  const unknown = status === 'error' || status === 'uncertain'
  if (unknown || status === 'forbidden') {
    return <section role="alert" className="space-y-3 rounded-2xl border border-[var(--brand-border)] bg-white p-5 text-[var(--brand-navy)]">
      <h2 className="font-bold">{unknown ? 'No pudimos comprobar el fichaje' : 'Fichaje no disponible'}</h2>
      <p className="text-sm text-slate-600">{message}</p>
      {unknown && <button type="button" onClick={onRefresh} className="inline-flex min-h-11 items-center gap-2 rounded-xl bg-[var(--brand-navy)] px-4 font-semibold text-white"><RotateCw size={17} aria-hidden="true" />Comprobar estado</button>}
    </section>
  }
  if (!state || status === 'loading') return <p role="status" className="rounded-2xl border border-[var(--brand-border)] bg-white p-5 text-sm text-slate-600">Comprobando tu jornada…</p>

  const open = state.session_status === 'open'
  const pending = status === 'sending'
  const started = open && (declaredEntry?.proposed_clock_in_at || state.clock_in_at)
  const earlierDay = started && day.format(new Date(started)) !== day.format(new Date(now))
  const madridNow = toMadridWallTime(now)
  const scope = `${madridNow.slice(0, 10)}:${open ? state.session_id : 'entrada'}`
  const currentTime = madridNow.slice(11)
  const selected = picked?.scope === scope ? picked.time : currentTime
  const adjusted = selected !== currentTime
  const future = selected > currentTime
  const [hours, minutes] = selected.split(':').map(Number)
  const label = open ? 'Hora de salida' : 'Hora de entrada'

  function change(h, m) {
    setPicked({ scope, time: `${pad(h)}:${pad(m)}` })
    setFormError('')
  }

  function reset() { setPicked(null); setReason(''); setFormError('') }

  async function submit(event) {
    event.preventDefault()
    if (status !== 'ready') return
    setFormError('')
    if (future) return
    let declaration = null
    if (adjusted) {
      if (reason.trim().length < 3) { setFormError('Añade un motivo breve.'); return }
      let at
      try { at = madridWallTimeToIso(`${madridNow.slice(0, 10)}T${selected}`) }
      catch (error) { setFormError(error.message); return }
      if (open && started && Date.parse(at) < Date.parse(started)) {
        setFormError('La salida no puede ser anterior a la entrada.')
        return
      }
      declaration = { [open ? 'endedAt' : 'startedAt']: at, reason: reason.trim() }
    }
    if (await onClock(declaration)) reset()
  }

  return <section aria-label="Estado del fichaje" className="rounded-3xl border border-[var(--brand-border)] bg-white p-5 shadow-sm sm:p-6">
    <span className={`inline-flex items-center gap-2 rounded-full px-3 py-1.5 text-xs font-bold ${open ? 'bg-[#e6f4ec] text-[#185638]' : 'bg-[var(--brand-muted)] text-[var(--brand-navy)]'}`}>
      <span aria-hidden="true" className="size-2 rounded-full bg-current" />{open ? 'Jornada en curso' : 'Sin fichar'}
    </span>
    {started && <div className="mt-4">
      <p className="text-sm font-medium text-slate-600">Hora de entrada</p>
      <p className="mt-0.5 text-3xl font-bold leading-none tabular-nums">{formatTime(started)}{earlierDay && <span className="ml-2 text-sm font-medium">{day.format(new Date(started))}</span>}</p>
      {declaredEntry && <p className="mt-2 rounded-lg bg-amber-50 p-2 text-sm text-amber-900">Registrada a las {formatTime(declaredEntry.declared_entry_recorded_at)}. Hora declarada pendiente de revisión.</p>}
    </div>}
    <form onSubmit={submit} className="mt-4 space-y-3">
      <fieldset className="min-w-0">
        <legend className="font-bold">{label}</legend>
        <p className="mt-1 text-sm text-slate-600">Hora peninsular. Si fichas tarde, ajusta la hora real.</p>
        <div className="mx-auto mt-1 grid max-w-56 grid-cols-[minmax(0,1fr)_auto_minmax(0,1fr)] items-center gap-2">
          <TimeWheel label="Horas" value={hours} max={23} disabled={pending} onChange={(h) => change(h, minutes)} />
          <span aria-hidden="true" className="pb-5 text-3xl font-bold">:</span>
          <TimeWheel label="Minutos" value={minutes} max={59} disabled={pending} onChange={(m) => change(hours, m)} />
        </div>
      </fieldset>
      {adjusted && <>
        <button type="button" disabled={pending} onClick={reset} className="min-h-11 text-sm font-semibold underline">Usar la hora actual</button>
        {!future && <label className="block text-sm font-semibold">Motivo del ajuste
          <input required minLength={3} maxLength={500} value={reason} onChange={(e) => setReason(e.target.value)} placeholder="Por ejemplo: olvidé fichar" className="mt-1 block min-h-11 w-full min-w-0 rounded-lg border border-[var(--brand-border)] px-3" />
        </label>}
      </>}
      {(future || formError) && <p role="alert" className="text-sm font-medium text-red-700">{future ? 'No puedes fichar con una hora futura.' : formError}</p>}
      <button type="submit" disabled={status !== 'ready' || future} className={primary}>
        {open ? <Square size={18} aria-hidden="true" /> : <Clock3 size={20} aria-hidden="true" />}
        {pending ? 'Registrando…' : open ? 'Fichar salida' : 'Fichar entrada'}
      </button>
    </form>
    {message && status === 'ready' && <p role="status" className="mt-3 text-sm font-medium text-[var(--brand-navy)]">{message}</p>}
  </section>
}
