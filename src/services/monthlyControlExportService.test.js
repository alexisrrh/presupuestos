import { describe, expect, it } from 'vitest'
import { buildMonthlyControlCsv, buildMonthlyControlRows } from './monthlyControlExportService'

describe('monthlyControlExportService', () => {
  const draft = {
    id: 'draft-1',
    worker_id: 'worker-1',
    period_start: '2027-01-01',
    period_end: '2027-01-31',
    status: 'needs_review',
    prepared_summary: {
      first_name: 'Ana',
      last_name: 'Prueba',
      days_with_activity: 2,
      registered_seconds: 9000,
      incomplete_sessions: 1,
      pending_corrections: 1,
      open_sessions: 0,
    },
  }

  it('builds authorized rows and keeps unavailable salary explicit', () => {
    const rows = buildMonthlyControlRows([draft], { 'draft-1': { available: true, reference_amount: 1800, adjustments_total: 25.5, orientative_total: 1825.5, currency: 'EUR' } }, true)
    expect(rows[0].worker).toBe('Ana Prueba')
    expect(rows[0].estimate).toBe('1825.50 EUR')
    expect(rows[0].warnings).toContain('Jornada incompleta')
    expect(buildMonthlyControlRows([draft], {}, false)[0].estimate).toBe('Estimación no disponible')
  })

  it('escapes formula-like values and emits Excel-compatible BOM CSV', () => {
    const csv = buildMonthlyControlCsv([{ ...buildMonthlyControlRows([draft])[0], worker: '=SUM(A1:A2)' }])
    expect(csv.startsWith('\uFEFF')).toBe(true)
    expect(csv).toContain("'=SUM(A1:A2)")
    expect(csv).toContain(';')
  })

  it('preserves Spanish text, decimal formatting and empty unknown values', () => {
    const row = buildMonthlyControlRows([{ ...draft, prepared_summary: { ...draft.prepared_summary, first_name: 'Álvaro', last_name: 'Muñoz' } }], { 'draft-1': { available: true, reference_amount: 1234.5, adjustments_total: -10.25, orientative_total: 1224.25, currency: 'EUR' } }, true)[0]
    const csv = buildMonthlyControlCsv([row])
    expect(csv).toContain('Álvaro Muñoz')
    expect(csv).toContain('1224.25 EUR')
    expect(csv).toContain('"-10.25 EUR"')
    const withoutSalary = buildMonthlyControlCsv(buildMonthlyControlRows([draft], {}, false))
    expect(withoutSalary).toContain(';"Pendiente";"";"";"Estimación no disponible"')
    expect(buildMonthlyControlCsv([])).toBe('\uFEFF"Periodo";"Trabajador";"Identificador interno";"Días con entrada registrada";"Tiempo entre fichajes (sin descontar pausas)";"Jornadas incompletas";"Incidencias pendientes";"Estado del borrador";"Estado de revisión";"Referencia salarial";"Ajustes autorizados";"Estimación bruta orientativa";"Observaciones y advertencias"\r\n')
  })
})
