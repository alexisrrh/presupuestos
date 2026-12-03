const base = process.env.DOC_OBR1C_BASE_URL || 'http://kong:8000'
const anonKey = process.env.DOC_OBR1C_ANON_KEY || 'e2e-anon-public-key'
const users = {
  owner: ['owner.e2e@example.test', 'E2e-Owner-Password-2026!'],
  admin: ['admin.e2e@example.test', 'E2e-Admin-Password-2026!'],
  payroll: ['payroll.e2e@example.test', 'E2e-Payroll-Password-2026!'],
  employee: ['employee.e2e@example.test', 'E2e-Employee-Password-2026!'],
  other: ['owner-b.e2e@example.test', 'E2e-Owner-B-Password-2026!'],
}
const org = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa'
async function signIn([email, password]) {
  const response = await fetch(`${base}/auth/v1/token?grant_type=password`, { method:'POST', headers:{ apikey:anonKey, 'content-type':'application/json' }, body:JSON.stringify({ email,password }) })
  if (!response.ok) throw new Error(`signin ${email} ${response.status}`)
  return (await response.json()).access_token
}
async function request(path, token, init = {}) {
  const headers = { apikey:anonKey, ...(token ? { authorization:`Bearer ${token}` } : {}), ...(init.headers || {}) }
  return fetch(`${base}${path}`, { ...init, headers })
}
function assert(ok, message) { if (!ok) throw new Error(`DOC-OBR-1C FAIL: ${message}`); console.log(`PASS: ${message}`) }
const owner = await signIn(users.owner)
const admin = await signIn(users.admin)
const payroll = await signIn(users.payroll)
const employee = await signIn(users.employee)
const other = await signIn(users.other)
const suffix = Date.now().toString(36)
const workResponse = await request('/rest/v1/rpc/create_work', owner, { method:'POST', headers:{'content-type':'application/json'}, body:JSON.stringify({ payload:{ organization_id:org, tender_id:'eeeeeeee-eeee-eeee-eeee-eeeeeeeeeee1', internal_identifier:`DOC-OBR-1C-${suffix}`, name:'Obra Storage ficticia' } }) })
assert(workResponse.ok, `obra creada (${workResponse.status})`)
const work = await workResponse.json()
const technicalPath = `${org}/${work.id}/technical/${suffix}.pdf`
const financialPath = `${org}/${work.id}/billing/${suffix}.pdf`
const create = async (document_type, storage_path, title) => request('/rest/v1/rpc/create_work_document', owner, { method:'POST', headers:{'content-type':'application/json'}, body:JSON.stringify({ payload:{ organization_id:org, work_id:work.id, document_type, title, storage_path, mime_type:'application/pdf', byte_size:32 } }) })
const technical = await create('technical_project', technicalPath, 'Proyecto técnico Storage')
const financial = await create('billing', financialPath, 'Factura Storage ficticia')
assert(technical.ok && financial.ok, `metadatos con rutas privadas (${technical.status}/${financial.status})`)
const upload = await request(`/storage/v1/object/work-documents/${technicalPath}`, admin, { method:'POST', headers:{'content-type':'application/pdf','x-upsert':'false'}, body:'DOC-OBR-1C-TECHNICAL' })
assert(upload.ok, `admin documental sube técnico (${upload.status})`)
const ownerFinancialUpload = await request(`/storage/v1/object/work-documents/${financialPath}`, owner, { method:'POST', headers:{'content-type':'application/pdf','x-upsert':'false'}, body:'DOC-OBR-1C-FINANCIAL' })
assert(ownerFinancialUpload.ok, `owner sube económico (${ownerFinancialUpload.status})`)
const duplicate = await request(`/storage/v1/object/work-documents/${technicalPath}`, admin, { method:'POST', headers:{'content-type':'application/pdf','x-upsert':'false'}, body:'DUPLICATE' })
assert(!duplicate.ok, `duplicado no sobrescribe (${duplicate.status})`)
const adminFinancialUpload = await request(`/storage/v1/object/work-documents/${financialPath}`, admin, { method:'POST', headers:{'content-type':'application/pdf'}, body:'FORBIDDEN' })
assert(!adminFinancialUpload.ok, `admin documental no sube económico (${adminFinancialUpload.status})`)
const employeeUpload = await request(`/storage/v1/object/work-documents/${technicalPath}`, employee, { method:'POST', headers:{'content-type':'application/pdf'}, body:'FORBIDDEN' })
assert(!employeeUpload.ok, `employee no sube (${employeeUpload.status})`)
const externalUpload = await request(`/storage/v1/object/work-documents/${technicalPath}`, other, { method:'POST', headers:{'content-type':'application/pdf'}, body:'FORBIDDEN' })
assert(!externalUpload.ok, `otra organización no sube (${externalUpload.status})`)
const manipulated = await request(`/storage/v1/object/work-documents/${org}/${work.id}/technical/not-in-metadata.pdf`, admin, { method:'POST', headers:{'content-type':'application/pdf'}, body:'FORBIDDEN' })
assert(!manipulated.ok, `ruta no registrada rechazada (${manipulated.status})`)
const download = await request(`/storage/v1/object/authenticated/work-documents/${technicalPath}`, admin)
assert(download.ok && (await download.text()).includes('DOC-OBR-1C-TECHNICAL'), `descarga técnica autorizada (${download.status})`)
const employeeDownload = await request(`/storage/v1/object/authenticated/work-documents/${technicalPath}`, employee)
assert(!employeeDownload.ok, `employee no descarga (${employeeDownload.status})`)
const externalDownload = await request(`/storage/v1/object/authenticated/work-documents/${technicalPath}`, other)
assert(!externalDownload.ok, `otra organización no descarga (${externalDownload.status})`)
const payrollFinancialDownload = await request(`/storage/v1/object/authenticated/work-documents/${financialPath}`, payroll)
assert(payrollFinancialDownload.ok && (await payrollFinancialDownload.text()).includes('DOC-OBR-1C-FINANCIAL'), `capacidad financiera descarga económico (${payrollFinancialDownload.status})`)
const signed = await request(`/storage/v1/object/sign/work-documents/${technicalPath}`, admin, { method:'POST', headers:{'content-type':'application/json'}, body:JSON.stringify({ expiresIn:60 }) })
assert(signed.ok, `URL firmada autorizada (${signed.status})`)
const signedBody = await signed.json()
assert(typeof signedBody.signedURL === 'string' && !signedBody.signedURL.includes('service_role'), 'URL firmada no expone credenciales')
const signedPath = signedBody.signedURL.startsWith('/storage/v1/') ? signedBody.signedURL : `/storage/v1${signedBody.signedURL}`
const signedDownload = await request(signedPath, null)
assert(signedDownload.ok && (await signedDownload.text()).includes('DOC-OBR-1C-TECHNICAL'), `descarga firmada autorizada (${signedDownload.status})`)
const anonDownload = await request(`/storage/v1/object/authenticated/work-documents/${technicalPath}`, null)
assert(!anonDownload.ok, `anon no descarga (${anonDownload.status})`)
const shortSigned = await request(`/storage/v1/object/sign/work-documents/${technicalPath}`, admin, { method:'POST', headers:{'content-type':'application/json'}, body:JSON.stringify({ expiresIn:1 }) })
assert(shortSigned.ok, `URL firmada corta autorizada (${shortSigned.status})`)
const shortBody = await shortSigned.json()
const shortPath = shortBody.signedURL.startsWith('/storage/v1/') ? shortBody.signedURL : `/storage/v1${shortBody.signedURL}`
await new Promise(resolve => setTimeout(resolve, 2200))
const expired = await request(shortPath, null)
assert(!expired.ok, `URL firmada expirada rechazada (${expired.status})`)
console.log('phase_doc_obr1c_storage_http: OK')
