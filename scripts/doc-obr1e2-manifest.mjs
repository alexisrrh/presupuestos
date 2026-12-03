import crypto from 'node:crypto'
import fs from 'node:fs/promises'
const base = process.env.DOC_OBR1C_BASE_URL || 'http://kong:8000'
const anonKey = process.env.DOC_OBR1C_ANON_KEY || 'e2e-anon-public-key'
const [email, password] = ['owner.e2e@example.test', 'E2e-Owner-Password-2026!']
const auth = await fetch(`${base}/auth/v1/token?grant_type=password`, { method: 'POST', headers: { apikey: anonKey, 'content-type': 'application/json' }, body: JSON.stringify({ email, password }) })
if (!auth.ok) throw new Error(`signin ${auth.status}`)
const token = (await auth.json()).access_token
const response = await fetch(`${base}/rest/v1/work_documents?select=id,document_id,organization_id,work_id,document_type,title,version,status,storage_path,byte_size,created_by&order=created_at.asc`, { headers: { apikey: anonKey, authorization: `Bearer ${token}` } })
if (!response.ok) throw new Error(`metadata ${response.status}`)
const rows = await response.json()
const manifest = []
for (const row of rows) {
  const file = await fetch(`${base}/storage/v1/object/authenticated/work-documents/${row.storage_path}`, { headers: { apikey: anonKey, authorization: `Bearer ${token}` } })
  if (!file.ok) throw new Error(`download ${row.storage_path} ${file.status}`)
  const bytes = Buffer.from(await file.arrayBuffer())
  manifest.push({ ...row, downloaded_bytes: bytes.length, sha256: crypto.createHash('sha256').update(bytes).digest('hex') })
}
const out = { generated_at: new Date().toISOString(), source: 'priteca-doc-obr1e2-source', documents: manifest }
await fs.mkdir('/work/evidence/doc-obr1e2', { recursive: true })
await fs.writeFile('/work/evidence/doc-obr1e2/source-manifest.json', `${JSON.stringify(out, null, 2)}\n`, 'utf8')
console.log(`MANIFEST_DOCUMENTS ${manifest.length}`)
console.log('doc-obr1e2-manifest: OK')
