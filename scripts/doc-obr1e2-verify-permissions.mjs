import fs from 'node:fs/promises'
import crypto from 'node:crypto'
const base = process.env.DOC_OBR1C_BASE_URL || 'http://kong:8000'
const anonKey = process.env.DOC_OBR1C_ANON_KEY || 'e2e-anon-public-key'
const users = {
  owner: ['owner.e2e@example.test', 'E2e-Owner-Password-2026!'],
  admin: ['admin.e2e@example.test', 'E2e-Admin-Password-2026!'],
  employee: ['employee.e2e@example.test', 'E2e-Employee-Password-2026!'],
  other: ['owner-b.e2e@example.test', 'E2e-Owner-B-Password-2026!'],
}
async function signIn(credentials) {
  const response = await fetch(`${base}/auth/v1/token?grant_type=password`, { method: 'POST', headers: { apikey: anonKey, 'content-type': 'application/json' }, body: JSON.stringify({ email: credentials[0], password: credentials[1] }) })
  if (!response.ok) throw new Error(`signin ${credentials[0]} ${response.status}`)
  return (await response.json()).access_token
}
async function request(path, token, init = {}) { return fetch(`${base}${path}`, { ...init, headers: { apikey: anonKey, ...(token ? { authorization: `Bearer ${token}` } : {}), ...(init.headers || {}) } }) }
function assert(ok, message) { if (!ok) throw new Error(`DOC-OBR-1E.2 VERIFY FAIL: ${message}`); console.log(`PASS: ${message}`) }
const owner = await signIn(users.owner)
const admin = await signIn(users.admin)
const employee = await signIn(users.employee)
const other = await signIn(users.other)
const manifest = JSON.parse(await fs.readFile('/work/evidence/doc-obr1e2/dest-manifest.json', 'utf8'))
for (const row of manifest.documents) {
  const response = await request(`/storage/v1/object/authenticated/work-documents/${row.storage_path}`, owner)
  const bytes = Buffer.from(await response.arrayBuffer())
  assert(response.ok && bytes.length === row.downloaded_bytes && crypto.createHash('sha256').update(bytes).digest('hex') === row.sha256, `owner descarga y hash ${row.storage_path}`)
}
const technical = manifest.documents.find(row => row.document_type === 'technical_project')
const adminDownload = await request(`/storage/v1/object/authenticated/work-documents/${technical.storage_path}`, admin)
assert(adminDownload.ok, `admin documental descarga técnico (${adminDownload.status})`)
const employeeDownload = await request(`/storage/v1/object/authenticated/work-documents/${technical.storage_path}`, employee)
assert(!employeeDownload.ok, `employee denegado (${employeeDownload.status})`)
const externalDownload = await request(`/storage/v1/object/authenticated/work-documents/${technical.storage_path}`, other)
assert(!externalDownload.ok, `otra organización denegada (${externalDownload.status})`)
const anonDownload = await request(`/storage/v1/object/authenticated/work-documents/${technical.storage_path}`, null)
assert(!anonDownload.ok, `anon denegado (${anonDownload.status})`)
const direct = await request(`/storage/v1/object/work-documents/${technical.storage_path}`, null)
assert(!direct.ok, `ruta Storage directa sin autorización (${direct.status})`)
console.log('doc-obr1e2-verify-permissions: OK')
