import { ArrowRight, Clock3 } from 'lucide-react'
import { moduleNavigation } from '../config/moduleNavigation'

export default function ModuleHub({ moduleId, onNavigate, canManageBusiness = true }) {
  const module = moduleNavigation.find((entry) => entry.id === moduleId)
  if (!module || (module.id === 'module-budgets' && !canManageBusiness)) return null
  const Icon = module.icon
  const items = module.items.filter((item, index, list) => (module.id !== 'module-personal' || item.id !== 'time-tracking')
    && list.findIndex((candidate) => candidate.id === item.id) === index)

  return <section className="space-y-7" aria-labelledby={`${module.id}-module-title`}>
    <header className="rounded-3xl border border-[#dbe5e0] bg-white p-6 shadow-sm sm:p-8">
      <div className="flex items-start gap-4"><span className="flex h-14 w-14 shrink-0 items-center justify-center rounded-2xl bg-[#eef3f8] text-[var(--brand-navy)]"><Icon size={28} aria-hidden="true" /></span><div><p className="text-xs font-bold uppercase tracking-[0.14em] text-[var(--brand-orange)]">Módulo PRITECA</p><h1 id={`${module.id}-module-title`} className="mt-1 text-3xl font-semibold tracking-tight text-[#111827]">{module.label}</h1><p className="mt-2 max-w-2xl text-sm leading-6 text-[#60706a]">{module.description}</p></div></div>
      {module.id === 'module-personal' && <button type="button" onClick={() => onNavigate('time-tracking')} className="mt-6 inline-flex min-h-11 items-center gap-2 rounded-xl bg-[var(--brand-orange)] px-4 text-sm font-bold text-white shadow-sm"><Clock3 size={17} aria-hidden="true" />Abrir Mi fichaje</button>}
    </header>
    <div className="grid gap-4 sm:grid-cols-2">
      {items.map((item) => { const ItemIcon = item.icon; const itemTitle = item.label === module.label ? `Gestionar ${item.label.toLowerCase()}` : item.label; return <button key={item.id} type="button" onClick={() => onNavigate(item.target || item.id)} className="group rounded-2xl border border-[#dbe5e0] bg-white p-5 text-left shadow-sm transition hover:-translate-y-0.5 hover:border-[#aebfb7] hover:shadow-md focus:outline-none focus:ring-2 focus:ring-[var(--brand-navy)] focus:ring-offset-2"><div className="flex items-start justify-between gap-4"><span className="flex h-11 w-11 items-center justify-center rounded-xl bg-[#f0f5f2] text-[var(--brand-navy)]"><ItemIcon size={21} aria-hidden="true" /></span><ArrowRight className="mt-1 text-[#9aaba3] transition group-hover:translate-x-1" size={19} aria-hidden="true" /></div><h2 className="mt-5 text-lg font-semibold text-[#111827]">{itemTitle}</h2><p className="mt-1 text-sm leading-6 text-[#60706a]">{item.description}</p></button> })}
    </div>
  </section>
}
