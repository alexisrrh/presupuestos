const styles = {
  open: 'bg-amber-100 text-amber-800',
  closed: 'bg-emerald-100 text-emerald-800',
  voided: 'bg-slate-200 text-slate-700',
  pending: 'bg-orange-100 text-orange-800',
  approved: 'bg-emerald-100 text-emerald-800',
  rejected: 'bg-red-100 text-red-800',
}

const labels = {
  open: 'Abierta',
  closed: 'Cerrada',
  voided: 'Anulada',
  pending: 'Pendiente',
  approved: 'Aprobada',
  rejected: 'Rechazada',
}

export default function StatusBadge({ status, label }) {
  return (
    <span className={`inline-flex items-center rounded-full px-3 py-1 text-xs font-bold ${styles[status] || 'bg-slate-100 text-slate-700'}`}>
      {label || labels[status] || status || 'Sin estado'}
    </span>
  )
}
