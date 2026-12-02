# PRITECA Gestión — OBR-1: obras adjudicadas

## Alcance

OBR-1 incorpora un expediente persistente de obra vinculado a una licitación
adjudicada de la misma organización. No sustituye presupuestos, licitaciones ni
fichajes y no incluye todavía certificaciones, costes, producción ni documentos
de obra.

## Modelo y ciclo de vida

La migración `20261201100000_phase_obr1_works.sql` crea `public.works` y
`public.work_audit_log`. Cada obra conserva organización, licitación, referencia
interna, código, nombre, localización, responsable, fechas previstas/reales,
estado, observaciones y revisión optimista. La relación licitación-organización
se valida mediante clave foránea compuesta y solo se aceptan licitaciones con
estado `awarded`. Las transiciones implementadas son `draft → planning → active`,
`active → suspended|completed`, y archivo desde planificación, suspensión o
finalización. El archivo es lógico.

## Seguridad

Las tablas tienen RLS y no conceden DML directo a `authenticated`. Las RPC
`create_work`, `update_work` y `change_work_status` verifican `auth.uid()`,
organización, licitación adjudicada, presupuesto de la misma organización,
transición válida y revisión esperada. Los conflictos usan `PT409`/HTTP 409 y
no generan auditoría. La lectura administrativa se limita a owner/admin o a la
capacidad protegida `works_manage`; un admin sin esa capacidad, employee, anon y
organizaciones ajenas no pueden consultar ni modificar obras.

## Interfaz

`src/pages/Works.jsx` ofrece listado, búsqueda, filtro de estado, alta desde
licitación adjudicada, edición, detalle lateral y transición de estado. Está
integrado en Sidebar y MobileBottomNav. La consulta de obras evita embeddings
ambiguos de PostgREST; las etiquetas de licitación se resuelven mediante una
consulta explícita por organización.

## Validación local

- SQL `supabase/tests/phase_obr1_works.sql`: PASS (rollback, RLS, auditoría y
  revisión).
- HTTP `scripts/obr1-http-matrix.mjs`: PASS (create/read/update 200, conflicto
  409, employee sin filas, anon 401).
- Playwright `tests/e2e/obr1-works.e2e.spec.js`: 3/3 PASS, incluida navegación
  móvil sin desbordamiento.
- Regresión `lic1-tenders.e2e.spec.js`: 2/2 PASS.
- Regresión `workers.e2e.spec.js`: 25/25 PASS.
- Unitarias: 223/223 PASS; lint, build E2E local-only y `git diff --check` PASS.

La validación se realizó con datos ficticios en la composición E2E privada
`priteca-lic1-validation`, sin tocar producción, `offline`, `rebuild4` ni los
volúmenes protegidos.

## Pendiente

Quedan fuera de OBR-1 la planificación detallada de ejecución, certificaciones,
costes, partes de trabajo, documentos específicos y cualquier integración con
presupuestos o licitaciones más allá de las relaciones ya validadas.
