import { useEffect, useState } from 'react'
import { AlertTriangle, ArrowRight, BriefcaseBusiness, CalendarClock, CheckCircle2, ClipboardList, Clock3, Users } from 'lucide-react'
import { supabase } from '../lib/supabaseClient'
import { moduleNavigation } from '../config/moduleNavigation'

const cards = [
  { key: 'workers', label: 'Personal activo', icon: Users, action: 'workers', tone: 'navy' },
  { key: 'openSessions', label: 'Turnos abiertos', icon: Clock3, action: 'work-sessions', tone: 'orange' },
  { key: 'incidents', label: 'Incidencias por revisar', icon: AlertTriangle, action: 'incidents', tone: 'amber' },
  { key: 'works', label: 'Obras en curso', icon: BriefcaseBusiness, action: 'works', tone: 'green' },
]

const toneClasses = {
  navy: 'bg-[#eef3f8] text-[var(--brand-navy)]',
  orange: 'bg-[#fff1e8] text-[#c45113]',
  amber: 'bg-[#fff7df] text-[#9a6500]',
  green: 'bg-[#eaf7f1] text-[#176b4d]',
}

function countQuery(table, organizationId, extra = {}) {
  let query = supabase.from(table).select('id', { count: 'exact', head: true }).eq('organization_id', organizationId)
  Object.entries(extra).forEach(([column, value]) => { query = query.eq(column, value) })
  return query
}

export default function OperationsDashboard({ membership, userId, onNavigate }) {
  const [state, setState] = useState({ status: 'loading', counts: {} })

  useEffect(() => {
    let active = true
    const organizationId = membership?.organization_id
    if (!organizationId || !supabase) return undefined

    Promise.all([
      countQuery('workers', organizationId, { status: 'active' }),
      countQuery('work_sessions', organizationId, { status: 'open' }),
      countQuery('work_session_correction_requests', organizationId, { status: 'pending' }),
      countQuery('works', organizationId, { status: 'active' }),
      userId ? supabase.from('workers').select('id', { count: 'exact', head: true }).eq('organization_id', organizationId).eq('user_id', userId).eq('status', 'active') : Promise.resolve({ count: 0 }),
    ]).then(([workers, sessions, incidents, works, ownWorker]) => {
      if (!active) return
      setState({
        status: 'ready',
        counts: {
          workers: workers.count || 0,
          openSessions: sessions.count || 0,
          incidents: incidents.count || 0,
          works: works.count || 0,
          ownWorker: ownWorker.count || 0,
        },
      })
    }).catch(() => { if (active) setState({ status: 'error', counts: {} }) })

    return () => { active = false }
  }, [membership?.organization_id, userId])

  const counts = state.counts
  const needsAttention = (counts.openSessions || 0) + (counts.incidents || 0)

  return (
    <div className="space-y-7">
      <header className="rounded-3xl border border-[#dbe5e0] bg-white p-6 shadow-sm sm:p-8">
        <div className="max-w-3xl">
          <p className="text-sm font-bold uppercase tracking-[0.14em] text-[var(--brand-orange)]">Centro de operaciones</p>
          <h1 className="mt-2 text-3xl font-semibold tracking-tight text-[#111827] sm:text-4xl">Buenos días. Esto es lo importante.</h1>
          <p className="mt-3 text-base leading-7 text-[#60706a]">PRITECA prepara el trabajo y te muestra primero lo que necesita una revisión. Elige una tarea para continuar.</p>
        </div>
        <div className="mt-6 flex flex-wrap gap-3">
          {counts.ownWorker > 0 && <button type="button" onClick={() => onNavigate('time-tracking')} className="inline-flex min-h-11 items-center gap-2 rounded-xl bg-[var(--brand-orange)] px-4 text-sm font-bold text-white shadow-sm transition hover:brightness-95 focus:outline-none focus:ring-2 focus:ring-[var(--brand-orange)] focus:ring-offset-2">Mi fichaje <Clock3 size={17} aria-hidden="true" /></button>}
          <button type="button" onClick={() => onNavigate('workers')} className="inline-flex min-h-11 items-center gap-2 rounded-xl bg-[var(--brand-navy)] px-4 text-sm font-bold text-white shadow-sm transition hover:bg-[var(--brand-navy-dark)] focus:outline-none focus:ring-2 focus:ring-[var(--brand-navy)] focus:ring-offset-2">Revisar personal <ArrowRight size={17} aria-hidden="true" /></button>
          <button type="button" aria-label="Consultar turnos" onClick={() => onNavigate('work-sessions')} className="inline-flex min-h-11 items-center gap-2 rounded-xl border border-[#cbd8d2] bg-white px-4 text-sm font-bold text-[var(--brand-navy)] transition hover:bg-[#f4f8f6] focus:outline-none focus:ring-2 focus:ring-[var(--brand-navy)] focus:ring-offset-2">Ver jornadas <CalendarClock size={17} aria-hidden="true" /></button>
        </div>
      </header>

      <section aria-labelledby="attention-title" className={`rounded-2xl border p-5 sm:p-6 ${needsAttention ? 'border-[#f4d49b] bg-[#fffaf0]' : 'border-[#cfe6da] bg-[#f4fbf7]'}`}>
        <div className="flex items-start gap-3">
          {needsAttention ? <AlertTriangle className="mt-0.5 text-[#a66a00]" aria-hidden="true" /> : <CheckCircle2 className="mt-0.5 text-[#16734e]" aria-hidden="true" />}
          <div>
          <h2 id="attention-title" className="font-semibold text-[#111827]">{needsAttention ? `${needsAttention} elemento${needsAttention === 1 ? '' : 's'} necesita${needsAttention === 1 ? '' : 'n'} atención` : 'Sin excepciones en las fuentes consultadas'}</h2>
            <p className="mt-1 text-sm leading-6 text-[#60706a]">{needsAttention ? 'Revisa las jornadas abiertas y las incidencias antes de cerrar el día.' : 'Se han consultado jornadas abiertas e incidencias de corrección. Revisa el resto de módulos cuando corresponda.'}</p>
          </div>
        </div>
      </section>

      <section aria-labelledby="modules-title">
        <div className="mb-4"><p className="text-sm font-semibold text-[#60706a]">Acceso organizado</p><h2 id="modules-title" className="mt-1 text-2xl font-semibold text-[#111827]">Cinco módulos para trabajar</h2></div>
        <div className="grid gap-4 sm:grid-cols-2 lg:grid-cols-3">{moduleNavigation.filter((module) => !module.adminOnly || ['owner', 'admin'].includes(membership?.role)).map((module) => { const Icon = module.icon; return <button key={module.id} type="button" onClick={() => onNavigate(module.id)} className="group rounded-2xl border border-[#dbe5e0] bg-white p-5 text-left shadow-sm transition hover:-translate-y-0.5 hover:border-[#aebfb7] hover:shadow-md focus:outline-none focus:ring-2 focus:ring-[var(--brand-navy)] focus:ring-offset-2"><span className="flex h-11 w-11 items-center justify-center rounded-xl bg-[#eef3f8] text-[var(--brand-navy)]"><Icon size={21} aria-hidden="true" /></span><h3 className="mt-4 text-lg font-semibold text-[#111827]">{module.label}</h3><p className="mt-1 text-sm leading-6 text-[#60706a]">{module.description}</p><span className="mt-4 inline-flex text-sm font-bold text-[var(--brand-navy)]">Abrir módulo <ArrowRight size={16} className="ml-1 transition group-hover:translate-x-1" aria-hidden="true" /></span></button> })}</div>
      </section>

      <section aria-labelledby="summary-title">
        <div className="mb-4 flex items-end justify-between gap-4"><div><p className="text-sm font-semibold text-[#60706a]">Resumen de hoy</p><h2 id="summary-title" className="mt-1 text-2xl font-semibold text-[#111827]">La actividad de tu organización</h2></div><ClipboardList className="hidden text-[#b8c7c0] sm:block" size={28} aria-hidden="true" /></div>
        {state.status === 'loading' && <p role="status" className="rounded-2xl border border-[#dbe5e0] bg-white p-6 text-sm text-[#60706a]">Preparando tu resumen…</p>}
        {state.status === 'error' && <p role="alert" className="rounded-2xl border border-[#f1c7c7] bg-[#fff7f7] p-6 text-sm text-[#8a2c2c]">No se ha podido cargar el resumen. Puedes continuar desde el menú y volver a intentarlo.</p>}
        {state.status === 'ready' && <div className="grid gap-4 sm:grid-cols-2 xl:grid-cols-4">{cards.map(({ key, label, icon: Icon, action, tone }) => <button key={key} type="button" aria-label={`Abrir resumen de ${label.toLowerCase()}`} onClick={() => onNavigate(action)} className="group rounded-2xl border border-[#dbe5e0] bg-white p-5 text-left shadow-sm transition hover:-translate-y-0.5 hover:border-[#aebfb7] hover:shadow-md focus:outline-none focus:ring-2 focus:ring-[var(--brand-navy)] focus:ring-offset-2"><div className="flex items-center justify-between"><span className={`flex h-11 w-11 items-center justify-center rounded-xl ${toneClasses[tone]}`}><Icon size={21} aria-hidden="true" /></span><ArrowRight className="text-[#9aaba3] transition group-hover:translate-x-1" size={18} aria-hidden="true" /></div><p className="mt-5 text-3xl font-semibold text-[#111827]">{counts[key] ?? 0}</p><p className="mt-1 text-sm font-semibold text-[#60706a]">{label}</p></button>)}</div>}
      </section>

      <section aria-labelledby="shortcuts-title" className="rounded-2xl border border-[#dbe5e0] bg-white p-5 shadow-sm sm:p-6">
        <h2 id="shortcuts-title" className="text-lg font-semibold text-[#111827]">Tareas para revisar</h2>
        <div className="mt-4 grid gap-3 sm:grid-cols-2 xl:grid-cols-4"><button type="button" onClick={() => onNavigate('incidents')} className="rounded-xl bg-[#f5f8f6] p-4 text-left text-sm font-semibold text-[var(--brand-navy)] hover:bg-[#edf3ef]">Incidencias<span className="mt-1 block text-xs font-normal text-[#60706a]">Solicitudes de corrección pendientes</span></button><button type="button" onClick={() => onNavigate('labor-alerts')} className="rounded-xl bg-[#f5f8f6] p-4 text-left text-sm font-semibold text-[var(--brand-navy)] hover:bg-[#edf3ef]">Alertas de personal<span className="mt-1 block text-xs font-normal text-[#60706a]">Excepciones detectadas para revisar</span></button><button type="button" onClick={() => onNavigate('monthly-control')} className="rounded-xl bg-[#f5f8f6] p-4 text-left text-sm font-semibold text-[var(--brand-navy)] hover:bg-[#edf3ef]">Control mensual<span className="mt-1 block text-xs font-normal text-[#60706a]">Prepara la revisión del periodo</span></button><button type="button" onClick={() => onNavigate('documents')} className="rounded-xl bg-[#f5f8f6] p-4 text-left text-sm font-semibold text-[var(--brand-navy)] hover:bg-[#edf3ef]">Documentos<span className="mt-1 block text-xs font-normal text-[#60706a]">Consulta expedientes autorizados</span></button></div>
      </section>
    </div>
  )
}
