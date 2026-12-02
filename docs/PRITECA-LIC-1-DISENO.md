# LIC-1 — Expedientes de licitación

## Alcance

LIC-1 introduce un catálogo administrativo de expedientes de licitación por
organización. No crea obras, no calcula márgenes ni modifica capítulos,
partidas o importes de presupuestos. La adjudicación no genera una obra
automáticamente; esa relación queda reservada a OBR-1.

## Modelo

`public.tenders` conserva la identificación interna, referencia externa,
organismo, título, localización, enlace oficial, estado, responsable, fechas,
plazos, importes opcionales, presupuesto asociado y revisión optimista.
`external_reference_normalized` y un índice parcial impiden duplicados de la
misma referencia para una organización y organismo, sin impedir referencias
similares de otros organismos.

`public.tender_audit_log` es append-only y registra actor, expediente,
organización, operación, valores anteriores y siguientes y fecha del servidor.

## Seguridad

Owner y admin con la capacidad `tenders_manage` gestionan expedientes de su
organización. Las tablas están protegidas por RLS y las escrituras se realizan
mediante RPC `SECURITY DEFINER` con `search_path` fijo, validación de actor,
organización y presupuesto asociado. Employee, anon y organizaciones ajenas no
pueden leer ni escribir. La capacidad no concede acceso general a presupuestos:
la RPC verifica que el presupuesto asociado pertenezca a la misma organización.

## Estados y concurrencia

`study → offer_preparation → submitted → awarded|not_awarded|withdrawn → archived`.
Las transiciones no permitidas se rechazan. La revisión esperada se comprueba
en cada edición o transición; un conflicto se devuelve como `PT409` para
PostgREST y no genera auditoría de escritura confirmada.

## Interfaz

`src/pages/Tenders.jsx` ofrece búsqueda, filtro, tarjetas, detalle responsive,
alta, edición, asociación opcional a presupuesto y transición contextual. No
incluye documentación comercial ni subida de archivos; esas decisiones quedan
para una fase posterior.

## Pendientes

Quedan fuera LIC-1 la definición jurídica de retención documental, la gestión
de PCAP/PPT y otros documentos, adjudicación económica detallada, creación de
obras y cualquier integración externa.

## Validación LIC-1.1 (30-11-2026)

La composición aislada `priteca-lic1-validation` se ejecutó con PostgreSQL
17.11, GoTrue 2.197, PostgREST 16.5, Storage 1.90.1, Kong 2.8.1 y Edge
Runtime 1.78.1, con imágenes locales fijadas, red interna y volúmenes nuevos.
Se aplicaron 62 migraciones con `ON_ERROR_STOP=1`.

SQL LIC-1 y HTTP LIC-1 pasaron: creación/lectura/edición 200, conflicto
obsoleto 409, employee sin lectura y anon 401. Se corrigió el privilegio DML
heredado para `authenticated` mediante
`20261130132000_phase_lic1_privilege_hardening.sql`.

Playwright LIC-1: **2/2 PASS**. La primera ejecución tuvo un selector ambiguo;
se corrigió el test y la repetición pasó con identificadores únicos.

La regresión integrada pasó trabajadores, acceso, correcciones, CAL, UX y
LIC-1. Control mensual y documentos 3A.2 conservaron un fallo cada uno por
fixtures ausentes en esta base aislada; no son fallos funcionales de LIC-1.

## Validación LIC-1.2 — regresión integrada cerrada (30-11-2026)

El seed integrado prepara ahora los borradores mensuales mediante
`prepare_monthly_control` con identidad ficticia de administrador. La prueba
documental usa un título único por ejecución para no seleccionar un documento
archivado de una ejecución anterior. El override E2E fija además
`FILE_SIZE_LIMIT=52428800`, requisito numérico de Storage 1.90.1 para aceptar
subidas.

La repetición aislada pasó Control mensual **5/5** y Documentos **3/3**. La
regresión Playwright integrada de nueve suites sumó **52/52 PASS**, con seed
reinicializado antes de cada suite; no se modificaron RLS, RPC ni datos reales.
LIC-1 queda aprobada técnicamente en E2E local privado.
