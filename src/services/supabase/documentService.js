import { supabase } from '../../lib/supabaseClient'

export const DOCUMENT_CATEGORIES = {
  contract: 'Contrato',
  certificate: 'Certificado',
  labor: 'Documento laboral',
  payslip: 'Nómina',
}

const EXTENSIONS = new Map([
  ['application/pdf', 'pdf'],
  ['image/jpeg', 'jpg'],
  ['image/png', 'png'],
])

function requireClient() {
  if (!supabase) throw new Error('El acceso documental no está configurado.')
  return supabase
}

function assertFile(file) {
  if (!file || !EXTENSIONS.has(file.type)) throw new Error('Solo se admiten PDF, JPG o PNG.')
  if (file.size > 10 * 1024 * 1024) throw new Error('El archivo no puede superar 10 MB.')
}

export async function listDocuments({ workerId } = {}) {
  const client = requireClient()
  let query = client.from('worker_documents').select('*').order('created_at', { ascending: false })
  if (workerId) query = query.eq('worker_id', workerId)
  const { data, error } = await query
  if (error) throw error
  return data || []
}

export async function uploadDocument({ organizationId, workerId, category, displayName, file, publish = false }) {
  const client = requireClient()
  assertFile(file)
  if (!organizationId || !workerId || !DOCUMENT_CATEGORIES[category]) throw new Error('Faltan datos del documento.')
  const path = `${organizationId}/${workerId}/${category}/${crypto.randomUUID()}.${EXTENSIONS.get(file.type)}`
  const { data: userData, error: userError } = await client.auth.getUser()
  if (userError || !userData.user) throw new Error('La sesión ya no es válida.')
  const { data: document, error: metadataError } = await client.from('worker_documents').insert({
    organization_id: organizationId,
    worker_id: workerId,
    category,
    display_name: displayName?.trim() || file.name,
    mime_type: file.type,
    byte_size: file.size,
    storage_path: path,
    status: publish ? 'published' : 'draft',
    created_by: userData.user.id,
    published_at: publish ? new Date().toISOString() : null,
  }).select().single()
  if (metadataError) throw metadataError
  const { error: uploadError } = await client.storage.from('labor-documents').upload(path, file, { contentType: file.type, upsert: false })
  if (uploadError) throw uploadError
  return document
}

export async function createSignedDownload(document) {
  const client = requireClient()
  if (!document?.storage_path || !document?.id) throw new Error('Documento no válido.')
  const { data, error } = await client.storage.from('labor-documents').createSignedUrl(document.storage_path, 60)
  if (error) throw error
  return data.signedUrl
}

export async function updateDocumentStatus(document, status) {
  const client = requireClient()
  if (!document?.id || !['published', 'archived'].includes(status)) throw new Error('Estado documental no válido.')
  const patch = { status, archived_at: status === 'archived' ? new Date().toISOString() : null }
  if (status === 'published') patch.published_at = new Date().toISOString()
  const { data, error } = await client.from('worker_documents').update(patch).eq('id', document.id).select().single()
  if (error) throw error
  return data
}
