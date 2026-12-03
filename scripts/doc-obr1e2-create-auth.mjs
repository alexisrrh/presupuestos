const base = process.env.DOC_OBR1C_BASE_URL || 'http://kong:8000'
const anonKey = process.env.DOC_OBR1C_ANON_KEY || 'e2e-anon-public-key'
const users = [
  ['owner.e2e@example.test', 'E2e-Owner-Password-2026!'],
  ['admin.e2e@example.test', 'E2e-Admin-Password-2026!'],
  ['payroll.e2e@example.test', 'E2e-Payroll-Password-2026!'],
  ['employee.e2e@example.test', 'E2e-Employee-Password-2026!'],
  ['owner-b.e2e@example.test', 'E2e-Owner-B-Password-2026!'],
]
for (const [email, password] of users) {
  const response = await fetch(`${base}/auth/v1/signup`, {
    method: 'POST',
    headers: { apikey: anonKey, 'content-type': 'application/json' },
    body: JSON.stringify({ email, password }),
  })
  if (!response.ok && response.status !== 422) {
    throw new Error(`signup ${email} ${response.status}`)
  }
  console.log(`AUTH ${email} ${response.status === 422 ? 'EXISTING' : 'CREATED'}`)
}
