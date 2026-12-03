import crypto from 'node:crypto'
const base = process.env.DOC_OBR1B_BASE_URL || 'http://kong:8000'
const apikey = process.env.DOC_OBR1B_ANON_KEY || 'e2e-anon-public-key'
const secret = 'e2e-jwt-secret-with-at-least-thirty-two-characters'
const org = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa'
const owner = '11111111-1111-1111-1111-111111111111'
const admin = '22222222-2222-2222-2222-222222222222'
const employee = '33333333-3333-3333-3333-333333333333'
const payroll = '55555555-5555-5555-5555-555555555555'
const enc = value => Buffer.from(JSON.stringify(value)).toString('base64url')
const token = sub => { const h = enc({ alg:'HS256', typ:'JWT' }); const p = enc({ sub, role:'authenticated', aud:'authenticated', iss:'supabase', iat:Math.floor(Date.now()/1000), exp:Math.floor(Date.now()/1000)+3600 }); return `${h}.${p}.${crypto.createHmac('sha256', secret).update(`${h}.${p}`).digest('base64url')}` }
async function request(path, method, body, sub) { const headers = { apikey, 'content-type':'application/json' }; if (sub) headers.authorization = `Bearer ${token(sub)}`; const response = await fetch(`${base}${path}`, { method, headers, body: body ? JSON.stringify(body) : undefined }); const text = await response.text(); let data; try { data = text ? JSON.parse(text) : null } catch { data = text }; return { status:response.status, data } }
const fail = message => { throw new Error(`DOC-OBR-1B HTTP FAIL: ${message}`) }
const identifier = `DOC-OBR-1B-HTTP-${Date.now()}`
const work = await request('/rest/v1/rpc/create_work','POST',{ payload:{ organization_id:org, tender_id:'eeeeeeee-eeee-eeee-eeee-eeeeeeeeeee1', internal_identifier:identifier, name:'Obra DOC-OBR-1B HTTP ficticia' } },owner)
if (work.status !== 200) fail(`work create ${work.status}`)
const technical = await request('/rest/v1/rpc/create_work_document','POST',{ payload:{ organization_id:org, work_id:work.data.id, document_type:'technical_project', title:'Proyecto técnico HTTP' } },owner)
const financial = await request('/rest/v1/rpc/create_work_document','POST',{ payload:{ organization_id:org, work_id:work.data.id, document_type:'billing', title:'Factura HTTP ficticia' } },owner)
if (technical.status !== 200 || financial.status !== 200) fail(`owner create technical=${technical.status} financial=${financial.status}`)
const technicalId = technical.data.document_id
const financialId = financial.data.document_id
const adminTechnical = await request(`/rest/v1/work_documents?document_id=eq.${technicalId}&select=document_id`,'GET',null,admin)
const adminFinancial = await request(`/rest/v1/work_documents?document_id=eq.${financialId}&select=document_id`,'GET',null,admin)
const payrollFinancial = await request(`/rest/v1/work_documents?document_id=eq.${financialId}&select=document_id`,'GET',null,payroll)
const payrollTechnical = await request(`/rest/v1/work_documents?document_id=eq.${technicalId}&select=document_id`,'GET',null,payroll)
if (adminTechnical.status !== 200 || adminTechnical.data?.length !== 1) fail(`admin technical ${adminTechnical.status}`)
if (adminFinancial.status !== 200 || adminFinancial.data?.length !== 0) fail(`admin financial isolation ${adminFinancial.status}`)
if (payrollFinancial.status !== 200 || payrollFinancial.data?.length !== 1) fail(`payroll financial ${payrollFinancial.status}`)
if (payrollTechnical.status !== 200 || payrollTechnical.data?.length !== 0) fail(`payroll technical isolation ${payrollTechnical.status}`)
const adminBillingCreate = await request('/rest/v1/rpc/create_work_document','POST',{ payload:{ organization_id:org, work_id:work.data.id, document_type:'billing', title:'No autorizado' } },admin)
if (![401,403].includes(adminBillingCreate.status)) fail(`admin billing create ${adminBillingCreate.status}`)
const employeeRead = await request(`/rest/v1/work_documents?document_id=eq.${technicalId}&select=document_id`,'GET',null,employee)
const anonRead = await request(`/rest/v1/work_documents?document_id=eq.${technicalId}&select=document_id`,'GET',null,null)
if (employeeRead.status !== 200 || employeeRead.data?.length !== 0) fail(`employee ${employeeRead.status}`)
if (![401,403].includes(anonRead.status)) fail(`anon ${anonRead.status}`)
console.log(JSON.stringify({ result:'phase_doc_obr1b_http_matrix: OK', statuses:{ work:work.status, technicalCreate:technical.status, financialCreate:financial.status, adminTechnical:adminTechnical.status, adminFinancial:adminFinancial.status, payrollFinancial:payrollFinancial.status, payrollTechnical:payrollTechnical.status, adminBillingCreate:adminBillingCreate.status, employeeRead:employeeRead.status, anonRead:anonRead.status } }))
