const madridDate = new Intl.DateTimeFormat('en-CA', { timeZone: 'Europe/Madrid', year: 'numeric', month: '2-digit', day: '2-digit' })

export function madridDay(now = new Date()) {
  const values = Object.fromEntries(madridDate.formatToParts(now).map(({ type, value }) => [type, value]))
  return `${values.year}-${values.month}-${values.day}`
}

const safeEmail = /^[A-Za-z0-9._+%-]+@[A-Za-z0-9-]+(?:\.[A-Za-z0-9-]+)+$/
export const clockDateLabel = date => date.split('-').reverse().join('/')

export function getReminderWindow(now = new Date()) {
  const today = madridDay(now)
  const to = new Date(Date.parse(today + 'T00:00:00Z') - 86_400_000).toISOString().slice(0, 10)
  return { from: to.slice(0, 8) + '01', to, deadline: today }
}

export function asReminderDraft(worker, dates, today = madridDay()) {
  if (!worker?.access_enabled || worker.email_status !== 'valid' || !safeEmail.test(worker.email || '')
      || !(worker.missing_dates?.length || worker.incomplete_dates?.length)
      || !dates?.deadline || dates.deadline < today) return null
  const recipient = worker.email
  const subject = 'PRITECA | Revisión de fichajes'
  const body = [
    `Hola ${worker.first_name},`,
    '',
    `Por favor, revisa tus fichajes del ${clockDateLabel(dates.from)} al ${clockDateLabel(dates.to)} antes del ${clockDateLabel(dates.deadline)} (inclusive).`,
    'Si falta una entrada o una salida, entra en PRITECA Gestión > Mi fichaje > ¿Olvidaste fichar? y solicita la corrección con la hora real.',
    'Si ya solicitaste la corrección o el registro es correcto, avisa a Administración.',
    '',
    'Gracias,',
    'Administración de PRITECA',
  ].join('\n')
  // Un destinatario. Ningún mensaje se envía al preparar o abrir un borrador.
  const destination = encodeURIComponent(recipient).replace('%40', '@')
  return { recipient, subject, body, uri: `mailto:${destination}?subject=${encodeURIComponent(subject)}&body=${encodeURIComponent(body)}` }
}
