import crypto from 'node:crypto'

const base = process.env.LIC1_BASE_URL || 'http://kong:8000'
const apikey = process.env.LIC1_ANON_KEY || 'e2e-anon-public-key'
const secret = 'e2e-jwt-secret-with-at-least-thirty-two-characters'
const org = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa'
const owner = '11111111-1111-1111-1111-111111111111'
const admin = '22222222-2222-2222-2222-222222222222'
const employee = '33333333-3333-3333-3333-333333333333'

function token(sub, role = 'authenticated') {
  const enc = value => Buffer.from(JSON.stringify(value)).toString('base64url')
  const header = enc({ alg: 'HS256', typ: 'JWT' })
  const payload = enc({ sub, role, aud: 'authenticated', iss: 'supabase', iat: Math.floor(Date.now() / 1000), exp: Math.floor(Date.now() / 1000) + 3600 })
  const signature = crypto.createHmac('sha256', secret).update(`${header}.${payload}`).digest('base64url')
  return `${header}.${payload}.${signature}`
}

async function request(path, method, body, sub) {
  const headers = { apikey, 'content-type': 'application/json' }
  if (sub) headers.authorization = `Bearer ${token(sub)}`
  const response = await fetch(`${base}${path}`, { method, headers, body: body ? JSON.stringify(body) : undefined })
  const text = await response.text()
  let data
  try { data = text ? JSON.parse(text) : null } catch { data = text }
  return { status: response.status, data }
}

function assert(condition, message) { if (!condition) throw new Error(`LIC1 HTTP FAIL: ${message}`) }

const identifier = `LIC1-HTTP-${Date.now()}`
const payload = { organization_id: org, internal_identifier: identifier, external_reference: `HTTP-${Date.now()}`, contracting_body: 'Organismo E2E', title: 'Expediente HTTP ficticio' }
const created = await request('/rest/v1/rpc/create_tender', 'POST', { payload }, owner)
assert(created.status === 200, `owner create status ${created.status}`)
const tenderId = created.data?.id
assert(tenderId, 'owner create returned id')
const listed = await request(`/rest/v1/tenders?id=eq.${tenderId}&select=id,revision,status`, 'GET', null, owner)
assert(listed.status === 200 && listed.data?.length === 1, 'owner can read created tender')
const updated = await request('/rest/v1/rpc/update_tender', 'POST', { tender_id: tenderId, payload: { locality: 'Madrid' }, expected_revision: 1 }, admin)
assert(updated.status === 200 && updated.data?.revision === 2, `authorized admin update status ${updated.status}`)
const conflict = await request('/rest/v1/rpc/update_tender', 'POST', { tender_id: tenderId, payload: { title: 'Obsoleto' }, expected_revision: 1 }, owner)
assert(conflict.status === 409, `stale revision status ${conflict.status}`)
const employeeRead = await request(`/rest/v1/tenders?id=eq.${tenderId}&select=id`, 'GET', null, employee)
assert(employeeRead.status === 200 && employeeRead.data?.length === 0, 'employee cannot read administrative tender')
const anonWrite = await request('/rest/v1/rpc/create_tender', 'POST', { payload }, null)
assert([401, 403, 404].includes(anonWrite.status), `anon denied status ${anonWrite.status}`)
console.log(JSON.stringify({ result: 'phase_lic1_http_matrix: OK', tenderId, statuses: { create: created.status, read: listed.status, update: updated.status, conflict: conflict.status, employeeRead: employeeRead.status, anonWrite: anonWrite.status } }))
