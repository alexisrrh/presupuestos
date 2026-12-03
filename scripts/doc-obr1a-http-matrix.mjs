import crypto from 'node:crypto'
const base = process.env.DOC_OBR1A_BASE_URL || 'http://kong:8000'
const apikey = process.env.DOC_OBR1A_ANON_KEY || 'e2e-anon-public-key'
const secret = 'e2e-jwt-secret-with-at-least-thirty-two-characters'
const org = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa'
const owner = '11111111-1111-1111-1111-111111111111'
const admin = '22222222-2222-2222-2222-222222222222'
const employee = '33333333-3333-3333-3333-333333333333'
const payroll = '55555555-5555-5555-5555-555555555555'
const enc = value => Buffer.from(JSON.stringify(value)).toString('base64url')
const token = sub => { const h = enc({ alg:'HS256', typ:'JWT' }); const p = enc({ sub, role:'authenticated', aud:'authenticated', iss:'supabase', iat:Math.floor(Date.now()/1000), exp:Math.floor(Date.now()/1000)+3600 }); return `${h}.${p}.${crypto.createHmac('sha256', secret).update(`${h}.${p}`).digest('base64url')}` }
async function request(path, method, body, sub) { const headers = { apikey, 'content-type':'application/json' }; if (sub) headers.authorization = `Bearer ${token(sub)}`; const response = await fetch(`${base}${path}`, { method, headers, body: body ? JSON.stringify(body) : undefined }); const text = await response.text(); let data; try { data = text ? JSON.parse(text) : null } catch { data = text }; return { status:response.status, data } }
const fail = message => { throw new Error(`DOC-OBR-1A HTTP FAIL: ${message}`) }
const identifier = `DOC-OBR-HTTP-${Date.now()}`
const work = await request('/rest/v1/rpc/create_work','POST',{ payload:{ organization_id:org, tender_id:'eeeeeeee-eeee-eeee-eeee-eeeeeeeeeee1', internal_identifier:identifier, name:'Obra documental HTTP ficticia' } },owner)
if (work.status !== 200) fail(`work create ${work.status}`)
const document = await request('/rest/v1/rpc/create_work_document','POST',{ payload:{ organization_id:org, work_id:work.data.id, document_type:'technical_project', title:'Proyecto HTTP ficticio', original_name:'proyecto.pdf', mime_type:'application/pdf', byte_size:64 } },owner)
if (document.status !== 200 || !document.data?.document_id) fail(`document create ${document.status}`)
const docId = document.data.document_id
const adminRead = await request(`/rest/v1/work_documents?document_id=eq.${docId}&select=document_id,version,title`,'GET',null,admin)
if (adminRead.status !== 200 || adminRead.data?.length !== 1) fail(`admin read ${adminRead.status}`)
const version = await request('/rest/v1/rpc/create_work_document_version','POST',{ p_document_id:docId, payload:{ title:'Proyecto HTTP v2' }, p_expected_version:1 },admin)
if (version.status !== 200 || version.data?.version !== 2) fail(`version ${version.status}`)
const conflict = await request('/rest/v1/rpc/create_work_document_version','POST',{ p_document_id:docId, payload:{ title:'Obsoleta' }, p_expected_version:1 },admin)
if (conflict.status !== 409) fail(`conflict ${conflict.status}`)
const payrollRead = await request(`/rest/v1/work_documents?document_id=eq.${docId}&select=document_id`,'GET',null,payroll)
const employeeRead = await request(`/rest/v1/work_documents?document_id=eq.${docId}&select=document_id`,'GET',null,employee)
const anonRead = await request(`/rest/v1/work_documents?document_id=eq.${docId}&select=document_id`,'GET',null,null)
if (payrollRead.status !== 200 || payrollRead.data?.length !== 0) fail(`payroll isolation ${payrollRead.status}`)
if (employeeRead.status !== 200 || employeeRead.data?.length !== 0) fail(`employee isolation ${employeeRead.status}`)
if (![401,403].includes(anonRead.status)) fail(`anon ${anonRead.status}`)
console.log(JSON.stringify({ result:'phase_doc_obr1a_http_matrix: OK', statuses:{ work:work.status, create:document.status, read:adminRead.status, version:version.status, conflict:conflict.status, payrollRead:payrollRead.status, employeeRead:employeeRead.status, anonRead:anonRead.status } }))
