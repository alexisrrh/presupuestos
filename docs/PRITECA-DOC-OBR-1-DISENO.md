# PRITECA Gestión — DOC-OBR-1: expediente documental privado por obra

Estado: **DOC-OBR-1E.1 BLOQUEADA; DOC-OBR-1E PARCIALMENTE VERIFICADA**

## Alcance identificado

La hoja de ruta todavía no contiene una fase formal DOC-OBR-1. OBR-1 define la
obra, su licitación adjudicada, el presupuesto opcional, los estados y la
auditoría, pero no un repositorio documental comercial. Este documento prepara
la subfase sin crear migraciones, buckets ni pantallas hasta aprobar las
decisiones pendientes.

Quedan fuera PSS/CAE operativo, apertura de centro, planos, certificaciones,
facturas, costes, proveedores, rentabilidad y listas de requisitos legales.

## Modelo propuesto

Crear, cuando se apruebe, `work_documents`, separado de `worker_documents`, con
organización, obra, tipo, título, estado lógico, nombre original, MIME, tamaño,
ruta privada, versión, hash, actor, fechas y referencia a la versión anterior.
La relación `(work_id, organization_id)` debe referenciar la obra de la misma
organización. El binario vivirá en un bucket privado separado del laboral.

Categorías extensibles: adjudicación/contrato, proyecto técnico, planos,
seguridad y salud, CAE, apertura de centro, prevención, autorizaciones,
certificados, actas/replanteos, certificaciones, facturas y otros. Ninguna se
considera obligatoria sin aprobación jurídica y operativa.

## Capacidades y acceso propuestos

Se propone una capacidad independiente `work_documents_manage`; no se hereda
automáticamente `works_manage`, `labor_documents_manage` ni capacidades
salariales.

| Actor | Acceso propuesto |
|---|---|
| Owner | Gestionar documentos de obras de su organización según la matriz aprobada |
| Admin con `work_documents_manage` | Subir, versionar, archivar y descargar según categoría |
| Admin sin capacidad | Sin documentos de obra |
| Employee | Sin acceso por defecto; publicación explícita futura si se aprueba |
| Anon/externo/otra organización | Denegado |

La autorización debe resolver `auth.uid()`, membresía activa, organización,
obra y capacidad en PostgreSQL. Las rutas de Storage nunca serán autorización.

## Operaciones y auditoría propuestas

RPC futuras: registrar subida/versionado, consultar metadatos, generar URL
firmada limitada, archivar lógicamente y consultar historial. Usarán
`SECURITY DEFINER` solo si el RLS de Storage lo exige, con `search_path` fijo y
`EXECUTE` limitado a `authenticated`.

`work_document_audit_log` registrará actor, organización, obra, documento,
versión, operación, estado, motivo y fecha del servidor; nunca URLs firmadas,
credenciales, contenido ni rutas temporales. Las escrituras tendrán revisión
optimista y no auditarán operaciones rechazadas como confirmadas.

## Storage, conservación y bloqueos

El bucket será privado, con nombres no predecibles y autorización server-side.
No se reutilizará `worker_documents` ni su bucket laboral. DOC-1 deja sin
resolver los plazos específicos de contratos de obra, PSS/CAE, certificaciones,
facturas, actas y prevención. Archivar no equivale a bloquear ni eliminar.
No se automatizará eliminación física hasta aprobar conservación, responsables,
excepciones legales y conciliación con SEG-1.

## Decisiones bloqueantes

1. Nombre definitivo de la capacidad y categorías por rol.
2. Acceso universal del owner o capacidad explícita también para owner.
3. Publicación a trabajadores y categorías permitidas.
4. Límites MIME/tamaño y validación de archivos.
5. Duración de URLs firmadas y auditoría de descargas.
6. Plazos de conservación, bloqueo, archivo y eliminación.
7. Responsables y doble aprobación de operaciones sensibles.
8. Relación futura con presupuestos y documentación económica.

## DOC-OBR-1A implementada

La migración `20261201120000_phase_doc_obr1a_work_documents.sql` crea los
metadatos versionados `work_documents` y la auditoría append-only
`work_document_audit_log`. Las operaciones `create_work_document` y
`create_work_document_version` validan actor, organización, obra y revisión;
las versiones se insertan como filas nuevas y no se sobrescriben ni eliminan.
RLS está habilitado con `FORCE`, sin DML directo para `authenticated`.

Las capacidades `work_documents_read`, `work_documents_manage` y
`work_financial_documents_read` quedan separadas de las capacidades laborales,
salariales y de gestión de obras. DOC-OBR-1A solo usa las dos primeras para
metadatos; no habilita documentos económicos ni publicación a empleados.

No se creó bucket ni se activaron subidas, descargas o URLs firmadas: esas
operaciones quedan para DOC-OBR-1C, tras aprobar límites y conservación.

## DOC-OBR-1B implementada: separación de documentación económica

La migración `20261201130000_phase_doc_obr1b_document_capabilities.sql` endurece
la matriz de acceso sin crear Storage ni interfaz. `billing` y `certification`
requieren expresamente `work_financial_documents_read`; `work_documents_manage`
y `work_documents_read` solo permiten categorías no económicas. La gestión de
documentos económicos exige ambas capacidades, salvo el owner autorizado por
la política existente. RLS y las RPC aplican la misma comprobación basada en
`auth.uid()` y la organización protegida.

La auditoría incluye el tipo documental y solo registra altas/versiones
confirmadas. Se verificaron DML directo denegado, conflicto PT409, aislamiento
entre organizaciones, employee/anon y separación entre capacidad documental y
financiera. Storage, URLs firmadas y UI siguen fuera de DOC-OBR-1B.

## DOC-OBR-1C implementada: Storage privado

La migración `20261201140000_phase_doc_obr1c_private_storage.sql` crea el bucket
privado `work-documents`, separado de `labor-documents`, sin fijar todavía un
límite de tamaño de negocio. Las políticas de `storage.objects` solo permiten insertar o leer cuando
la ruta coincide exactamente con `work_documents.storage_path`, la obra y la
organización están protegidas por la fila documental y la capacidad corresponde
a la categoría. `billing` y `certification` mantienen la separación de
`work_financial_documents_read` de DOC-OBR-1B.

No se conceden UPDATE ni DELETE de objetos: las nuevas versiones son filas
append-only de `work_documents`. Las subidas se realizan por la API oficial de
Storage con sesión Auth; las descargas y URLs firmadas vuelven a pasar por RLS.
Las URLs firmadas son temporales y no contienen credenciales. La integración
React se describe en la subfase DOC-OBR-1D.

## Plan posterior

- **DOC-OBR-1A:** aprobar matriz, categorías y conservación.
- **DOC-OBR-1B:** separación por categoría económica, RLS, capacidades y
  auditoría incremental.
- **DOC-OBR-1C:** bucket privado, políticas Storage y pruebas HTTP.
- **DOC-OBR-1D:** integración en `Works.jsx` y Playwright.
- **DOC-OBR-1E:** regresión integrada y restauración ficticia.

## DOC-OBR-1D implementada: interfaz integrada en Obras

La interfaz documental se integró en el drawer existente de `Works.jsx`, sin
crear un gestor paralelo. `workService.js` consulta metadatos autorizados, crea
documentos y versiones mediante las RPC existentes y sube binarios con la API
oficial de Storage usando `upsert: false`. Cada subida verifica los bytes antes
de mostrar confirmación; los errores no presentan un éxito engañoso.

Las categorías económicas siguen separadas por capacidades. Las descargas
generan URLs firmadas de 60 segundos tras autorización; no se persisten ni se
aceptan rutas editables. Las versiones son filas append-only y la interfaz
mantiene estados de carga, vacío y error, sin eliminación física.

La prueba `tests/e2e/doc-obr1d-documents.e2e.spec.js` validó subida,
versionado, descarga firmada y ausencia de scroll horizontal en móvil.

**DOC-OBR-1D: APROBADA TÉCNICAMENTE EN E2E LOCAL.** Continúan pendientes la
restauración integral reproducible de Auth/Storage y la validación jurídica de
conservación. La regresión integrada 1E ya está ejecutada.

## DOC-OBR-1E — cierre integrado

La composición `priteca-cal1a-complete` ejecutó las ocho suites del lanzador
integrado: **51/51 PASS**, código 0. DOC-OBR-1D pasó **2/2** en un segundo
ciclo, y la matriz HTTP Storage pasó de nuevo completa (incluidos aislamiento,
documentos económicos, URLs firmadas y caducidad). Las fixtures se hicieron
repetibles eliminando primero auditoría y borradores mensuales ficticios que
referenciaban trabajadores.

Se corrigió la configuración E2E de Storage v1.90.1 con región local y límites
numéricos oficiales de subida (`FILE_SIZE_LIMIT`/`UPLOAD_FILE_SIZE_LIMIT`),
manteniendo el bucket privado. La corrección es solo de infraestructura E2E.

La restauración PostgreSQL + Storage quedó bloqueada al ensayar un PostgreSQL
vacío: el dump contiene el esquema Auth de la distribución oficial, mientras la
imagen desnuda no incluye ese bootstrap; `pg_restore` rechazó tablas y columnas
Auth incompatibles. La copia ficticia se conservó y los contenedores/volúmenes
temporales se eliminaron. Debe repetirse sobre el bootstrap oficial de Auth y
Storage antes de aprobar 1E.

## DOC-OBR-1E.1 — diagnóstico de restauración compatible

Se verificó que el bootstrap oficial local arranca con PostgreSQL 17.6,
GoTrue, PostgREST y Storage saludables. La copia `20261202-092316` es íntegra
(`postgres.dump` y `storage.tar` con hashes registrados), pero fue creada antes
de generar documentos de obra: el catálogo restaurado contiene cero filas de
`work_documents` y no ofrece hashes de documentos que comparar.

La carga explícita de `auth.users` e `auth.identities` funciona sobre las tablas
Auth oficiales. La restauración pública llega a crear tablas y datos, pero el
post-data completo requiere un catálogo de restricciones compatible; los
intentos parciales se descartaron y no se aceptan como restauración final. Se
detuvieron y eliminaron únicamente los volúmenes temporales oficiales.

**DOC-OBR-1E.1: BLOQUEADA.** Para continuar se necesita una nueva copia
ficticia tomada después de subir documentos de obra, junto con un procedimiento
de post-data reproducible que preserve Auth/Storage oficiales y verifique los
hashes mediante la API de Storage.

## DOC-OBR-1E.2 — recuperación documental completa (02-12-2026)

Se creó una fuente E2E ficticia nueva sobre la distribución oficial local de
Supabase y un destino independiente, ambos en redes internas sin puertos. Se
generaron dos organizaciones, dos obras, tres documentos (incluida una versión
v2 y un documento económico), tres objetos físicos y su auditoría. El manifiesto
registra organización, obra, documento, versión, categoría, ruta, tamaño y
SHA-256.

Los artefactos están en `evidence/doc-obr1e2/source-backup/` y el manifiesto
restaurado en `evidence/doc-obr1e2/dest-manifest.json`. La comparación dio
`3/3` objetos iguales por ruta, tamaño y hash. Integridad referencial: 3
documentos, 3 auditorías, 3 objetos, 2 obras y 0 huérfanos. Auth conservó los
UUID ficticios originales; las sesiones y refresh tokens se limpiaron antes del
primer login. Owner y admin documental descargan lo autorizado; employee,
otra organización, anon y la ruta Storage directa sin sesión son rechazados.

Las suites SQL DOC-OBR-1A/1B/1C pasaron en el destino. Se reconciliaron las ACL
del esquema Storage gestionado para dejar SELECT/INSERT únicamente a
`authenticated`, sin UPDATE/DELETE y sin acceso anon. No se aplicó el comentario
de tabla sobre `storage.buckets` porque su propietario es
`supabase_storage_admin`; no afecta datos, RLS ni permisos.

Unitarias 223/223, lint, build y `git diff --check` pasaron. La regresión
Playwright integrada 51/51 y HTTP Storage 20/20 son evidencias previas de la
composición aprobada, no una nueva ejecución sobre este volumen restaurado.
Por tanto, la subfase conserva estado **PARCIALMENTE VERIFICADA** hasta repetir
la regresión de navegador integrada contra el destino restaurado. La validación
jurídica de conservación sigue pendiente.
