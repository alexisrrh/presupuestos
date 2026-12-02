import CorrectionRequestsPanel from '../components/timeTracking/CorrectionRequestsPanel'

export default function Incidents() {
  return <section className="space-y-5" aria-labelledby="incidents-title">
    <header>
      <p className="text-xs font-semibold uppercase tracking-[0.14em] text-[#60706a]">Administración</p>
      <h1 id="incidents-title" className="mt-1 text-2xl font-semibold text-[#1f2933]">Incidencias</h1>
      <p className="mt-2 text-sm text-[#60706a]">Revisa y resuelve solicitudes de corrección sin alterar el registro original.</p>
    </header>
    <CorrectionRequestsPanel />
  </section>
}
