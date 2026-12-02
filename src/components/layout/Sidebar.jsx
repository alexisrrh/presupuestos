import { AlertCircle, AlertTriangle, BarChart3, CalendarClock, ClipboardList, Clock3, FilePlus2, Files, FileText, Home, Settings, Users, Gavel, HardHat, ChevronDown } from 'lucide-react'
import {
  COMPANY_NAME,
  COMPANY_TAGLINE,
  LOGO_HORIZONTAL,
  LOGO_ISOTYPE,
} from '../../config/branding'

const navigationGroups = [
  { label: 'Personal', items: [{ id: 'time-tracking', label: 'Mi fichaje', icon: Clock3 }, { id: 'workers', label: 'Trabajadores', icon: Users }, { id: 'documents', label: 'Documentos', icon: FileText }] },
  { label: 'Obras', items: [{ id: 'tenders', label: 'Licitaciones', icon: Gavel }, { id: 'works', label: 'Obras', icon: HardHat }] },
  { label: 'Presupuestos', items: [{ id: 'new-budget', label: 'Nuevo presupuesto', icon: FilePlus2 }, { id: 'budgets', label: 'Presupuestos', icon: Files }] },
  { label: 'Administración', items: [{ id: 'work-sessions', label: 'Jornadas', icon: CalendarClock }, { id: 'incidents', label: 'Incidencias', icon: AlertCircle }, { id: 'labor-alerts', label: 'Alertas de personal', icon: AlertTriangle }, { id: 'work-reports', label: 'Informes', icon: BarChart3 }, { id: 'monthly-control', label: 'Control mensual', icon: ClipboardList }, { id: 'settings', label: 'Configuración', icon: Settings }] },
]

function Sidebar({ activePage, companyName = COMPANY_NAME, isOpen, logoSrc, onNavigate }) {
  const currentLogo = logoSrc || LOGO_HORIZONTAL

  return (
    <aside
      className={`fixed inset-y-0 left-0 z-40 w-72 border-r border-[var(--brand-navy-dark)] bg-[var(--brand-navy)] text-white shadow-xl transition-transform duration-200 ease-out lg:translate-x-0 lg:shadow-none ${
        isOpen ? 'translate-x-0' : '-translate-x-full'
      }`}
    >
      <div className="flex h-full flex-col">
        <div className="border-b border-white/10 px-5 py-5">
          <div className="flex items-center gap-3">
            <div className="flex h-14 w-36 shrink-0 items-center rounded-md bg-white px-3 py-2">
              <img
                src={currentLogo}
                alt={`${companyName} logo`}
                className="h-full w-full object-contain"
              />
            </div>
            <div className="min-w-0">
              <p className="truncate text-lg font-semibold tracking-[0.14em]">
                {companyName}
              </p>
              <p className="mt-1 truncate text-xs leading-4 text-white/70">
                {COMPANY_TAGLINE}
              </p>
            </div>
          </div>
        </div>

        <nav className="min-h-0 flex-1 space-y-1 overflow-y-auto px-4 py-5" aria-label="Navegacion principal">
          <button type="button" aria-current={activePage === 'dashboard' ? 'page' : undefined} className={`mb-3 flex w-full items-center gap-3 rounded-md px-3 py-3 text-left text-sm font-semibold transition focus:outline-none focus:ring-2 focus:ring-white/70 focus:ring-offset-2 focus:ring-offset-[#111827] ${activePage === 'dashboard' ? 'bg-[var(--brand-orange)] text-white' : 'text-white/85 hover:bg-white/10 hover:text-white'}`} onClick={() => onNavigate('dashboard')}><Home size={19} aria-hidden="true" /><span>Inicio</span></button>
          {navigationGroups.map((group) => {
            return <details key={group.label} open className="group/section">
              <summary className="flex cursor-pointer list-none items-center justify-between rounded-md px-3 py-2 text-[11px] font-bold uppercase tracking-[0.14em] text-white/55 hover:bg-white/10 hover:text-white [&::-webkit-details-marker]:hidden"><span>{group.label}</span><ChevronDown size={15} className="transition group-open/section:rotate-180" aria-hidden="true" /></summary>
              <div className="mt-1 space-y-1 pb-2">
                {group.items.map((item) => { const Icon = item.icon; const isActive = activePage === item.id; return <button key={item.id} type="button" aria-current={isActive ? 'page' : undefined} className={`flex w-full items-center gap-3 rounded-md px-3 py-2.5 text-left text-sm font-medium transition focus:outline-none focus:ring-2 focus:ring-white/70 focus:ring-offset-2 focus:ring-offset-[#111827] ${isActive ? 'bg-[var(--brand-orange)] text-white shadow-sm' : 'text-white/78 hover:bg-white/10 hover:text-white'}`} onClick={() => onNavigate(item.id)}><Icon size={18} aria-hidden="true" /><span>{item.label}</span></button> })}
              </div>
            </details>
          })}
        </nav>

        <div className="border-t border-white/10 px-6 py-5">
          <div className="flex items-center gap-3">
            <img
              src={LOGO_ISOTYPE}
              alt={`${COMPANY_NAME} isotipo`}
              className="h-9 w-9 rounded-md bg-white object-contain p-1"
            />
            <div className="min-w-0">
              <p className="truncate text-sm font-semibold tracking-[0.14em]">
                {companyName}
              </p>
              <p className="mt-1 text-xs text-white/70">Gestion de presupuestos</p>
            </div>
          </div>
        </div>
      </div>
    </aside>
  )
}

export default Sidebar
