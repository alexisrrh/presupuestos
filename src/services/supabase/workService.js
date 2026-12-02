import { requireSupabase } from './supabaseServiceUtils'

export const WORK_STATUS_LABELS = Object.freeze({
  draft: 'Borrador', planning: 'Planificación', active: 'Activa',
  suspended: 'Suspendida', completed: 'Finalizada', archived: 'Archivada',
})

export const WORK_DOCUMENT_CATEGORIES = Object.freeze({
  contract_award: 'Contrato y adjudicación', technical_project: 'Proyecto técnico',
  plan: 'Planos', safety_health: 'Plan de Seguridad y Salud', cae: 'CAE',
  workplace_opening: 'Apertura de centro', prevention: 'Prevención y seguridad',
  authorization: 'Autorizaciones', certificate: 'Certificados', minutes: 'Actas y replanteos',
  certification: 'Certificaciones', billing: 'Facturación', other: 'Otros',
})

const STORAGE_BUCKET = 'work-documents'

function normalizeRpcRow(data) {
  return Array.isArray(data) ? data[0] : data
}

function safeFileName(name) {
  return String(name || 'documento').normalize('NFKC').replace(/[^\w.-]+/g, '-').replace(/^-+|-+$/g, '').slice(0, 120) || 'documento'
}

function newStoragePath(organizationId, workId, fileName) {
  const id = globalThis.crypto?.randomUUID?.() || `${Date.now()}-${Math.random().toString(36).slice(2)}`
  return `${organizationId}/${workId}/${id}-${safeFileName(fileName)}`
}

async function verifyUploadedBytes(client, path) {
  const { data, error } = await client.storage.from(STORAGE_BUCKET).download(path)
  if (error || !data || data.size === 0) throw new Error('El archivo no quedó disponible en Storage. La subida no se ha confirmado.')
  return data
}

export function createWorkService(client = requireSupabase()) {
  return {
    async list(organizationId) {
      // Avoid implicit embedding here: the work table has a composite tender
      // relation and PostgREST can return 300 (ambiguous embedding). Related
      // labels are loaded through the explicit organization-scoped lists.
      const { data, error } = await client.from('works').select('*').eq('organization_id', organizationId).order('updated_at', { ascending: false })
      if (error) throw error
      return data || []
    },
    async audit(workId) {
      const { data, error } = await client.from('work_audit_log').select('*').eq('work_id', workId).order('occurred_at', { ascending: false })
      if (error) throw error
      return data || []
    },
    async listAwardedTenders(organizationId) {
      const { data, error } = await client.from('tenders').select('id,title,internal_identifier,status,budget_id').eq('organization_id', organizationId).eq('status', 'awarded').order('updated_at', { ascending: false })
      if (error) throw error
      return data || []
    },
    async listBudgets(organizationId) {
      const { data, error } = await client.from('budgets').select('id,budget_number,project_name').eq('organization_id', organizationId).order('updated_at', { ascending: false })
      if (error) throw error
      return data || []
    },
    async create(payload) {
      const { data, error } = await client.rpc('create_work', { payload })
      if (error) throw error
      return normalizeRpcRow(data)
    },
    async update(id, payload, expectedRevision) {
      const { data, error } = await client.rpc('update_work', { work_id: id, payload, expected_revision: expectedRevision })
      if (error) throw error
      return normalizeRpcRow(data)
    },
    async changeStatus(id, status, expectedRevision) {
      const { data, error } = await client.rpc('change_work_status', { work_id: id, next_status: status, expected_revision: expectedRevision })
      if (error) throw error
      return normalizeRpcRow(data)
    },
    async listDocuments(workId) {
      const { data, error } = await client.from('work_documents').select('*').eq('work_id', workId).order('document_id').order('version', { ascending: false })
      if (error) throw error
      return data || []
    },
    async createDocument({ organizationId, workId, documentType, title, file }) {
      const storagePath = newStoragePath(organizationId, workId, file.name)
      const { data, error } = await client.rpc('create_work_document', { payload: { organization_id: organizationId, work_id: workId, document_type: documentType, title, original_name: file.name, mime_type: file.type || 'application/octet-stream', byte_size: file.size, storage_path: storagePath } })
      if (error) throw error
      const { error: uploadError } = await client.storage.from(STORAGE_BUCKET).upload(storagePath, file, { contentType: file.type || 'application/octet-stream', upsert: false })
      if (uploadError) throw new Error(`Metadatos creados, pero la subida falló: ${uploadError.message}`)
      await verifyUploadedBytes(client, storagePath)
      return data
    },
    async createDocumentVersion({ documentId, expectedVersion, title, file }) {
      const { data: current, error: currentError } = await client.from('work_documents').select('organization_id,work_id,document_type').eq('document_id', documentId).eq('version', expectedVersion).single()
      if (currentError) throw currentError
      const finalPath = newStoragePath(current.organization_id, current.work_id, file.name)
      const { data, error } = await client.rpc('create_work_document_version', { p_document_id: documentId, payload: { title, original_name: file.name, mime_type: file.type || 'application/octet-stream', byte_size: file.size, storage_path: finalPath }, p_expected_version: expectedVersion })
      if (error) throw error
      const { error: uploadError } = await client.storage.from(STORAGE_BUCKET).upload(finalPath, file, { contentType: file.type || 'application/octet-stream', upsert: false })
      if (uploadError) throw new Error(`Versión registrada, pero la subida falló: ${uploadError.message}`)
      await verifyUploadedBytes(client, finalPath)
      return data
    },
    async createSignedDocumentUrl(storagePath) {
      const { data, error } = await client.storage.from(STORAGE_BUCKET).createSignedUrl(storagePath, 60)
      if (error) throw error
      return data?.signedUrl
    },
  }
}
