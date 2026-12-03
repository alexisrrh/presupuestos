import crypto from 'node:crypto'
const base = process.env.OBR1_BASE_URL || 'http://kong:8000'
const apikey = process.env.OBR1_ANON_KEY || 'e2e-anon-public-key'
const secret = 'e2e-jwt-secret-with-at-least-thirty-two-characters'
const org = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa'
const owner = '11111111-1111-1111-1111-111111111111'
const admin = '22222222-2222-2222-2222-222222222222'
const employee = '33333333-3333-3333-3333-333333333333'
const tender = 'eeeeeeee-eeee-eeee-eeee-eeeeeeeeeee1'
const enc = value => Buffer.from(JSON.stringify(value)).toString('base64url')
function token(sub) { const h = enc({ alg: 'HS256', typ: 'JWT' }); const p = enc({ sub, role: 'authenticated', aud: 'authenticated', iss: 'supabase', iat: Math.floor(Date.now()/1000), exp: Math.floor(Date.now()/1000)+3600 }); return `${h}.${p}.${crypto.createHmac('sha256', secret).update(`${h}.${p}`).digest('base64url')}` }
async function request(path, method, body, sub) { const headers = { apikey, 'content-type': 'application/json' }; if (sub) headers.authorization = `Bearer ${token(sub)}`; const response = await fetch(`${base}${path}`, { method, headers, body: body ? JSON.stringify(body) : undefined }); const text = await response.text(); let data; try { data = text ? JSON.parse(text) : null } catch { data = text }; return { status: response.status, data } }
function assert(ok, message) { if (!ok) throw new Error(`OBR1 HTTP FAIL: ${message}`) }
const identifier = `OBR1-HTTP-${Date.now()}`
const created = await request('/rest/v1/rpc/create_work','POST',{ payload: { organization_id: org, tender_id: tender, internal_identifier: identifier, work_code: identifier, name: 'Obra HTTP ficticia' } }, owner)
assert(created.status === 200 && created.data?.id, `owner create ${created.status}`)
const awarded = await request(`/rest/v1/tenders?organization_id=eq.${org}&status=eq.awarded&select=id,title,internal_identifier,status`,'GET',null,owner)
assert(awarded.status === 200 && awarded.data?.some(row => row.id === tender), `awarded tender listing ${awarded.status}`)
const id = created.data.id
const listed = await request(`/rest/v1/works?id=eq.${id}&select=id,status,revision,tender_id`,'GET',null,admin)
assert(listed.status === 200 && listed.data?.length === 1, `admin read ${listed.status}`)
const updated = await request('/rest/v1/rpc/update_work','POST',{ work_id:id, payload:{ locality:'Madrid' }, expected_revision:1 },admin)
assert(updated.status === 200 && updated.data?.revision === 2, `admin update ${updated.status}`)
const conflict = await request('/rest/v1/rpc/update_work','POST',{ work_id:id, payload:{ name:'Obsoleta' }, expected_revision:1 },owner)
assert(conflict.status === 409, `conflict ${conflict.status}`)
const employeeRead = await request(`/rest/v1/works?id=eq.${id}&select=id`,'GET',null,employee)
assert(employeeRead.status === 200 && employeeRead.data?.length === 0, `employee read ${employeeRead.status}`)
const payrollRead = await request(`/rest/v1/works?id=eq.${id}&select=id`,'GET',null,'55555555-5555-5555-5555-555555555555')
assert(payrollRead.status === 200 && payrollRead.data?.length === 0, `admin without works capability read ${payrollRead.status}`)
const anonWrite = await request('/rest/v1/rpc/create_work','POST',{ payload:{ organization_id:org,tender_id:tender,name:'Anon' } },null)
assert([401,403,404].includes(anonWrite.status), `anon write ${anonWrite.status}`)
console.log(JSON.stringify({ result:'phase_obr1_http_matrix: OK', statuses:{ create:created.status, awarded:awarded.status, read:listed.status, update:updated.status, conflict:conflict.status, employeeRead:employeeRead.status, payrollRead:payrollRead.status, anonWrite:anonWrite.status } }))
