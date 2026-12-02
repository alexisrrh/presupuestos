import { Download, FileArchive, FilePlus2, RefreshCw } from 'lucide-react'
import { useCallback, useEffect, useMemo, useState } from 'react'
import { supabase } from '../lib/supabaseClient'
import { createSupabaseWorkerRepository } from '../services/workers/supabaseWorkerRepository'
import { createSignedDownload, DOCUMENT_CATEGORIES, listDocuments, reviewCertificate, updateDocumentStatus, uploadDocument } from '../services/supabase/documentService'

function categoryLabel(value) { return DOCUMENT_CATEGORIES[value] || value }

export default function Documents({ membership, personal = false, employeeWorkerId = '' }) {
  const organizationId = membership?.organization_id
  const isAdmin = !personal && ['owner', 'admin'].includes(membership?.role)
  const repository = useMemo(() => organizationId && supabase && isAdmin ? createSupabaseWorkerRepository({ client: supabase, organizationId }) : null, [organizationId, isAdmin])
  const [workers, setWorkers] = useState([])
  const [workerId, setWorkerId] = useState(employeeWorkerId)
  const [documents, setDocuments] = useState([])
  const [status, setStatus] = useState('loading')
  const [message, setMessage] = useState('')
  const [file, setFile] = useState(null)
  const [category, setCategory] = useState('contract')
  const [displayName, setDisplayName] = useState('')
  const [publish, setPublish] = useState(false)
  const [courseName, setCourseName] = useState('')
  const [trainingProvider, setTrainingProvider] = useState('')
  const [completedOn, setCompletedOn] = useState('')
  const [durationHours, setDurationHours] = useState('')
  const [expiresOn, setExpiresOn] = useState('')
  const canUploadCertificate = personal && Boolean(employeeWorkerId && organizationId)

  const refresh = useCallback(async (nextWorkerId = workerId) => {
    setStatus('loading'); setMessage('')
    try { setDocuments(await listDocuments(nextWorkerId ? { workerId: nextWorkerId } : {})); setStatus('ready') }
    catch (error) { setStatus('error'); setMessage(error.message || 'No se pudieron cargar los documentos.') }
  }, [workerId])
  useEffect(() => {
    let active = true
    if (personal || !isAdmin || !repository) { queueMicrotask(() => refresh().catch(() => {})); return undefined }
    repository.list().then((rows) => { if (active) setWorkers(rows) }).catch(() => { if (active) setMessage('No se pudo cargar la lista de trabajadores.') })
    return () => { active = false }
  // Worker options load once per authenticated organization; refresh remains
  // independent so changing the selection cannot reset it to the first worker.
  // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [isAdmin, personal, repository])
  useEffect(() => { if (organizationId || personal) queueMicrotask(() => refresh(workerId).catch(() => {})) }, [organizationId, personal, refresh, workerId])

  async function handleUpload(event) {
    event.preventDefault(); if (!file || !workerId) return
    setStatus('saving'); setMessage('')
    try { await uploadDocument({ organizationId, workerId, category: personal ? 'certificate' : category, displayName, file, publish: personal ? false : publish, certificate: { courseName, trainingProvider, completedOn, durationHours, expiresOn } }); setFile(null); setDisplayName(''); setCourseName(''); setTrainingProvider(''); setCompletedOn(''); setDurationHours(''); setExpiresOn(''); event.target.reset(); await refresh(workerId) }
    catch (error) { setStatus('error'); setMessage(error.message || 'No se pudo subir el documento.') }
  }
  async function handleStatus(document, nextStatus) {
    try { await updateDocumentStatus(document, nextStatus); await refresh(workerId) }
    catch (error) { setMessage(error.message || 'No se pudo actualizar el documento.') }
  }
  async function handleDownload(document) {
    try { window.open(await createSignedDownload(document), '_blank', 'noopener,noreferrer') }
    catch (error) { setMessage(error.message || 'No se pudo preparar la descarga.') }
  }
  async function handleCertificateReview(document, nextStatus) {
    const reason = window.prompt(nextStatus === 'validated' ? 'Motivo de validación' : 'Motivo de la corrección solicitada')
    if (!reason?.trim()) return
    try { await reviewCertificate(document, nextStatus, reason); await refresh(workerId) }
    catch (error) { setMessage(error.message || 'No se pudo revisar el certificado.') }
  }

  if (isAdmin && !organizationId) return <section role="alert" className="rounded-2xl bg-red-50 p-5 text-red-800">No hay una organización activa.</section>
  return <section className="space-y-5" aria-labelledby="documents-title">
    <header className="flex flex-wrap items-end justify-between gap-3"><div><p className="text-xs font-semibold uppercase tracking-[0.14em] text-[#60706a]">{personal ? 'Área personal' : 'Administración'}</p><h1 id="documents-title" className="mt-1 text-2xl font-semibold">{personal ? 'Mis documentos' : 'Documentos y expediente'}</h1><p className="mt-2 text-sm text-[#60706a]">Archivos privados, con permisos por organización y trabajador.</p></div><button type="button" onClick={() => refresh()} className="inline-flex min-h-11 items-center gap-2 rounded-xl border border-[#d8dfdb] bg-white px-4 text-sm font-semibold text-[#174f46]"><RefreshCw size={17} />Actualizar</button></header>
    {isAdmin && <label className="block rounded-2xl bg-white p-4 text-sm font-medium shadow-sm">Trabajador<select value={workerId} onChange={(event) => setWorkerId(event.target.value)} className="mt-1 min-h-11 w-full rounded-lg border border-[#d8dfdb] px-3"><option value="">Todos los trabajadores</option>{workers.map((worker) => <option key={worker.id} value={worker.id}>{worker.firstName} {worker.lastName} · {worker.employeeCode}</option>)}</select></label>}
    {(isAdmin && workerId || canUploadCertificate) && <form onSubmit={handleUpload} className="grid gap-3 rounded-2xl bg-white p-4 shadow-sm sm:grid-cols-2" aria-label="Subir certificado"><h2 className="sm:col-span-2 text-base font-semibold">{personal ? 'Mis cursos y certificados' : 'Subir documento'}</h2>{!personal && <label className="text-sm font-medium">Categoría<select value={category} onChange={(event) => setCategory(event.target.value)} className="mt-1 min-h-11 w-full rounded-lg border border-[#d8dfdb] px-3">{Object.entries(DOCUMENT_CATEGORIES).map(([value, label]) => <option key={value} value={value}>{label}</option>)}</select></label>}<label className="text-sm font-medium">Nombre visible<input required value={displayName} onChange={(event) => setDisplayName(event.target.value)} className="mt-1 min-h-11 w-full rounded-lg border border-[#d8dfdb] px-3" placeholder="Certificado de formación" /></label>{(personal || category === 'certificate') && <><label className="text-sm font-medium">Nombre del curso<input required={personal} value={courseName} onChange={(event) => setCourseName(event.target.value)} className="mt-1 min-h-11 w-full rounded-lg border border-[#d8dfdb] px-3" /></label><label className="text-sm font-medium">Centro formador<input required={personal} value={trainingProvider} onChange={(event) => setTrainingProvider(event.target.value)} className="mt-1 min-h-11 w-full rounded-lg border border-[#d8dfdb] px-3" /></label><label className="text-sm font-medium">Fecha<input type="date" value={completedOn} onChange={(event) => setCompletedOn(event.target.value)} className="mt-1 min-h-11 w-full rounded-lg border border-[#d8dfdb] px-3" /></label><label className="text-sm font-medium">Duración (horas)<input type="number" min="0" step="0.01" value={durationHours} onChange={(event) => setDurationHours(event.target.value)} className="mt-1 min-h-11 w-full rounded-lg border border-[#d8dfdb] px-3" /></label><label className="text-sm font-medium">Caducidad (opcional)<input type="date" value={expiresOn} onChange={(event) => setExpiresOn(event.target.value)} className="mt-1 min-h-11 w-full rounded-lg border border-[#d8dfdb] px-3" /></label></>}<label className="text-sm font-medium sm:col-span-2">Archivo<input required type="file" accept="application/pdf,image/jpeg,image/png" onChange={(event) => setFile(event.target.files?.[0] || null)} className="mt-1 block w-full text-sm" /></label>{isAdmin && <label className="flex items-center gap-2 text-sm sm:col-span-2"><input type="checkbox" checked={publish} onChange={(event) => setPublish(event.target.checked)} /> Publicar para el trabajador si está autorizado</label>}<button disabled={status === 'saving' || !file} className="inline-flex min-h-11 items-center justify-center gap-2 rounded-xl bg-[#174f46] px-4 text-sm font-bold text-white disabled:opacity-50"><FilePlus2 size={17} />{status === 'saving' ? 'Subiendo…' : personal || category === 'certificate' ? 'Subir certificado' : 'Subir documento'}</button></form>}
    {message && <p role="alert" className="rounded-xl bg-red-50 p-4 text-sm text-red-800">{message}</p>}
    {status === 'loading' && <p role="status" className="rounded-2xl bg-white p-5 text-sm text-[#60706a]">Cargando documentos…</p>}
    {status !== 'loading' && !documents.length && <div className="rounded-2xl bg-white p-8 text-center text-sm text-[#60706a]"><FileArchive className="mx-auto mb-2" size={30} />No hay documentos disponibles.</div>}
    <div className="grid gap-3 sm:grid-cols-2">{documents.map((document) => <article key={document.id} className="rounded-2xl bg-white p-4 shadow-sm"><div className="flex items-start justify-between gap-3"><div><h2 className="font-semibold">{document.display_name}</h2><p className="mt-1 text-sm text-[#60706a]">{categoryLabel(document.category)} · {document.status === 'published' ? 'Publicado' : document.status === 'archived' ? 'Archivado' : 'Borrador'}{document.category === 'certificate' ? ` · ${document.certificate_status === 'validated' ? 'Validado' : document.certificate_status === 'needs_correction' ? 'Requiere corrección' : 'Pendiente de revisión'}` : ''}</p>{document.category === 'certificate' && <p className="text-xs text-[#60706a]">{document.course_name || 'Curso no indicado'}{document.training_provider ? ` · ${document.training_provider}` : ''}{document.completed_on ? ` · ${document.completed_on}` : ''}</p>}<p className="text-xs text-[#60706a]">{new Date(document.created_at).toLocaleDateString('es-ES')}</p></div><button type="button" onClick={() => handleDownload(document)} className="inline-flex min-h-10 min-w-10 items-center justify-center rounded-xl border border-[#d8dfdb] text-[#174f46]" aria-label={`Descargar ${document.display_name}`}><Download size={17} /></button></div>{isAdmin && document.category === 'certificate' && (document.certificate_status === 'pending_review' || !document.certificate_status) && <div className="mt-3 flex flex-wrap gap-2"><button type="button" onClick={() => handleCertificateReview(document, 'validated')} className="min-h-10 rounded-lg bg-[#eef7f4] px-3 text-xs font-bold text-[#174f46]">Validar</button><button type="button" onClick={() => handleCertificateReview(document, 'needs_correction')} className="min-h-10 rounded-lg border border-amber-200 px-3 text-xs font-bold text-amber-800">Requiere corrección</button></div>}{isAdmin && document.status !== 'archived' && <div className="mt-3 flex flex-wrap gap-2">{document.status !== 'published' && <button type="button" onClick={() => handleStatus(document, 'published')} className="min-h-10 rounded-lg bg-[#eef7f4] px-3 text-xs font-bold text-[#174f46]">Publicar</button>}<button type="button" onClick={() => handleStatus(document, 'archived')} className="min-h-10 rounded-lg border border-red-200 px-3 text-xs font-bold text-red-700">Archivar</button></div>}</article>)}</div>
  </section>
}
