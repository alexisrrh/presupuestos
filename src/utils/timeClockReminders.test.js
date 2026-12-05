import { describe, expect, it } from 'vitest'
import { asReminderDraft, getReminderWindow } from './timeClockReminders'

const worker = { first_name: 'Persona ficticia', email: 'ficha+grupo@example.test', email_status: 'valid', access_enabled: true, missing_dates: ['2026-12-01'], incomplete_dates: [] }
const dates = { from: '2026-12-01', to: '2026-12-03', deadline: '2026-12-07' }

describe('borradores de recordatorios de fichaje', () => {
  it('prepara solo un destinatario y comunica la fecha límite sin alterar horas', () => {
    const draft = asReminderDraft(worker, dates, '2026-12-04')
    expect(draft.uri.startsWith('mailto:ficha%2Bgrupo@example.test?')).toBe(true)
    expect(draft.body).toContain('07/12/2026 (inclusive)')
    expect(draft.body).toContain('hora real')
    expect(draft.body).not.toContain('ausencia')
  })
  it('no prepara borradores sin acceso, sin incidencias, con correo compartido o fecha vencida', () => {
    for (const blocked of [
      { access_enabled: false }, { missing_dates: [] }, { email_status: 'shared' },
      { email: 'a@example.test,b@example.test' }, { email: 'a@example.test?bcc=x@example.test' },
    ]) expect(asReminderDraft({ ...worker, ...blocked }, dates, '2026-12-04')).toBeNull()
    expect(asReminderDraft(worker, dates, '2026-12-08')).toBeNull()
  })
  it('empieza el mes mostrando el último periodo terminado en Madrid', () => {
    expect(getReminderWindow(new Date('2026-11-30T23:10:00Z')))
      .toEqual({ from: '2026-11-01', to: '2026-11-30', deadline: '2026-12-01' })
  })
})
