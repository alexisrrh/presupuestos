import { ArrowLeft, Clock3, FileText, History, RefreshCw, UserRound } from 'lucide-react'
import { useEffect, useState } from 'react'
import { LOGO_ISOTYPE } from '../config/branding'
import useTimeTracking from '../hooks/useTimeTracking'
import { createWorkerAccessService } from '../services/workers/workerAccessService'
import ClockCard from '../components/timeTracking/ClockCard'
import TimeCorrectionRequestForm from '../components/timeTracking/TimeCorrectionRequestForm'
import Documents from './Documents'

const madridDate = new Intl.DateTimeFormat('es-ES', { dateStyle: 'full', timeZone: 'Europe/Madrid' })
const madridTime = new Intl.DateTimeFormat('es-ES', { hour: '2-digit', minute: '2-digit', timeZone: 'Europe/Madrid' })
const formatTime = (value) => value ? madridTime.format(new Date(value)) : '—'
const sections = [
  { id: 'home', title: 'Fichaje', icon: Clock3 },
  { id: 'journeys', title: 'Jornadas', icon: History },
  { id: 'documents', title: 'Documentos', icon: FileText },
  { id: 'profile', title: 'Perfil', icon: UserRound },
]
const titles = { home: 'Mi fichaje', journeys: 'Mis jornadas', correction: 'Corregir fichaje', documents: 'Mis documentos', profile: 'Perfil y seguridad' }

function EmployeeArea({ user, onSignOut, onBackToOperations }) {
  const { clock: clockAction, data, message, refresh, status } = useTimeTracking({ enabled: Boolean(user?.id), sessionUserId: user?.id })
  const state = data?.state
  const history = data?.history || []
  const open = state?.session_status === 'open'
  const [password, setPassword] = useState('')
  const [passwordMessage, setPasswordMessage] = useState('')
  const [passwordBusy, setPasswordBusy] = useState(false)
  const [activeSection, setActiveSection] = useState('home')
  const [correctionPreset, setCorrectionPreset] = useState(null)
  const [clockNow, setClockNow] = useState(() => Date.now())

  useEffect(() => {
    const timer = window.setInterval(() => setClockNow(Date.now()), 1_000)
    return () => window.clearInterval(timer)
  }, [])

  async function changePassword(event) {
    event.preventDefault()
    if (password.length < 8) return
    setPasswordBusy(true)
    setPasswordMessage('')
    try {
      await createWorkerAccessService().changePassword(password)
      setPassword('')
      setPasswordMessage('Contraseña actualizada correctamente.')
    } catch (error) {
      setPasswordMessage(error.message || 'No se pudo actualizar la contraseña.')
    } finally { setPasswordBusy(false) }
  }

  function clock(declaration = null) {
    if (status !== 'ready') return
    const elapsedSince = (timestamp) => (Date.now() - new Date(timestamp).getTime()) / 1_000
    const endMs = declaration?.endedAt ? Date.parse(declaration.endedAt) : Date.now()
    const openFrom = data?.declaredEntry?.proposed_clock_in_at || state?.clock_in_at
    const interval = open ? (endMs - Date.parse(openFrom)) / 1_000 : elapsedSince(history[0]?.clock_out_at)
    if (interval >= 60 && interval < 15 * 60) {
      const warning = open
        ? 'La jornada es excepcionalmente corta. ¿Quieres registrar la salida?'
        : 'Vas a abrir una nueva jornada poco después de la anterior. ¿Continuar?'
      if (!window.confirm(warning)) return
    }
    return clockAction(declaration)
  }

  function navigate(section) {
    setActiveSection(section)
    window.requestAnimationFrame(() => {
      document.getElementById('employee-title')?.focus({ preventScroll: true })
      window.scrollTo(0, 0)
    })
  }

  function openCorrection(exit = false) {
    setCorrectionPreset(exit ? { kind: 'exit_forgotten', sessionId: state?.session_id, clockInAt: state?.clock_in_at } : null)
    navigate('correction')
  }

  const latest = history[0]
  return (
    <div className="min-h-svh bg-[#f7f9fc] px-4 pb-[calc(6rem+env(safe-area-inset-bottom))] pt-[max(1.25rem,env(safe-area-inset-top))] text-[var(--brand-navy)] sm:px-6">
      <div className="mx-auto max-w-lg space-y-5">
        <header className="flex items-center justify-between gap-3">
          <div className="flex items-center gap-3">
            <img className="size-10 rounded-lg border border-[var(--brand-border)] bg-white p-1.5 object-contain" src={LOGO_ISOTYPE} alt="" />
            <p className="text-sm font-bold tracking-wide">PRITECA <span className="block text-[10px] tracking-wider text-slate-600">GESTIÓN</span></p>
          </div>
          <div className="flex items-center gap-1">
            {onBackToOperations && <button type="button" onClick={onBackToOperations} className="inline-flex min-h-11 items-center gap-2 rounded-lg px-2 text-sm font-semibold"><ArrowLeft size={16} aria-hidden="true" />Volver a Inicio</button>}
            {!onBackToOperations && onSignOut && <button type="button" onClick={onSignOut} className="inline-flex min-h-11 items-center gap-2 rounded-lg px-2 text-sm font-semibold">Cerrar sesión</button>}
          </div>
        </header>
        <div>
          <h1 id="employee-title" tabIndex={-1} className="text-3xl font-bold tracking-tight focus:outline-none">{activeSection === 'documents' ? 'Documentos' : titles[activeSection]}</h1>
          {activeSection === 'home' && <p className="mt-1 text-sm text-slate-600">{madridDate.format(new Date(clockNow))}</p>}
        </div>

        {activeSection === 'home' && <>
          <ClockCard state={state} status={status} message={message} now={clockNow} onClock={clock} onRefresh={refresh} declaredEntry={data?.declaredEntry} />
          <p className="text-sm text-slate-600">Ficha al entrar y al salir. No hace falta fichar durante la comida.</p>
          {status === 'ready' && state && <>
            <section className="rounded-2xl border border-[var(--brand-border)] bg-white p-4" aria-labelledby="latest-clock">
              <h2 id="latest-clock" className="text-sm font-bold">{open ? 'Último registro' : 'Última jornada'}</h2>
              <p className="mt-1 text-sm text-slate-600">{open ? (data?.declaredEntry ? 'Entrada declarada pendiente de revisión' : 'Entrada confirmada') : latest?.clock_out_at ? `Finalizada · ${formatTime(latest.clock_in_at)} – ${formatTime(latest.clock_out_at)}` : 'Sin jornadas registradas'}</p>
              {!open && data?.declaredExit && <p className="mt-1 text-sm font-medium text-amber-900">Salida declarada a las {formatTime(data.declaredExit.proposed_clock_out_at)}, pendiente de revisión.</p>}
            </section>
            <div className="flex flex-wrap gap-x-4">
              <button type="button" onClick={() => openCorrection()} className="min-h-11 text-sm font-semibold underline underline-offset-4">¿Olvidaste fichar?</button>
              {open && state.session_id && state.clock_in_at && <button type="button" onClick={() => openCorrection(true)} className="min-h-11 text-sm font-semibold underline underline-offset-4">Salí antes</button>}
            </div>
          </>}
        </>}

        {activeSection === 'journeys' && state && <section className="rounded-2xl border border-[var(--brand-border)] bg-white p-5">
          <h2 className="font-bold">Últimas jornadas</h2>
          {history.length ? <ul className="mt-3 divide-y divide-slate-100">{history.map((session) => <li key={session.session_id} className="flex flex-wrap justify-between gap-2 py-3 text-sm">
            <span>{session.session_status === 'open' ? 'En curso' : 'Finalizada'} · {madridDate.format(new Date(session.clock_in_at))}</span>
            <span className="text-slate-600">{formatTime(session.clock_in_at)} – {formatTime(session.clock_out_at)}</span>
          </li>)}</ul> : <p className="mt-2 text-sm text-slate-600">Todavía no hay jornadas registradas.</p>}
          <button type="button" onClick={() => openCorrection()} className="mt-3 min-h-11 font-semibold underline underline-offset-4">Solicitar corrección</button>
        </section>}

        {activeSection === 'correction' && state && <TimeCorrectionRequestForm workerId={state.worker_id} history={history} initialPreset={correctionPreset} initiallyOpen />}
        {activeSection === 'documents' && state && <Documents membership={{ role: 'employee', organization_id: state.organization_id }} employeeWorkerId={state.worker_id} personal />}
        {activeSection === 'profile' && <section className="space-y-4 rounded-2xl border border-[var(--brand-border)] bg-white p-5">
          {state && <div><p className="font-bold">{state.first_name} {state.last_name}</p><p className="text-sm text-slate-600">Código {state.employee_code}</p></div>}
          {state && <form className="space-y-3" onSubmit={changePassword}>
            <label className="block text-sm font-medium">Nueva contraseña<input className="mt-1 min-h-11 w-full rounded-lg border border-[var(--brand-border)] px-3" type="password" minLength={8} value={password} onChange={(event) => setPassword(event.target.value)} /></label>
            <button type="submit" disabled={passwordBusy || password.length < 8} className="min-h-11 rounded-lg bg-[var(--brand-navy)] px-4 text-sm font-semibold text-white disabled:opacity-50">{passwordBusy ? 'Actualizando…' : 'Cambiar contraseña'}</button>
            {passwordMessage && <p role="status" className="text-sm text-slate-600">{passwordMessage}</p>}
          </form>}
          <div className="flex flex-wrap gap-x-4 border-t border-slate-100 pt-2">
            {state && <button type="button" onClick={refresh} disabled={status === 'sending' || status === 'loading'} className="inline-flex min-h-11 items-center gap-2 text-sm font-semibold disabled:opacity-50"><RefreshCw size={16} aria-hidden="true" />Actualizar jornada</button>}
          </div>
        </section>}

        {['journeys', 'correction', 'documents'].includes(activeSection) && !state && <ClockCard state={state} status={status} message={message} now={clockNow} onClock={clock} onRefresh={refresh} declaredEntry={data?.declaredEntry} />}
      </div>
      <nav aria-label="Navegación personal" className="fixed inset-x-0 bottom-0 z-30 border-t border-[var(--brand-border)] bg-white px-2 pt-2" style={{ paddingBottom: 'max(0.5rem, env(safe-area-inset-bottom))' }}>
        <div className="mx-auto grid max-w-lg grid-cols-4 gap-1">
          {sections.map(({ id, title, icon: Icon }) => {
            const selected = id === activeSection || (id === 'journeys' && activeSection === 'correction')
            return <button key={id} type="button" aria-current={selected ? 'page' : undefined} onClick={() => navigate(id)} className={`employee-nav-button flex min-h-14 flex-col items-center justify-center gap-1 rounded-xl text-[11px] font-semibold focus-visible:ring-2 focus-visible:ring-[var(--brand-navy)] ${selected ? 'bg-[var(--brand-muted)] text-[var(--brand-navy)]' : 'text-slate-600'}`}><Icon size={20} aria-hidden="true" />{title}</button>
          })}
        </div>
      </nav>
    </div>
  )
}

export default EmployeeArea
