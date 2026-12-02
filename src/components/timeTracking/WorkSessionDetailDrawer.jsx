import { useEffect, useRef } from 'react'

export default function WorkSessionDetailDrawer({ session, title = 'Detalle de jornada', onClose, children }) {
  const dialogRef = useRef(null)
  const restoreRef = useRef(null)

  useEffect(() => {
    if (!session) return undefined
    restoreRef.current = document.activeElement
    const previousOverflow = document.body.style.overflow
    document.body.style.overflow = 'hidden'
    dialogRef.current?.focus()
    const onKeyDown = (event) => {
      if (event.key === 'Escape') onClose()
      if (event.key !== 'Tab' || !dialogRef.current) return
      const focusable = [...dialogRef.current.querySelectorAll('button, input, select, textarea, [href], [tabindex]:not([tabindex="-1"])')]
        .filter((element) => !element.disabled && element.offsetParent !== null)
      if (!focusable.length) return
      const first = focusable[0]
      const last = focusable[focusable.length - 1]
      if (event.shiftKey && document.activeElement === first) { event.preventDefault(); last.focus() }
      else if (!event.shiftKey && document.activeElement === last) { event.preventDefault(); first.focus() }
    }
    document.addEventListener('keydown', onKeyDown)
    return () => {
      document.body.style.overflow = previousOverflow
      document.removeEventListener('keydown', onKeyDown)
      if (restoreRef.current instanceof HTMLElement) restoreRef.current.focus()
    }
  }, [onClose, session])

  if (!session) return null

  return <div className="fixed inset-0 z-50" aria-hidden={false}>
    <button type="button" aria-label="Cerrar detalle de jornada" className="absolute inset-0 bg-slate-950/45" onClick={onClose} />
    <section ref={dialogRef} role="dialog" aria-modal="true" aria-labelledby="work-session-drawer-title" tabIndex={-1} className="absolute inset-x-0 bottom-0 max-h-[90vh] overflow-y-auto rounded-t-3xl bg-white p-5 shadow-2xl outline-none sm:inset-y-0 sm:left-auto sm:right-0 sm:w-full sm:max-w-xl sm:rounded-none sm:rounded-l-3xl sm:pt-7">
      <div className="flex items-start justify-between gap-4">
        <div>
          <p className="text-xs font-semibold uppercase tracking-[0.14em] text-[#60706a]">Jornada</p>
          <h2 id="work-session-drawer-title" className="mt-1 text-xl font-semibold text-[#1f2933]">{title}</h2>
        </div>
        <button type="button" onClick={onClose} className="min-h-11 rounded-xl border border-[#d8dfdb] px-4 text-sm font-bold text-[#174f46]">Cerrar</button>
      </div>
      <div className="mt-4">{children}</div>
    </section>
  </div>
}
