import { describe, expect, it } from 'vitest'
import { madridWallTimeToIso, toMadridWallTime } from './madridWallTime'

describe('horas de corrección en España peninsular', () => {
  it('conserva las 17:00 en invierno y verano', () => {
    expect(madridWallTimeToIso('2026-12-04T17:00')).toBe('2026-12-04T16:00:00.000Z')
    expect(madridWallTimeToIso('2026-07-04T17:00')).toBe('2026-07-04T15:00:00.000Z')
    expect(toMadridWallTime('2026-12-04T08:03:23Z')).toBe('2026-12-04T09:03')
  })
  it('no inventa horas durante cambios estacionales ni fechas inexistentes', () => {
    expect(() => madridWallTimeToIso('2026-03-29T02:30')).toThrow('no existe')
    expect(() => madridWallTimeToIso('2026-10-25T02:30')).toThrow('se repite')
    expect(() => madridWallTimeToIso('2026-02-31T12:00')).toThrow()
    expect(madridWallTimeToIso('')).toBeNull()
  })
})
