const madridClock = new Intl.DateTimeFormat('sv-SE', {
  timeZone: 'Europe/Madrid', year: 'numeric', month: '2-digit', day: '2-digit',
  hour: '2-digit', minute: '2-digit', hourCycle: 'h23',
})
const madridOffset = new Intl.DateTimeFormat('en-GB', {
  timeZone: 'Europe/Madrid', hour: '2-digit', timeZoneName: 'shortOffset',
})

export function toMadridWallTime(instant) {
  if (!instant) return ''
  const parts = Object.fromEntries(madridClock.formatToParts(new Date(instant)).map(({ type, value }) => [type, value]))
  return `${parts.year}-${parts.month}-${parts.day}T${parts.hour}:${parts.minute}`
}

export function madridWallTimeToIso(value) {
  if (!value) return null
  const match = /^(\d{4})-(\d{2})-(\d{2})T(\d{2}):(\d{2})$/.exec(value)
  if (!match) throw new Error('Introduce una fecha y una hora válidas.')
  const [, y, m, d, h, min] = match.map(Number)
  const wall = Date.UTC(y, m - 1, d, h, min)
  const candidates = new Set()
  for (const days of [-1, 0, 1]) {
    const zone = madridOffset.formatToParts(new Date(wall + days * 86_400_000)).find(({ type }) => type === 'timeZoneName')?.value
    const parts = /^GMT([+-])(\d{1,2})(?::(\d{2}))?$/.exec(zone || '')
    if (!parts) continue
    const minutes = (Number(parts[2]) * 60 + Number(parts[3] || 0)) * (parts[1] === '-' ? -1 : 1)
    const instant = new Date(wall - minutes * 60_000)
    if (toMadridWallTime(instant) === value) candidates.add(instant.toISOString())
  }
  if (candidates.size !== 1) throw new Error(candidates.size ? 'Esa hora se repite por el cambio horario. Pide a administración que revise la jornada.' : 'Esa hora no existe en el horario peninsular para la fecha indicada.')
  return [...candidates][0]
}
