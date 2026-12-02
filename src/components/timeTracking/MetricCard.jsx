export default function MetricCard({ label, value, tone = 'navy', icon: Icon }) {
  const toneClass = tone === 'orange' ? 'text-orange-700' : tone === 'amber' ? 'text-amber-700' : tone === 'slate' ? 'text-slate-700' : 'text-[#174f46]'
  return (
    <article className="rounded-2xl border border-[#e5ebe7] bg-white p-4 shadow-sm">
      <div className="flex items-start justify-between gap-3">
        <p className="text-xs font-semibold uppercase tracking-wide text-[#60706a]">{label}</p>
        {Icon && <Icon size={18} className="text-[#8a9992]" aria-hidden="true" />}
      </div>
      <p className={`mt-2 text-2xl font-bold ${toneClass}`}>{value}</p>
    </article>
  )
}
