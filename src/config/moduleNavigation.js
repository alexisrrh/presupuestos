import { CalendarClock, ClipboardList, Clock3, FilePlus2, FileText, Files, Gavel, HardHat, Settings, Users, AlertCircle, BarChart3 } from 'lucide-react'

export const moduleNavigation = [
  {
    id: 'module-personal',
    label: 'Personal',
    description: 'Personas, fichajes y documentación laboral.',
    icon: Users,
    items: [
      { id: 'workers', label: 'Trabajadores', description: 'Altas, accesos y fichas laborales.', icon: Users },
      { id: 'time-tracking', label: 'Mi fichaje', description: 'Registrar entrada o salida.', icon: Clock3 },
      { id: 'work-sessions', label: 'Jornadas', description: 'Revisar tramos e incidencias.', icon: CalendarClock },
      { id: 'documents', label: 'Documentación laboral', description: 'Expedientes y certificados autorizados.', icon: FileText },
    ],
  },
  {
    id: 'module-works',
    label: 'Obras',
    description: 'Obras, equipos y documentación de ejecución.',
    icon: HardHat,
    items: [{ id: 'works', label: 'Gestión de obras', description: 'Crear y seguir obras.', icon: HardHat }, { id: 'works-documents', target: 'works', label: 'Documentos de obra', description: 'Consultar documentación vinculada.', icon: FileText }],
  },
  {
    id: 'module-tenders',
    label: 'Licitaciones',
    description: 'Expedientes, estados y plazos.',
    icon: Gavel,
    items: [{ id: 'tenders', label: 'Expedientes', description: 'Consultar y crear licitaciones.', icon: Gavel }],
  },
  {
    id: 'module-budgets',
    label: 'Presupuestos',
    adminOnly: true,
    description: 'Propuestas, edición y exportación.',
    icon: Files,
    items: [{ id: 'budgets', label: 'Listado', description: 'Consultar presupuestos.', icon: Files }, { id: 'new-budget', label: 'Nuevo presupuesto', description: 'Crear una propuesta.', icon: FilePlus2 }],
  },
  {
    id: 'module-administration',
    label: 'Administración',
    description: 'Tareas, control e información de gestión.',
    icon: Settings,
    items: [
      { id: 'incidents', label: 'Incidencias', description: 'Solicitudes de corrección pendientes.', icon: AlertCircle },
      { id: 'labor-alerts', label: 'Alertas de personal', description: 'Excepciones detectadas para revisar.', icon: AlertCircle },
      { id: 'monthly-control', label: 'Control mensual', description: 'Preparar la revisión del periodo.', icon: ClipboardList },
      { id: 'work-reports', label: 'Informes', description: 'Consultar informes autorizados.', icon: BarChart3 },
      { id: 'settings', label: 'Configuración', description: 'Ajustes de la organización.', icon: Settings },
    ],
  },
]

export function getModuleForPage(page) {
  return moduleNavigation.find((module) => module.id === page || module.items.some((item) => item.id === page))?.id || null
}
