import { requireSupabase } from './supabaseServiceUtils'

export const TENDER_STATUS_LABELS = Object.freeze({
  study: 'En estudio',
  offer_preparation: 'Preparando oferta',
  submitted: 'Presentada',
  awarded: 'Adjudicada',
  not_awarded: 'No adjudicada',
  withdrawn: 'Desistida',
  archived: 'Archivada',
})

export function createTenderService(client = requireSupabase()) {
  return {
    async list(organizationId) {
      const { data, error } = await client.from('tenders').select('*').eq('organization_id', organizationId).order('updated_at', { ascending: false })
      if (error) throw error
      return data || []
    },
    async listBudgets(organizationId) {
      const { data, error } = await client.from('budgets').select('id,budget_number,project_name,status').eq('organization_id', organizationId).order('updated_at', { ascending: false })
      if (error) throw error
      return data || []
    },
    async getAudit(tenderId) {
      const { data, error } = await client.from('tender_audit_log').select('*').eq('tender_id', tenderId).order('occurred_at', { ascending: false })
      if (error) throw error
      return data || []
    },
    async create(payload) {
      const { data, error } = await client.rpc('create_tender', { payload })
      if (error) throw error
      return data
    },
    async update(id, payload, expectedRevision) {
      const { data, error } = await client.rpc('update_tender', { tender_id: id, payload, expected_revision: expectedRevision })
      if (error) throw error
      return data
    },
    async changeStatus(id, status, expectedRevision) {
      const { data, error } = await client.rpc('change_tender_status', { tender_id: id, next_status: status, expected_revision: expectedRevision })
      if (error) throw error
      return data
    },
  }
}
