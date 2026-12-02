import { useEffect, useRef, useState } from 'react'
import { WORKER_LABELS } from '../../services/workers/workerDomain.js'

const fields = [['employeeCode','text',true],['firstName','text',true],['lastName','text',true],['document','text',true],['email','email',false],['phone','tel',false],['startDate','date',false],['position','text',false]]
const steps = [{ title: 'Datos personales', keys: ['documentType','document','firstName','lastName'] }, { title: 'Información laboral', keys: ['employeeCode','position','startDate','email','phone','status'] }, { title: 'Activar acceso', keys: [] }, { title: 'Revisión', keys: [] }]

export default function GuidedWorkerForm({ draft, onChange, onSubmit, onCancel, fieldErrors = {}, error, busy, editing, readOnly, accessEnabled = false, mode = 'demo' }) {
  const [step, setStep] = useState(0)
  const [accessIntent, setAccessIntent] = useState('later')
  const [stepError, setStepError] = useState('')
  const form = useRef(null)
  const wizard = !editing
  const saveLabel = editing ? 'Guardar cambios' : mode === 'persistent' ? 'Crear trabajador' : 'Guardar en memoria'
  useEffect(() => { form.current?.querySelector('input:not(:disabled), select:not(:disabled)')?.focus() }, [step])
  const visibleFields = wizard ? steps[step].keys : fields.map(([key]) => key).concat('documentType','status')
  const renderField = (key) => {
    if (key === 'documentType') return <label htmlFor="worker-documentType" key={key}>Tipo de documento *<select id="worker-documentType" value={draft.documentType} onChange={(e) => onChange('documentType', e.target.value)}><option value="DNI">DNI</option><option value="NIE">NIE</option></select></label>
    if (key === 'status') return <label htmlFor="worker-status" key={key}>Estado de la ficha *<select id="worker-status" value={draft.status} onChange={(e) => onChange('status', e.target.value)}><option value="draft">Borrador</option><option value="active">Activa</option></select></label>
    const [, type, required] = fields.find(([name]) => name === key)
    return <label htmlFor={`worker-${key}`} key={key}>{WORKER_LABELS[key]}{required ? ' *' : ' (opcional)'}<input id={`worker-${key}`} name={key} type={type} required={required} value={draft[key]} autoComplete="off" onChange={(e) => onChange(key, e.target.value)} aria-invalid={Boolean(fieldErrors[key])} />{fieldErrors[key] && <span className="worker-error">{fieldErrors[key]}</span>}{key === 'document' && <small>Se comprueba formato y letra, no la identidad.</small>}</label>
  }
  const next = () => {
    const required = steps[step].keys.filter((key) => key === 'documentType' || fields.find(([field, , requiredField]) => field === key && requiredField))
    if (!required.every((key) => String(draft[key] || '').trim())) { setStepError('Completa los campos obligatorios para continuar.'); return }
    setStepError(''); setStep((current) => Math.min(current + 1, steps.length - 1))
  }
  return <form ref={form} className="worker-panel" onSubmit={(event) => { event.preventDefault(); if (!wizard || step === steps.length - 1) onSubmit(event, { activateAccess: accessIntent === 'now' }); else next() }} noValidate aria-labelledby="worker-form-title">
    <div className="worker-section-heading"><div><h2 id="worker-form-title">{editing ? 'Detalle de la ficha' : 'Alta guiada de trabajador'}</h2><p>{editing ? 'Revisa y modifica la información autorizada.' : 'Completa los datos en cuatro pasos. Puedes volver atrás sin perder lo escrito.'}</p></div><span className="worker-tag">{readOnly ? 'Archivada: solo lectura' : editing ? 'Edición con revisión' : `Paso ${step + 1} de ${steps.length}`}</span></div>
    {wizard && <ol className="worker-progress" aria-label="Progreso del alta">{steps.map((item, index) => <li key={item.title} className={index <= step ? 'is-current' : ''}><span>{index + 1}</span><b>{item.title}</b></li>)}</ol>}
    {error && <p role="alert" className="worker-error">{error}</p>}
    {wizard && step === 2 ? <fieldset disabled={busy || readOnly} className="worker-choice"><legend>¿Quieres que este trabajador pueda fichar desde PRITECA Gestión?</legend><p className="worker-muted">La cuenta se vincula mediante el procedimiento seguro existente. La contraseña se solicitará después de crear la ficha y nunca se guardará aquí.</p><label><input type="radio" name="access-intent" checked={accessIntent === 'now'} onChange={() => setAccessIntent('now')} /> Activar ahora</label><label><input type="radio" name="access-intent" checked={accessIntent === 'later'} onChange={() => setAccessIntent('later')} /> Activar más adelante</label></fieldset> : wizard && step === 3 ? <div className="worker-review"><h3>Comprueba antes de guardar</h3><dl><div><dt>Trabajador</dt><dd>{draft.firstName || '—'} {draft.lastName || ''}</dd></div><div><dt>Documento</dt><dd>{draft.document || '—'}</dd></div><div><dt>Código</dt><dd>{draft.employeeCode || '—'}</dd></div><div><dt>Acceso</dt><dd>{accessIntent === 'now' ? 'Se activará después de crear la ficha' : 'Pendiente de activar'}</dd></div></dl></div> : <fieldset disabled={busy || readOnly} className="worker-fields"><legend className="worker-sr-only">Datos del trabajador</legend>{visibleFields.map(renderField)}</fieldset>}
    {editing && <p className="worker-notice">Acceso de fichaje: {accessEnabled ? 'habilitado' : 'pendiente de habilitar'}. Actívalo desde la acción correspondiente sin modificar permisos administrativos.</p>}
    <div className="worker-actions">{wizard && step > 0 && <button type="button" onClick={() => { setStepError(''); setStep((current) => current - 1) }} disabled={busy}>Atrás</button>}{wizard && step < steps.length - 1 && <button type="submit" className="worker-primary" disabled={busy}>Continuar</button>}{(!wizard || step === steps.length - 1) && !readOnly && <button type="submit" className="worker-primary" disabled={busy}>{busy ? 'Guardando…' : saveLabel}</button>}<button type="button" onClick={onCancel} disabled={busy}>{readOnly ? 'Cerrar detalle' : 'Cancelar'}</button></div>
    {stepError && <p className="worker-error" role="alert">{stepError}</p>}
  </form>
}
