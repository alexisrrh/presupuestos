import { requireSupabase } from './supabaseServiceUtils'

export async function previewTimeClockReminders(organizationId, dates, client = requireSupabase()) {
  const { data, error } = await client.rpc('get_time_clock_reminder_preview', {
    p_organization_id: organizationId,
    p_from: dates.from,
    p_to: dates.to,
  })
  if (error) throw error
  return data || []
}
