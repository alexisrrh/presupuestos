import { useCallback, useEffect, useMemo, useState } from 'react'
import { createTimeCorrectionService, TimeCorrectionError } from '../../services/timeTracking/timeCorrectionService'
import StatusBadge from './StatusBadge'

function toIso(value) { return value ? new Date(value).toISOString() : null }
function formatDate(value) { return value ? new Intl.DateTimeFormat('es-ES', { dateStyle: 'medium', timeZone: 'Europe/Madrid' }).format(new Date(value)) : '—' }

export default function TimeCorrectionRequestForm({ workerId, history = [] }) {
  const [open, setOpen] = useState(false)
  const [step, setStep] = useState(1)
  const [kind, setKind] = useState('entry_forgotten')
  const [sessionId, setSessionId] = useState('')
  const [clockIn, setClockIn] = useState('')
  const [clockOut, setClockOut] = useState('')
  const [reason, setReason] = useState('')
  const [requests, setRequests] = useState([])
  const [status, setStatus] = useState('idle')
  const [message, setMessage] = useState('')
  const service = useMemo(() => createTimeCorrectionService(), [])

  const load = useCallback(async () => {
    try { setRequests(await service.mine()) } catch (error) { setMessage(error.message) }
  }, [service])
  useEffect(() => { if (workerId) queueMicrotask(load) }, [load, workerId])

  const submit = async (event) => {
    event.preventDefault(); setStatus('sending'); setMessage('')
    try {
      await service.submit({ workerId, workSessionId: sessionId || null, kind, clockInAt: toIso(clockIn), clockOutAt: toIso(clockOut), reason })
      setStatus('ready'); setMessage('Solicitud enviada para revisión.'); setReason(''); setStep(4); await load()
    } catch (error) {
      const mapped = error instanceof TimeCorrectionError ? error : new TimeCorrectionError('UNKNOWN', 'No se pudo enviar la solicitud.')
      setStatus('error'); setMessage(mapped.message)
    }
  }

  const openWizard = () => { setOpen(true); setStep(1); setMessage('') }
  const closeWizard = () => { setOpen(false); setStep(1) }
  const nextStep = () => {
    if (step === 2 && !clockIn) { setMessage('Indica la hora de entrada para continuar.'); return }
    if (step === 3 && reason.trim().length < 3) { setMessage('Añade un motivo breve para continuar.'); return }
    setMessage(''); setStep((current) => Math.min(4, current + 1))
  }
  const previousStep = () => { setMessage(''); setStep((current) => Math.max(1, current - 1)) }

  return <section className="rounded-3xl border border-[#e5ebe7] bg-white p-5 shadow-sm" aria-labelledby="correction-request-title">
    <div className="flex items-start justify-between gap-3"><div><p className="text-xs font-semibold uppercase tracking-[0.14em] text-[#60706a]">Asistente</p><p id="correction-request-title" className="mt-1 text-lg font-semibold">Fichaje olvidado</p><p className="mt-1 text-sm text-[#60706a]">Te guiamos paso a paso, sin modificar tu jornada directamente.</p></div><button type="button" onClick={open ? closeWizard : openWizard} className="min-h-11 rounded-xl bg-[#174f46] px-4 text-sm font-bold text-white">{open ? 'Cerrar' : 'Solicitar'}</button></div>
    {open && <form className="mt-5 space-y-5 border-t border-[#edf0ee] pt-5" onSubmit={submit}>
      <div className="flex items-center justify-between gap-3"><p className="text-xs font-bold uppercase tracking-[0.14em] text-[#174f46]">Paso {step} de 4</p><div className="flex gap-1" aria-label={`Progreso: paso ${step} de 4`}>{[1, 2, 3, 4].map((item) => <span key={item} className={`h-2 w-8 rounded-full ${item <= step ? 'bg-[#f58220]' : 'bg-[#d8dfdb]'}`} />)}</div></div>
      {step === 1 && <div className="rounded-2xl bg-[#f8faf9] p-4"><h3 className="text-base font-semibold text-[#174f46]">¿Qué ocurrió?</h3><p className="mt-1 text-sm text-[#60706a]">Selecciona el tipo de incidencia y, si existe, la jornada relacionada.</p><label className="mt-4 block text-sm font-medium">Tipo<select value={kind} onChange={(event) => setKind(event.target.value)} className="mt-1 min-h-11 w-full rounded-lg border border-[#d8dfdb] bg-white px-3"><option value="entry_forgotten">Entrada olvidada</option><option value="exit_forgotten">Salida olvidada</option><option value="time_correction">Corregir una hora</option><option value="full_day_forgotten">Jornada completa olvidada</option></select></label><label className="mt-3 block text-sm font-medium">Jornada relacionada (opcional)<select value={sessionId} onChange={(event) => setSessionId(event.target.value)} className="mt-1 min-h-11 w-full rounded-lg border border-[#d8dfdb] bg-white px-3"><option value="">Sin jornada relacionada</option>{history.map((session) => <option key={session.session_id} value={session.session_id}>{formatDate(session.clock_in_at)} · {session.session_status === 'open' ? 'abierta' : 'cerrada'}</option>)}</select></label></div>}
      {step === 2 && <div className="rounded-2xl bg-[#f8faf9] p-4"><h3 className="text-base font-semibold text-[#174f46]">Indica la hora</h3><p className="mt-1 text-sm text-[#60706a]">Usa la fecha y hora local de Europe/Madrid.</p><label className="mt-4 block text-sm font-medium">Entrada propuesta<input required type="datetime-local" value={clockIn} onChange={(event) => setClockIn(event.target.value)} className="mt-1 min-h-11 w-full rounded-lg border border-[#d8dfdb] bg-white px-3" /></label><label className="mt-3 block text-sm font-medium">Salida propuesta (opcional)<input type="datetime-local" value={clockOut} onChange={(event) => setClockOut(event.target.value)} className="mt-1 min-h-11 w-full rounded-lg border border-[#d8dfdb] bg-white px-3" /></label></div>}
      {step === 3 && <div className="rounded-2xl bg-[#f8faf9] p-4"><h3 className="text-base font-semibold text-[#174f46]">Añade un motivo</h3><p className="mt-1 text-sm text-[#60706a]">Ayuda a la administración a resolverlo rápidamente.</p><label className="mt-4 block text-sm font-medium">Motivo<textarea required minLength={3} maxLength={500} value={reason} onChange={(event) => setReason(event.target.value)} className="mt-1 min-h-28 w-full rounded-lg border border-[#d8dfdb] bg-white p-3" placeholder="Cuéntanos brevemente qué ocurrió" /></label></div>}
      {step === 4 && <div className="rounded-2xl bg-[#f8faf9] p-4"><h3 className="text-base font-semibold text-[#174f46]">Revisa antes de enviar</h3><dl className="mt-4 space-y-2 text-sm"><div className="flex justify-between gap-3"><dt className="text-[#60706a]">Incidencia</dt><dd className="font-semibold">{kind}</dd></div><div className="flex justify-between gap-3"><dt className="text-[#60706a]">Entrada</dt><dd className="font-semibold">{clockIn || '—'}</dd></div><div className="flex justify-between gap-3"><dt className="text-[#60706a]">Salida</dt><dd className="font-semibold">{clockOut || '—'}</dd></div><div><dt className="text-[#60706a]">Motivo</dt><dd className="mt-1 rounded-lg bg-white p-3">{reason}</dd></div></dl></div>}
      <div className="flex gap-2"><button type="button" onClick={(event) => { event.preventDefault(); previousStep() }} disabled={step === 1 || status === 'sending'} className="min-h-12 flex-1 rounded-xl border border-[#d8dfdb] px-4 font-semibold text-[#174f46] disabled:opacity-40">Atrás</button>{step < 4 ? <button type="button" onClick={(event) => { event.preventDefault(); nextStep() }} className="min-h-12 flex-1 rounded-xl bg-[#174f46] px-4 font-bold text-white">Continuar</button> : <button type="submit" disabled={status === 'sending' || status === 'ready'} className="min-h-12 flex-1 rounded-xl bg-[#f58220] px-4 font-bold text-white disabled:opacity-50">{status === 'sending' ? 'Enviando…' : status === 'ready' ? 'Solicitud enviada' : 'Enviar solicitud'}</button>}</div>
    </form>}
    {message && <p role={status === 'error' ? 'alert' : 'status'} className="mt-3 text-sm text-[#60706a]">{message}</p>}
    <div className="mt-5 border-t border-[#edf0ee] pt-4"><div className="flex items-center justify-between gap-3"><h3 className="text-sm font-semibold">Mis solicitudes</h3><span className="text-xs text-[#60706a]">{requests.length} registradas</span></div>{requests.length === 0 ? <p className="mt-3 rounded-xl bg-[#f8faf9] p-3 text-sm text-[#60706a]">No hay solicitudes todavía.</p> : <ul className="mt-3 space-y-2 text-sm">{requests.slice(0, 5).map((request) => <li key={request.id} className="flex items-center justify-between gap-3 rounded-xl border border-[#edf0ee] p-3"><span>{formatDate(request.proposed_clock_in_at)} · {request.kind}</span><StatusBadge status={request.status} /></li>)}</ul>}</div>
  </section>
}
