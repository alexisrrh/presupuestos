import { describe, expect, it } from 'vitest'
import { monthKey, monthStart, MonthlyControlError } from './monthlyControlService'

describe('monthlyControlService', () => {
  it('calcula el mes y el primer día con la convención del contrato', () => {
    expect(monthKey(new Date('2026-11-26T10:00:00Z'))).toBe('2026-11')
    expect(monthStart('2026-11')).toBe('2026-11-01')
  })

  it('expone errores de conflicto como errores específicos de revisión', () => {
    const error = new MonthlyControlError('Recarga', 'CONFLICT')
    expect(error.name).toBe('MonthlyControlError')
    expect(error.code).toBe('CONFLICT')
  })
})

\n