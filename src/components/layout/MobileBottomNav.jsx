import { useState } from 'react'
import { ChevronUp, Clock3, HardHat, Home, MoreHorizontal, Settings, Users, Gavel, Files } from 'lucide-react'

const primaryNavigation = [
  { id: 'dashboard', label: 'Inicio', icon: Home },
  { id: 'module-personal', label: 'Personal', icon: Users },
  { id: 'time-tracking', label: 'Fichar', icon: Clock3 },
]

const moreNavigation = [
  { id: 'module-works', label: 'Obras', icon: HardHat },
  { id: 'module-tenders', label: 'Licitaciones', icon: Gavel },
  { id: 'module-budgets', label: 'Presupuestos', icon: Files },
  { id: 'settings', label: 'Configuración', icon: Settings },
  { id: 'module-administration', label: 'Administración', icon: Settings },
]

export default function MobileBottomNav({ activePage, onNavigate, membership }) {
  const [isMoreOpen, setIsMoreOpen] = useState(false)
  const visibleMoreNavigation = moreNavigation.filter((item) => item.id !== 'module-budgets' || ['owner', 'admin'].includes(membership?.role))
  const isMoreActive = visibleMoreNavigation.some((item) => item.id === activePage || (item.id === 'module-budgets' && activePage === 'new-budget'))
  const navigate = (page) => {
    setIsMoreOpen(false)
    onNavigate(page)
  }
  return (
    <>
      {isMoreOpen && <button type="button" className="fixed inset-0 z-30 bg-[#111827]/35 lg:hidden" aria-label="Cerrar menú Más" onClick={() => setIsMoreOpen(false)} />}
      {isMoreOpen && <section className="fixed inset-x-3 bottom-[5.5rem] z-40 max-h-[min(70vh,32rem)] overflow-y-auto rounded-2xl border border-[#d8dfdb] bg-white p-3 shadow-2xl lg:hidden" aria-label="Más secciones">
        <div className="mb-2 flex items-center justify-between px-2"><p className="text-xs font-bold uppercase tracking-[0.14em] text-[#60706a]">Más secciones</p><button type="button" className="rounded-lg p-2 text-[#52616b] hover:bg-[#f1f5f3]" onClick={() => setIsMoreOpen(false)} aria-label="Cerrar menú Más"><ChevronUp size={18} aria-hidden="true" /></button></div>
        <div className="grid grid-cols-2 gap-2">{visibleMoreNavigation.map((item) => { const Icon = item.icon; const isActive = activePage === item.id || (item.id === 'module-budgets' && (activePage === 'budgets' || activePage === 'new-budget')); return <button key={item.id} type="button" aria-current={isActive ? 'page' : undefined} className={`flex min-h-12 items-center gap-2 rounded-xl px-3 text-left text-xs font-semibold ${isActive ? 'bg-[var(--brand-navy)] text-white' : 'bg-[#f5f8f6] text-[#29443e] hover:bg-[#eaf1ed]'}`} onClick={() => navigate(item.id)}><Icon size={17} aria-hidden="true" /><span>{item.label}</span></button> })}</div>
      </section>}
      <nav aria-label="Navegacion móvil" className="fixed inset-x-0 bottom-0 z-30 border-t border-[#d8dfdb] bg-white/95 px-2 pt-2 shadow-[0_-8px_24px_rgba(17,24,39,0.08)] backdrop-blur lg:hidden" style={{ paddingBottom: 'max(0.5rem, env(safe-area-inset-bottom))' }}>
        <div className="mx-auto grid max-w-2xl grid-cols-4 gap-1">
          {primaryNavigation.map((item) => { const Icon = item.icon; const isActive = activePage === item.id || (item.id === 'dashboard' && activePage === 'budgets'); return <button key={item.id} type="button" aria-current={isActive ? 'page' : undefined} aria-label={item.label} className={`flex min-h-14 flex-col items-center justify-center gap-1 rounded-xl px-1 text-[11px] font-semibold transition focus:outline-none focus:ring-2 focus:ring-[var(--brand-navy)] focus:ring-offset-2 ${isActive ? 'bg-[var(--brand-navy)] text-white' : 'text-[#52616b] hover:bg-[#edf2ef] hover:text-[#111827]'}`} onClick={() => navigate(item.id)}><Icon size={21} aria-hidden="true" /><span>{item.label}</span></button> })}
          <button type="button" aria-expanded={isMoreOpen} aria-label="Más secciones" className={`flex min-h-14 flex-col items-center justify-center gap-1 rounded-xl px-1 text-[11px] font-semibold transition focus:outline-none focus:ring-2 focus:ring-[var(--brand-navy)] focus:ring-offset-2 ${isMoreOpen || isMoreActive ? 'bg-[var(--brand-navy)] text-white' : 'text-[#52616b] hover:bg-[#edf2ef] hover:text-[#111827]'}`} onClick={() => setIsMoreOpen((current) => !current)}><MoreHorizontal size={21} aria-hidden="true" /><span>Más</span></button>
        </div>
      </nav>
    </>
  )
}
