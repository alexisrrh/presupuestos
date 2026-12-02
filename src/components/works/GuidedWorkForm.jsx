import { useMemo, useState } from 'react'

const steps = [
  { title: 'Identificación y vinculación', hint: 'Relaciona la obra con una licitación y sus referencias.' },
  { title: 'Datos de la obra', hint: 'Indica el nombre y el lugar de ejecución.' },
  { title: 'Fechas', hint: 'Añade las fechas previstas cuando estén disponibles.' },
  { title: 'Revisión y confirmación', hint: 'Comprueba la información antes de guardar.' },
]

export default function GuidedWorkForm({ value, tenders, budgets, busy, onChange, onCancel, onSubmit }) {
  const [step, setStep] = useState(0)
  const [visited, setVisited] = useState([0])
  const summary = useMemo(() => `${value.name || 'Nueva obra'} · ${value.locality || 'Ubicación pendiente'}`, [value.name, value.locality])
  const input = (key, label, type = 'text', required = false) => <label key={key} className="text-sm font-semibold">{label}{required && ' *'}<input id={`work-${key}`} required={required} type={type} value={value[key] || ''} onChange={(e) => onChange(key, e.target.value)} className="mt-1 min-h-11 w-full rounded-xl border p-3" /></label>
  const goTo = next => { setStep(next); setVisited(current => current.includes(next) ? current : [...current, next]) }
  const validateCurrent = () => { const form = document.getElementById('guided-work-form'); const invalid = [...(form?.querySelectorAll('input, select, textarea') || [])].find(field => !field.checkValidity()); if (invalid) { invalid.reportValidity(); return false } return true }
  const continueStep = () => { if (validateCurrent() && step < steps.length - 1) goTo(step + 1) }
  return <form id="guided-work-form" onSubmit={onSubmit} className="space-y-4" aria-label="Formulario guiado de obra">
    <ol className="grid gap-2 sm:grid-cols-4" aria-label="Pasos del alta de obra">{steps.map((item, index) => <li key={item.title} aria-current={index === step ? 'step' : undefined} className={`rounded-xl p-3 text-xs font-bold ${index === step ? 'bg-[var(--brand-navy)] text-white' : visited.includes(index) ? 'bg-[#dcece4] text-[var(--brand-navy)]' : 'bg-[#eef4f1] text-[var(--brand-navy)]'}`}><span className="mr-1">{index + 1}.</span>{item.title}</li>)}</ol>
    <p className="text-sm text-[#60706a]" aria-live="polite">Paso {step + 1} de {steps.length}: {steps[step].hint}</p>
    <section className="rounded-2xl border border-[#dbe5e0] bg-white p-4" aria-labelledby={`work-step-${step}`}><h3 id={`work-step-${step}`} className="font-semibold text-[#111827]">{steps[step].title}</h3><div className="mt-4 grid gap-4 sm:grid-cols-2">
      {step === 0 && <><label className="text-sm font-semibold sm:col-span-2">Licitación adjudicada *<select required value={value.tender_id} onChange={e => onChange('tender_id', e.target.value)} disabled={Boolean(value.id)} className="mt-1 min-h-11 w-full rounded-xl border p-3"><option value="">Selecciona una licitación</option>{tenders.map(t => <option key={t.id} value={t.id}>{t.internal_identifier} — {t.title}</option>)}</select></label>{input('internal_identifier', 'Identificador interno', 'text', true)}{input('work_code', 'Código de obra')}<label className="text-sm font-semibold">Presupuesto vinculado<select value={value.budget_id} onChange={e => onChange('budget_id', e.target.value)} className="mt-1 min-h-11 w-full rounded-xl border p-3"><option value="">Sin asociar</option>{budgets.map(b => <option key={b.id} value={b.id}>{b.budget_number} — {b.project_name || 'Sin título'}</option>)}</select></label></>}
      {step === 1 && <>{input('name', 'Nombre de obra', 'text', true)}{input('execution_location', 'Lugar de ejecución')}{input('locality', 'Localidad')}{input('province', 'Provincia')}</>}
      {step === 2 && <>{input('planned_start_date', 'Inicio previsto', 'date')}{input('planned_end_date', 'Fin previsto', 'date')}</>}
      {step === 3 && <><label className="text-sm font-semibold sm:col-span-2">Observaciones<textarea id="work-observations" value={value.observations || ''} onChange={e => onChange('observations', e.target.value)} className="mt-1 min-h-24 w-full rounded-xl border p-3" /></label><div className="sm:col-span-2 rounded-xl bg-[#f5f8f6] p-3 text-sm text-[#60706a]"><strong className="text-[#18323e]">Resumen:</strong> {summary}</div><dl className="sm:col-span-2 grid gap-2 text-sm sm:grid-cols-2"><div><dt className="font-semibold">Identificador</dt><dd>{value.internal_identifier || 'Pendiente'}</dd></div><div><dt className="font-semibold">Fechas</dt><dd>{value.planned_start_date || 'Sin inicio'} → {value.planned_end_date || 'Sin fin'}</dd></div></dl></>}
    </div></section>
    <div className="flex flex-wrap justify-between gap-2"><button type="button" onClick={() => step > 0 ? goTo(step - 1) : onCancel()} className="min-h-11 rounded-xl border px-5 font-bold">{step > 0 ? 'Atrás' : 'Cancelar'}</button><div className="flex gap-2">{step < steps.length - 1 ? <button type="button" onClick={continueStep} className="min-h-11 rounded-xl bg-[var(--brand-navy)] px-5 font-bold text-white">Continuar</button> : <button type="submit" disabled={busy} className="min-h-11 rounded-xl bg-[var(--brand-navy)] px-5 font-bold text-white">{busy ? 'Guardando…' : 'Confirmar y guardar obra'}</button>}</div></div>
  </form>
}
