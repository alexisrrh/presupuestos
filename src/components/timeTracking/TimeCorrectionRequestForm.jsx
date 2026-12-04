import { useCallback, useEffect, useMemo, useRef, useState } from 'react'
import { createTimeCorrectionService, TimeCorrectionError } from '../../services/timeTracking/timeCorrectionService'
import StatusBadge from './StatusBadge'

import { madridWallTimeToIso, toMadridWallTime } from '../../utils/madridWallTime'

const kindLabels = { entry_forgotten: 'Entrada olvidada', exit_forgotten: 'Salida olvidada', time_correction: 'Corregir una hora', full_day_forgotten: 'Jornada completa olvidada' }
function formatDateTime(value) { return value ? new Intl.DateTimeFormat('es-ES', { dateStyle: 'medium', timeStyle: 'short', timeZone: 'Europe/Madrid' }).format(new Date(value)) : '—' }

export default function TimeCorrectionRequestForm({ workerId, history = [], initialPreset = null, initiallyOpen = false }) {
  const [open, setOpen] = useState(initiallyOpen)
  const [step, setStep] = useState(initialPreset?.sessionId ? 2 : 1)
  const [kind, setKind] = useState(initialPreset?.kind || 'entry_forgotten')
  const [sessionId, setSessionId] = useState(initialPreset?.sessionId || '')
  const [clockIn, setClockIn] = useState(toMadridWallTime(initialPreset?.clockInAt))
  const [clockOut, setClockOut] = useState('')
  const [reason, setReason] = useState('')
  const [requests, setRequests] = useState([])
  const [status, setStatus] = useState('idle')
  const [message, setMessage] = useState('')
  const sending = useRef(false)
  const linkedEntry = kind === 'exit_forgotten' && sessionId
    ? (initialPreset?.sessionId === sessionId ? initialPreset.clockInAt : null) || history.find((session) => session.session_id === sessionId)?.clock_in_at
    : null
  const needsExit = kind === 'exit_forgotten' || kind === 'full_day_forgotten'
  const getTimes = () => {
    const clockInAt = linkedEntry || madridWallTimeToIso(clockIn)
    const clockOutAt = madridWallTimeToIso(clockOut)
    if (!clockInAt) throw new Error('Indica la hora de entrada.')
    if (needsExit && !clockOutAt) throw new Error('Indica la hora real de salida.')
    if (clockOutAt && Date.parse(clockOutAt) < Date.parse(clockInAt)) throw new Error('La salida no puede ser anterior a la entrada.')
    if (Date.parse(clockInAt) > Date.now() || (clockOutAt && Date.parse(clockOutAt) > Date.now())) throw new Error('Indica una hora que ya haya pasado.')
    return { clockInAt, clockOutAt }
  }
  const service = useMemo(() => createTimeCorrectionService(), [])

  const load = useCallback(async () => {
    try { setRequests(await service.mine()) } catch (error) { setMessage(error.message) }
  }, [service])
  useEffect(() => { if (workerId) queueMicrotask(load) }, [load, workerId])

  const submit = async (event) => {
    event.preventDefault()
    if (step !== 4 || status === 'ready' || status === 'uncertain' || sending.current) return
    sending.current = true
    setStatus('sending'); setMessage('')
    try {
      await service.submit({ workerId, workSessionId: sessionId || null, kind, ...getTimes(), reason })
      setStatus('ready'); setMessage('Solicitud enviada para revisión.'); setOpen(false); await load()
    } catch (error) {
      const mapped = error instanceof TimeCorrectionError ? error : new TimeCorrectionError('UNKNOWN', 'No se pudo enviar la solicitud.')
      setStatus(mapped.code === 'UNCERTAIN' ? 'uncertain' : 'error'); setMessage(error.message || mapped.message)
    } finally { sending.current = false }
  }

  const openWizard = () => {
    setOpen(true); setStep(1); setMessage(''); setStatus('idle')
    setKind('entry_forgotten'); setSessionId(''); setClockIn(''); setClockOut(''); setReason('')
  }
  const closeWizard = () => { setOpen(false); setStep(1) }
  const nextStep = () => {
    if (step === 2) {
      try { getTimes() } catch (error) { setMessage(error.message); return }
    }
    if (step === 3 && reason.trim().length < 3) { setMessage('Añade un motivo breve para continuar.'); return }
    setMessage(''); setStep((current) => Math.min(4, current + 1))
  }
  const previousStep = () => { setMessage(''); setStep((current) => Math.max(1, current - 1)) }

  return <section className="rounded-3xl border border-[#e5ebe7] bg-white p-5 shadow-sm" aria-labelledby="correction-request-title">
    <div className="flex items-start justify-between gap-3"><div><p className="text-xs font-semibold uppercase tracking-[0.14em] text-[#60706a]">Asistente</p><p id="correction-request-title" className="mt-1 text-lg font-semibold">Fichaje olvidado</p><p className="mt-1 text-sm text-[#60706a]">Te guiamos paso a paso, sin modificar tu jornada directamente.</p></div><button type="button" onClick={open ? closeWizard : openWizard} disabled={status === 'sending' || status === 'uncertain'} className="min-h-11 rounded-xl bg-[var(--brand-navy)] px-4 text-sm font-bold text-white">{open ? 'Cerrar' : 'Solicitar'}</button></div>
    {open && <form className="mt-5 space-y-5 border-t border-[#edf0ee] pt-5" onSubmit={submit}>
      <div className="flex items-center justify-between gap-3"><p className="text-xs font-bold uppercase tracking-[0.14em] text-[var(--brand-navy)]">Paso {step} de 4</p><div className="flex gap-1" aria-label={`Progreso: paso ${step} de 4`}>{[1, 2, 3, 4].map((item) => <span key={item} className={`h-2 w-8 rounded-full ${item <= step ? 'bg-[var(--brand-orange)]' : 'bg-[#d8dfdb]'}`} />)}</div></div>
      {step === 1 && <div className="rounded-2xl bg-[#f8faf9] p-4"><h3 className="text-base font-semibold text-[var(--brand-navy)]">¿Qué ocurrió?</h3><p className="mt-1 text-sm text-[#60706a]">Selecciona el tipo de incidencia y, si existe, la jornada relacionada.</p><label className="mt-4 block text-sm font-medium">Tipo<select value={kind} onChange={(event) => setKind(event.target.value)} className="mt-1 min-h-11 w-full rounded-lg border border-[#d8dfdb] bg-white px-3"><option value="entry_forgotten">Entrada olvidada</option><option value="exit_forgotten">Salida olvidada</option><option value="time_correction">Corregir una hora</option><option value="full_day_forgotten">Jornada completa olvidada</option></select></label><label className="mt-3 block text-sm font-medium">Jornada relacionada (opcional)<select value={sessionId} onChange={(event) => setSessionId(event.target.value)} className="mt-1 min-h-11 w-full rounded-lg border border-[#d8dfdb] bg-white px-3"><option value="">Sin jornada relacionada</option>{history.map((session) => <option key={session.session_id} value={session.session_id}>{formatDateTime(session.clock_in_at)} · {session.session_status === 'open' ? 'abierta' : 'cerrada'}</option>)}</select></label></div>}
      {step === 2 && <div className="rounded-2xl bg-[#f8faf9] p-4"><h3 className="text-base font-semibold text-[var(--brand-navy)]">Indica la hora</h3><p className="mt-1 text-sm text-[#60706a]">Usa la fecha y hora local de España peninsular. Si es una salida olvidada de una jornada registrada, se conserva su entrada original.</p><label className="mt-4 block text-sm font-medium">Entrada propuesta<input required readOnly={Boolean(linkedEntry)} type="datetime-local" value={linkedEntry ? toMadridWallTime(linkedEntry) : clockIn} onChange={(event) => setClockIn(event.target.value)} className="mt-1 min-h-11 w-full rounded-lg border border-[#d8dfdb] bg-white px-3" /></label><label className="mt-3 block text-sm font-medium">{needsExit ? 'Salida propuesta' : 'Salida propuesta (opcional)'}<input required={needsExit} type="datetime-local" value={clockOut} onChange={(event) => setClockOut(event.target.value)} className="mt-1 min-h-11 w-full rounded-lg border border-[#d8dfdb] bg-white px-3" /></label></div>}
      {step === 3 && <div className="rounded-2xl bg-[#f8faf9] p-4"><h3 className="text-base font-semibold text-[var(--brand-navy)]">Añade un motivo</h3><p className="mt-1 text-sm text-[#60706a]">Ayuda a la administración a resolverlo rápidamente.</p><label className="mt-4 block text-sm font-medium">Motivo<textarea required minLength={3} maxLength={500} value={reason} onChange={(event) => setReason(event.target.value)} className="mt-1 min-h-28 w-full rounded-lg border border-[#d8dfdb] bg-white p-3" placeholder="Cuéntanos brevemente qué ocurrió" /></label></div>}
      {step === 4 && <div className="rounded-2xl bg-[#f8faf9] p-4"><h3 className="text-base font-semibold text-[var(--brand-navy)]">Revisa antes de enviar</h3><dl className="mt-4 space-y-2 text-sm"><div className="flex justify-between gap-3"><dt className="text-[#60706a]">Incidencia</dt><dd className="font-semibold">{kindLabels[kind]}</dd></div><div className="flex justify-between gap-3"><dt className="text-[#60706a]">Entrada</dt><dd className="font-semibold">{(linkedEntry ? toMadridWallTime(linkedEntry) : clockIn) || '—'}</dd></div><div className="flex justify-between gap-3"><dt className="text-[#60706a]">Salida</dt><dd className="font-semibold">{clockOut || '—'}</dd></div><div><dt className="text-[#60706a]">Motivo</dt><dd className="mt-1 rounded-lg bg-white p-3">{reason}</dd></div></dl></div>}
      <div className="flex gap-2"><button type="button" onClick={(event) => { event.preventDefault(); previousStep() }} disabled={step === 1 || status === 'sending' || status === 'uncertain'} className="min-h-12 flex-1 rounded-xl border border-[#d8dfdb] px-4 font-semibold text-[var(--brand-navy)] disabled:opacity-40">Atrás</button>{step < 4 ? <button type="button" onClick={(event) => { event.preventDefault(); nextStep() }} className="min-h-12 flex-1 rounded-xl bg-[var(--brand-navy)] px-4 font-bold text-white">Continuar</button> : <button type="submit" disabled={status === 'sending' || status === 'ready' || status === 'uncertain'} className="min-h-12 flex-1 rounded-xl bg-[var(--brand-orange)] px-4 font-bold text-[#101a24] disabled:opacity-50">{status === 'sending' ? 'Enviando…' : status === 'ready' ? 'Solicitud enviada' : 'Enviar solicitud'}</button>}</div>
    </form>}
    {message && <p role={['error', 'uncertain'].includes(status) ? 'alert' : 'status'} className="mt-3 text-sm text-[#60706a]">{message}</p>}
    <div className="mt-5 border-t border-[#edf0ee] pt-4"><div className="flex items-center justify-between gap-3"><h3 className="text-sm font-semibold">Mis solicitudes</h3><span className="text-xs text-[#60706a]">{requests.length} {requests.length === 1 ? 'registrada' : 'registradas'}</span></div>{requests.length === 0 ? <p className="mt-3 rounded-xl bg-[#f8faf9] p-3 text-sm text-[#60706a]">No hay solicitudes todavía.</p> : <ul className="mt-3 space-y-2 text-sm">{requests.slice(0, 5).map((request) => <li key={request.id} className="flex items-center justify-between gap-3 rounded-xl border border-[#edf0ee] p-3"><div><p className="font-semibold">{kindLabels[request.kind] || request.kind}</p><p className="text-xs text-slate-600">{request.proposed_clock_out_at ? `Salida solicitada: ${formatDateTime(request.proposed_clock_out_at)}` : `Entrada solicitada: ${formatDateTime(request.proposed_clock_in_at)}`}</p>{request.created_at && <p className="text-xs text-slate-600">Enviada: {formatDateTime(request.created_at)}</p>}</div><StatusBadge status={request.status} /></li>)}</ul>}</div>
  </section>
}
