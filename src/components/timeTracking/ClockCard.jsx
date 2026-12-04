import { Clock3, RotateCw, Square } from 'lucide-react'

const time = new Intl.DateTimeFormat('es-ES', { hour: '2-digit', minute: '2-digit', timeZone: 'Europe/Madrid' })
const day = new Intl.DateTimeFormat('es-ES', { day: 'numeric', month: 'long', timeZone: 'Europe/Madrid' })
const formatTime = (value) => time.format(new Date(value))

export default function ClockCard({ state, status, message, now, onClock, onRefresh }) {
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
  const total = open && state.clock_in_at ? Math.max(0, Math.floor((now - new Date(state.clock_in_at).getTime()) / 60_000)) : 0
  const hours = String(Math.floor(total / 60)).padStart(2, '0')
  const minutes = String(total % 60).padStart(2, '0')
  const started = open && state.clock_in_at
  const earlierDay = started && day.format(new Date(state.clock_in_at)) !== day.format(new Date(now))
  return (
    <section aria-label="Estado del fichaje" className="rounded-3xl border border-[var(--brand-border)] bg-white p-5 shadow-sm sm:p-6">
      <span className={`inline-flex items-center gap-2 rounded-full px-3 py-1.5 text-xs font-bold ${open ? 'bg-[#e6f4ec] text-[#185638]' : 'bg-[var(--brand-muted)] text-[var(--brand-navy)]'}`}>
        <span aria-hidden="true" className="size-2 rounded-full bg-current" />{open ? 'Jornada en curso' : 'Sin fichar'}
      </span>
      <p className="mt-5 text-sm font-medium text-slate-600">Tiempo desde la entrada</p>
      <p className="mt-1 text-[3.1rem] leading-none font-bold tracking-tight text-[var(--brand-navy)] tabular-nums" role="timer" aria-label={`${Number(hours)} horas y ${Number(minutes)} minutos`}>{hours}:{minutes}</p>
      <p className="mt-2 text-sm text-slate-600">{started ? <>Entrada registrada a las <strong>{formatTime(state.clock_in_at)}</strong>{earlierDay ? ` · ${day.format(new Date(state.clock_in_at))}` : ''}</> : 'El contador empieza al fichar.'}</p>
      <button type="button" onClick={onClock} disabled={status !== 'ready'} className="employee-clock-action mt-6 flex min-h-14 w-full items-center justify-center gap-2 rounded-xl bg-[var(--brand-orange)] px-4 text-base font-bold text-[#101a24] transition hover:bg-[var(--brand-orange-hover)] focus-visible:ring-2 focus-visible:ring-[var(--brand-navy)] focus-visible:ring-offset-2 disabled:opacity-60">
        {open ? <Square size={18} aria-hidden="true" /> : <Clock3 size={20} aria-hidden="true" />}
        {pending ? 'Registrando…' : open ? 'Fichar salida' : 'Fichar entrada'}
      </button>
      {message && status === 'ready' && <p role="status" className="mt-3 text-sm font-medium text-[var(--brand-navy)]">{message}</p>}
    </section>
  )
}
