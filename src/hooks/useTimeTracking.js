import { useCallback, useEffect, useRef, useState } from 'react'
import { createTimeTrackingService, TimeTrackingError } from '../services/timeTracking/timeTrackingService'

export default function useTimeTracking({ enabled, sessionUserId }) {
  const [data, setData] = useState(null)
  const [status, setStatus] = useState(enabled ? 'loading' : 'idle')
  const [message, setMessage] = useState('')
  const requestVersion = useRef(0)
  const mutationInFlight = useRef(false)
  const [service] = useState(() => createTimeTrackingService())

  const loadWithDeclaration = useCallback(async () => {
    const next = await service.load()
    const sessionId = next.state.session_id || next.history[0]?.session_id
    if (!sessionId) return next
    // A report lookup must not stop a worker from closing a valid session.
    const declarations = await service.declarationsFor(sessionId).catch(() => null)
    return { ...next, ...declarations }
  }, [service])

  const refresh = useCallback(async () => {
    if (mutationInFlight.current) return null
    const version = ++requestVersion.current
    if (!enabled || !sessionUserId) { setData(null); setStatus('idle'); return null }
    setStatus('loading')
    try {
      const next = await loadWithDeclaration()
      if (version === requestVersion.current) { setData(next); setStatus('ready'); setMessage('') }
      return next
    } catch (error) {
      if (version !== requestVersion.current) return null
      setData(null)
      setStatus(error instanceof TimeTrackingError && error.code === 'FORBIDDEN' ? 'forbidden' : 'error')
      setMessage(error.message)
      return null
    }
  }, [enabled, loadWithDeclaration, sessionUserId])

  useEffect(() => {
    queueMicrotask(refresh)
    return () => { requestVersion.current += 1 }
  }, [refresh])
  useEffect(() => {
    const recover = () => refresh()
    const visibility = () => { if (document.visibilityState === 'visible') recover() }
    window.addEventListener('online', recover)
    document.addEventListener('visibilitychange', visibility)
    return () => { window.removeEventListener('online', recover); document.removeEventListener('visibilitychange', visibility) }
  }, [refresh])

  const clock = useCallback(async (declaration = null) => {
    if (!data?.state || status !== 'ready' || mutationInFlight.current) return null
    const isOpen = data.state.session_status === 'open'
    if (declaration && (isOpen ? !declaration.endedAt : !declaration.startedAt)) return null
    mutationInFlight.current = true
    const version = ++requestVersion.current
    setStatus('sending'); setMessage('')
    try {
      const result = isOpen
        ? (declaration ? await service.clockOutWithDeclaredExit(declaration) : await service.clockOut())
        : (declaration ? await service.clockInWithDeclaredEntry(declaration) : await service.clockIn())
      // A response can be valid yet reject a normal transition. Always reload
      // persisted state; never retry a mutation after uncertainty.
      const next = await loadWithDeclaration()
      if (version === requestVersion.current) {
        setData(next); setStatus('ready')
        const acceptedMessage = declaration
          ? (isOpen ? 'Salida registrada. Hora declarada pendiente de revisión.' : 'Entrada registrada. Hora declarada pendiente de revisión.')
          : (isOpen ? 'Salida registrada.' : 'Entrada registrada.')
        setMessage(result?.accepted ? acceptedMessage : 'El estado ya había cambiado. Se ha actualizado la jornada.')
      }
      return result
    } catch (error) {
      if (version === requestVersion.current) {
        setStatus(error?.code === 'VALIDATION' && declaration ? 'ready' : error?.code === 'UNCERTAIN' ? 'uncertain' : 'error')
        setMessage(error.message)
        // State is explicitly not guessed. The user can refresh after a lost response.
      }
      return null
    } finally { mutationInFlight.current = false }
  }, [data, loadWithDeclaration, service, status])

  return { data, status, message, refresh, clock }
}
