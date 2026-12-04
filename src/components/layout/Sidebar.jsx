import { ChevronDown, Home, PanelLeftClose, PanelLeftOpen } from 'lucide-react'
import { COMPANY_NAME, COMPANY_TAGLINE, LOGO_HORIZONTAL } from '../../config/branding'
import { moduleNavigation, getModuleForPage } from '../../config/moduleNavigation'

function Sidebar({ activePage, companyName = COMPANY_NAME, isOpen, logoSrc, onNavigate, membership, isCollapsed, onToggleCollapsed }) {
  const currentLogo = logoSrc || LOGO_HORIZONTAL
  const canManageBusiness = ['owner', 'admin'].includes(membership?.role)
  const visibleModules = moduleNavigation.filter((module) => !module.adminOnly || canManageBusiness)
  const activeModule = getModuleForPage(activePage)

  return <aside className={`fixed inset-y-0 left-0 z-40 border-r border-[var(--brand-navy-dark)] bg-[var(--brand-navy)] text-white shadow-xl transition-[width,transform] duration-200 ease-out lg:translate-x-0 lg:shadow-none ${isCollapsed ? 'w-[5.25rem]' : 'w-72'} ${isOpen ? 'translate-x-0' : '-translate-x-full'}`}>
    <div className="flex h-full flex-col">
      <div className={`border-b border-white/10 py-5 ${isCollapsed ? 'px-3' : 'px-5'}`}><div className={`flex items-center ${isCollapsed ? 'justify-center' : 'gap-3'}`}><div className={`flex h-12 shrink-0 items-center rounded-md bg-white px-2 py-2 ${isCollapsed ? 'w-12' : 'w-36'}`}><img src={currentLogo} alt={`${companyName} logo`} className="h-full w-full object-contain" /></div>{!isCollapsed && <div className="min-w-0"><p className="truncate text-lg font-semibold tracking-[0.14em]">{companyName}</p><p className="mt-1 truncate text-xs leading-4 text-white/70">{COMPANY_TAGLINE}</p></div>}</div><button type="button" className={`mt-4 hidden min-h-10 items-center rounded-lg border border-white/15 text-xs font-semibold text-white/80 hover:bg-white/10 lg:flex ${isCollapsed ? 'w-full justify-center px-0' : 'w-full gap-2 px-3'}`} onClick={onToggleCollapsed} aria-label={isCollapsed ? 'Expandir menú lateral' : 'Plegar menú lateral'} title={isCollapsed ? 'Expandir menú' : 'Plegar menú'}>{isCollapsed ? <PanelLeftOpen size={18} aria-hidden="true" /> : <><PanelLeftClose size={18} aria-hidden="true" /><span>Plegar menú</span></>}</button></div>
      <nav className={`min-h-0 flex-1 space-y-1 overflow-y-auto py-5 ${isCollapsed ? 'px-3' : 'px-4'}`} aria-label="Navegacion principal">
        <button type="button" aria-current={activePage === 'dashboard' ? 'page' : undefined} className={`mb-3 flex w-full items-center rounded-md py-3 text-left text-sm font-semibold ${isCollapsed ? 'justify-center px-0' : 'gap-3 px-3'} ${activePage === 'dashboard' ? 'bg-[var(--brand-orange)] text-white' : 'text-white/85 hover:bg-white/10 hover:text-white'}`} onClick={() => onNavigate('dashboard')} title={isCollapsed ? 'Inicio' : undefined}><Home size={19} aria-hidden="true" />{!isCollapsed && <span>Inicio</span>}</button>
        {visibleModules.map((module) => { const Icon = module.icon; const selected = activeModule === module.id; const defaultPage = module.items[0]?.id || module.id; return <details key={module.id} open={selected || !isCollapsed} className="group/section"><summary role="button" aria-label={module.label} onClick={() => onNavigate(defaultPage)} className={`flex cursor-pointer list-none items-center justify-between rounded-md py-3 text-sm font-semibold [&::-webkit-details-marker]:hidden ${isCollapsed ? 'justify-center px-0' : 'gap-2 px-3'} ${selected ? 'bg-white/10 text-white' : 'text-white/80 hover:bg-white/10 hover:text-white'}`} title={isCollapsed ? module.label : undefined}><span className="flex items-center gap-3"><Icon size={19} aria-hidden="true" />{!isCollapsed && <span>{module.label}</span>}</span>{!isCollapsed && <ChevronDown size={15} className="transition group-open/section:rotate-180" aria-hidden="true" />}</summary>{!isCollapsed && <div className="ml-4 mt-1 space-y-1 border-l border-white/15 pb-2 pl-3">{module.items.filter((item, index, list) => list.findIndex((candidate) => candidate.id === item.id) === index).map((item) => <button key={item.id} type="button" onClick={() => onNavigate(item.id)} className={`flex w-full rounded-md px-3 py-2 text-left text-xs font-medium ${activePage === item.id ? 'bg-[var(--brand-orange)] text-white' : 'text-white/70 hover:bg-white/10 hover:text-white'}`}>{item.label}</button>)}</div>}</details> })}
      </nav>
    </div>
  </aside>
}

export default Sidebar
