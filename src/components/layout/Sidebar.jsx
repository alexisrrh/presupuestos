import { AlertCircle, AlertTriangle, BarChart3, CalendarClock, ClipboardList, Clock3, FilePlus2, Files, FileText, Home, Settings, Users, Gavel, HardHat, ChevronDown, PanelLeftClose, PanelLeftOpen } from 'lucide-react'
import {
  COMPANY_NAME,
  COMPANY_TAGLINE,
  LOGO_HORIZONTAL,
} from '../../config/branding'

const navigationGroups = [
  { label: 'Personal', items: [{ id: 'time-tracking', label: 'Mi fichaje', icon: Clock3 }, { id: 'workers', label: 'Trabajadores', icon: Users }, { id: 'documents', label: 'Documentos', icon: FileText }] },
  { label: 'Jornada', items: [{ id: 'work-sessions', label: 'Jornadas', icon: CalendarClock }, { id: 'work-reports', label: 'Informes', icon: BarChart3 }, { id: 'monthly-control', label: 'Control mensual', icon: ClipboardList }] },
  { label: 'Tareas', items: [{ id: 'incidents', label: 'Incidencias', icon: AlertCircle }, { id: 'labor-alerts', label: 'Alertas de personal', icon: AlertTriangle }] },
  { label: 'Obras', items: [{ id: 'tenders', label: 'Licitaciones', icon: Gavel }, { id: 'works', label: 'Obras', icon: HardHat }] },
  { label: 'Presupuestos', items: [{ id: 'new-budget', label: 'Nuevo presupuesto', icon: FilePlus2 }, { id: 'budgets', label: 'Presupuestos', icon: Files }] },
  { label: 'Administración', items: [{ id: 'settings', label: 'Configuración', icon: Settings }] },
]

function Sidebar({ activePage, companyName = COMPANY_NAME, isOpen, logoSrc, onNavigate, membership, isCollapsed, onToggleCollapsed }) {
  const currentLogo = logoSrc || LOGO_HORIZONTAL
  const canManageBusiness = ['owner', 'admin'].includes(membership?.role)
  const visibleGroups = navigationGroups.filter((group) => group.label !== 'Presupuestos' || canManageBusiness)

  return (
    <aside
      className={`fixed inset-y-0 left-0 z-40 border-r border-[var(--brand-navy-dark)] bg-[var(--brand-navy)] text-white shadow-xl transition-[width,transform] duration-200 ease-out lg:translate-x-0 lg:shadow-none ${
        isCollapsed ? 'w-[5.25rem]' : 'w-72'
      } ${
        isOpen ? 'translate-x-0' : '-translate-x-full'
      }`}
    >
      <div className="flex h-full flex-col">
        <div className={`border-b border-white/10 py-5 ${isCollapsed ? 'px-3' : 'px-5'}`}>
          <div className={`flex items-center ${isCollapsed ? 'justify-center' : 'gap-3'}`}>
            <div className={`flex h-12 shrink-0 items-center rounded-md bg-white px-2 py-2 ${isCollapsed ? 'w-12' : 'w-36'}`}>
              <img
                src={currentLogo}
                alt={`${companyName} logo`}
                className="h-full w-full object-contain"
              />
            </div>
            {!isCollapsed && <div className="min-w-0">
              <p className="truncate text-lg font-semibold tracking-[0.14em]">
                {companyName}
              </p>
              <p className="mt-1 truncate text-xs leading-4 text-white/70">
                {COMPANY_TAGLINE}
              </p>
            </div>}
          </div>
          <button type="button" className={`mt-4 hidden min-h-10 items-center rounded-lg border border-white/15 text-xs font-semibold text-white/80 hover:bg-white/10 lg:flex ${isCollapsed ? 'w-full justify-center px-0' : 'w-full gap-2 px-3'}`} onClick={onToggleCollapsed} aria-label={isCollapsed ? 'Expandir menú lateral' : 'Plegar menú lateral'} title={isCollapsed ? 'Expandir menú' : 'Plegar menú'}>
            {isCollapsed ? <PanelLeftOpen size={18} aria-hidden="true" /> : <><PanelLeftClose size={18} aria-hidden="true" /><span>Plegar menú</span></>}
          </button>
        </div>

        <nav className={`min-h-0 flex-1 space-y-1 overflow-y-auto py-5 ${isCollapsed ? 'px-3' : 'px-4'}`} aria-label="Navegacion principal">
          <button type="button" aria-current={activePage === 'dashboard' ? 'page' : undefined} className={`mb-3 flex w-full items-center rounded-md py-3 text-left text-sm font-semibold transition focus:outline-none focus:ring-2 focus:ring-white/70 focus:ring-offset-2 focus:ring-offset-[#111827] ${isCollapsed ? 'justify-center px-0' : 'gap-3 px-3'} ${activePage === 'dashboard' ? 'bg-[var(--brand-orange)] text-white' : 'text-white/85 hover:bg-white/10 hover:text-white'}`} onClick={() => onNavigate('dashboard')} title={isCollapsed ? 'Inicio' : undefined}><Home size={19} aria-hidden="true" />{!isCollapsed && <span>Inicio</span>}</button>
          {visibleGroups.map((group) => {
            return <details key={group.label} open={!isCollapsed} className="group/section">
              {!isCollapsed && <summary className="flex cursor-pointer list-none items-center justify-between rounded-md px-3 py-2 text-[11px] font-bold uppercase tracking-[0.14em] text-white/55 hover:bg-white/10 hover:text-white [&::-webkit-details-marker]:hidden"><span>{group.label}</span><ChevronDown size={15} className="transition group-open/section:rotate-180" aria-hidden="true" /></summary>}
              <div className="mt-1 space-y-1 pb-2">
                {group.items.map((item) => { const Icon = item.icon; const isActive = activePage === item.id; return <button key={item.id} type="button" aria-current={isActive ? 'page' : undefined} className={`flex w-full items-center rounded-md py-2.5 text-left text-sm font-medium transition focus:outline-none focus:ring-2 focus:ring-white/70 focus:ring-offset-2 focus:ring-offset-[#111827] ${isCollapsed ? 'justify-center px-0' : 'gap-3 px-3'} ${isActive ? 'bg-[var(--brand-orange)] text-white shadow-sm' : 'text-white/78 hover:bg-white/10 hover:text-white'}`} onClick={() => onNavigate(item.id)} title={isCollapsed ? item.label : undefined}><Icon size={18} aria-hidden="true" />{!isCollapsed && <span>{item.label}</span>}</button> })}
              </div>
            </details>
          })}
        </nav>
      </div>
    </aside>
  )
}

export default Sidebar
