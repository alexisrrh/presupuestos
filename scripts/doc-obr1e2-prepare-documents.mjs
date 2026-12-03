const base = process.env.DOC_OBR1C_BASE_URL || 'http://kong:8000'
const anonKey = process.env.DOC_OBR1C_ANON_KEY || 'e2e-anon-public-key'
const users = {
  owner: ['owner.e2e@example.test', 'E2e-Owner-Password-2026!'],
  admin: ['admin.e2e@example.test', 'E2e-Admin-Password-2026!'],
  employee: ['employee.e2e@example.test', 'E2e-Employee-Password-2026!'],
  other: ['owner-b.e2e@example.test', 'E2e-Owner-B-Password-2026!'],
}
const orgA = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa'
const orgB = 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb'
async function signIn([email, password]) {
  const response = await fetch(`${base}/auth/v1/token?grant_type=password`, { method: 'POST', headers: { apikey: anonKey, 'content-type': 'application/json' }, body: JSON.stringify({ email, password }) })
  if (!response.ok) throw new Error(`signin ${email} ${response.status}`)
  return (await response.json()).access_token
}
async function request(path, token, init = {}) {
  return fetch(`${base}${path}`, { ...init, headers: { apikey: anonKey, ...(token ? { authorization: `Bearer ${token}` } : {}), ...(init.headers || {}) } })
}
function assert(ok, message) { if (!ok) throw new Error(`DOC-OBR-1E.2 FAIL: ${message}`); console.log(`PASS: ${message}`) }
const owner = await signIn(users.owner)
const admin = await signIn(users.admin)
const employee = await signIn(users.employee)
const other = await signIn(users.other)
const suffix = Date.now().toString(36)
const createWork = async (org, token, name) => {
  const response = await request('/rest/v1/rpc/create_work', token, { method: 'POST', headers: { 'content-type': 'application/json' }, body: JSON.stringify({ payload: { organization_id: org, tender_id: 'eeeeeeee-eeee-eeee-eeee-eeeeeeeeeee1', internal_identifier: `DOC-OBR-1E2-${suffix}-${org === orgA ? 'A' : 'B'}`, name } }) })
  assert(response.ok, `obra ${org === orgA ? 'A' : 'B'} creada (${response.status})`)
  return response.json()
}
const makeAwardedTender = async (org, token, label) => {
  const response = await request('/rest/v1/rpc/create_tender', token, { method: 'POST', headers: { 'content-type': 'application/json' }, body: JSON.stringify({ payload: { organization_id: org, title: `Licitación ficticia ${label} ${suffix}`, internal_identifier: `DOC-OBR-1E2-LIC-${label}-${suffix}` } }) })
  assert(response.ok, `licitación ${label} creada (${response.status})`)
  const tender = await response.json()
  let revision = tender.revision
  for (const next_status of ['offer_preparation', 'submitted', 'awarded']) {
    const transition = await request('/rest/v1/rpc/change_tender_status', token, { method: 'POST', headers: { 'content-type': 'application/json' }, body: JSON.stringify({ tender_id: tender.id, next_status, expected_revision: revision }) })
    assert(transition.ok, `licitación ${label} pasa a ${next_status} (${transition.status})`)
    revision += 1
  }
  return { ...tender, revision }
}
const tenderA = await makeAwardedTender(orgA, owner, 'A')
const workA = await request('/rest/v1/rpc/create_work', owner, { method: 'POST', headers: { 'content-type': 'application/json' }, body: JSON.stringify({ payload: { organization_id: orgA, tender_id: tenderA.id, internal_identifier: `DOC-OBR-1E2-${suffix}-A`, name: 'Obra ficticia recuperación A' } }) }).then(async response => { assert(response.ok, `obra A creada (${response.status})`); return response.json() })
const tenderB = await makeAwardedTender(orgB, other, 'B')
const workB = await request('/rest/v1/rpc/create_work', other, { method: 'POST', headers: { 'content-type': 'application/json' }, body: JSON.stringify({ payload: { organization_id: orgB, tender_id: tenderB.id, internal_identifier: `DOC-OBR-1E2-${suffix}-B`, name: 'Obra ficticia recuperación B' } }) }).then(async response => { assert(response.ok, `obra B creada (${response.status})`); return response.json() })
const createDoc = async (work, type, path, title, byteSize, token = owner) => {
  const response = await request('/rest/v1/rpc/create_work_document', token, { method: 'POST', headers: { 'content-type': 'application/json' }, body: JSON.stringify({ payload: { organization_id: work.organization_id, work_id: work.id, document_type: type, title, original_name: `${title}.pdf`, mime_type: 'application/pdf', byte_size: byteSize, storage_path: path } }) })
  assert(response.ok, `metadatos ${title} (${response.status})`)
  return response.json()
}
const pathA1 = `${orgA}/${workA.id}/technical/${suffix}-v1.pdf`
const pathA2 = `${orgA}/${workA.id}/technical/${suffix}-v2.pdf`
const pathABilling = `${orgA}/${workA.id}/billing/${suffix}-billing.pdf`
const docA = await createDoc(workA, 'technical_project', pathA1, 'Proyecto técnico v1', 24)
const billing = await createDoc(workA, 'billing', pathABilling, 'Certificación económica', 19)
const upload = async (path, token, contents) => {
  const response = await request(`/storage/v1/object/work-documents/${path}`, token, { method: 'POST', headers: { 'content-type': 'application/pdf', 'x-upsert': 'false' }, body: contents })
  assert(response.ok, `objeto ${path.split('/').pop()} (${response.status})`)
}
await upload(pathA1, admin, 'DOC-OBR-1E2-TECHNICAL-V1')
await upload(pathABilling, owner, 'DOC-OBR-1E2-BILLING')
const versionResponse = await request('/rest/v1/rpc/create_work_document_version', owner, { method: 'POST', headers: { 'content-type': 'application/json' }, body: JSON.stringify({ p_document_id: docA.document_id, payload: { title: 'Proyecto técnico v2', original_name: 'Proyecto técnico v2.pdf', mime_type: 'application/pdf', byte_size: 24, storage_path: pathA2 }, p_expected_version: 1 }) })
assert(versionResponse.ok, `segunda versión (${versionResponse.status})`)
await upload(pathA2, admin, 'DOC-OBR-1E2-TECHNICAL-V2')
const forbidden = await request(`/storage/v1/object/authenticated/work-documents/${pathABilling}`, employee)
assert(!forbidden.ok, `employee no descarga económico (${forbidden.status})`)
const external = await request(`/storage/v1/object/authenticated/work-documents/${pathA1}`, other)
assert(!external.ok, `otra organización no descarga (${external.status})`)
const check = await request('/rest/v1/work_documents?select=id,organization_id,work_id,document_type,storage_path,version,status&order=created_at.asc', owner)
assert(check.ok, `consulta de metadatos (${check.status})`)
console.log(`DOCS ${JSON.stringify(await check.json())}`)
console.log(`WORK_B ${workB.id}`)
console.log('doc-obr1e2-prepare-documents: OK')
