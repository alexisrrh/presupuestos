# PRITECA Gestión — auditoría global y hoja de ruta de pendientes

Fecha de auditoría: 26-11-2026
Alcance: análisis local del repositorio; no se han aplicado cambios funcionales, SQL, remotos ni despliegues.

## Resumen ejecutivo

El repositorio contiene dos áreas funcionales consolidadas:

- presupuestos, con persistencia, numeración, PDF y configuración de empresa;
- control laboral, desde trabajadores hasta fichaje, incidencias, documentos privados y Control mensual CM-1–CM-5.

Las aprobaciones de fases son locales y E2E; no equivalen a producción ni a una revisión legal laboral. No existe todavía un módulo de licitaciones/obras implementado, un planificador de avisos por correo ni un sistema de nóminas oficiales.

## Inventario real

| Módulo | Implementado | Seguridad/pruebas | Pendiente o límite |
|---|---|---|---|
| Inicio/panel | Dashboard de presupuestos y accesos condicionados | Unitarias y E2E históricas | Unificar prioridades laborales y de presupuestos sin saturar el inicio |
| Presupuestos | Alta/edición, numeración, capítulos, PDF, backup y configuración | Suite de hooks/servicios y regresiones | Auditoría UX de formularios largos; no tocar el contrato aprobado |
| Trabajadores | CRUD controlado, revisión optimista, archivo/recuperación, historial y altas de acceso | SQL 1C–1E, RLS, 25/25 workers E2E | Operativa de incorporación inicial y política de conservación por decidir |
| Fichaje personal | Entrada/salida con hora de servidor, contador, historial, doble pulsación y reconciliación | E2E 2A–2H e histórico 51/51 | No hay pausas, vacaciones ni nómina; no inferir ausencias |
| Jornadas/calendario | Lista por trabajador, calendario, varios tramos, correcciones y anulaciones | SQL 2C/2G, Playwright móvil/escritorio | Mejoras UX P1 y reglas laborales aún no definidas |
| Incidencias | Solicitudes de fichaje olvidado, aprobación/rechazo, auditoría | SQL/E2E 2F | Avisos programados reales no implementados |
| Informes | Informe de tiempo y CSV existente | SQL 2E y E2E de informes | Definir exportación laboral definitiva y diferencia entre registrado/computable |
| Expedientes/documentos | Contratos, certificados, recibos, Storage privado, URLs firmadas y UI | SQL/HTTP/E2E 3A.1–3A.2 | Retención/eliminación legal y auditoría de descarga individual por decidir |
| Control mensual | CM-1 backend, CM-2 UI, CM-3 estimación orientativa, CM-4 CSV/PDF, CM-5 auditoría | SQL, 223 unitarias, 51/51 E2E, exportación E2E | Evidencias complementarias no bloqueantes: PDF multipágina, exportación cross-org directa, stale durante descarga y todas las resoluciones |
| Configuración/seguridad | Datos de empresa, logo, backups y navegación por capacidades | Tests de servicios y E2E heredadas | Revisar backup remoto y límites de configuración antes de producción |
| Licitaciones/obras | No hay páginas, tablas, RPC ni suites específicas | No aplicable | Diseñar alcance, expediente, versiones, plazos, documentos y auditoría |
| Tutorial interactivo | No iniciado por decisión expresa | No aplicable | Solo fase final, cuando todo el producto esté estable |

## Requisitos originales contrastados

- Fichaje sencillo y móvil: implementado y probado localmente.
- Gestión de trabajadores, jornadas, incidencias y resúmenes mensuales: implementado con RLS/auditoría y probado localmente.
- Documentación laboral privada: implementada en E2E oficial local.
- Licitaciones, obras y documentación por proyecto: todavía ausentes.
- Avisos por correo: únicamente requisito documentado. No existe scheduler, proveedor SMTP ni evidencia de envío; no deben darse por implementados.
- Aviso de jornada incompleta o varios días sin fichar: la UI muestra jornadas abiertas/incompletas y días «Sin registro»; no existe todavía una regla de planificación que permita enviar avisos sin falsos positivos.

## Auditoría UX/UI

### P0 — antes de cualquier publicación

1. Definir una revisión de seguridad de configuración y backups para el entorno destino.
2. Confirmar legalmente conservación, archivo y acceso a documentación laboral.
3. Definir calendario laboral/planificación antes de convertir días sin fichaje en tareas o avisos.
4. Verificar extremo a extremo la separación de credenciales y dominios antes de producción.

### P1 — siguiente bloque funcional

1. Diseñar licitaciones/obras como expediente, sin copiar el modelo de presupuestos.
2. Definir avisos internos y, solo después, correo programado con proveedor autorizado.
3. Completar evidencias CM-5 no bloqueantes: PDF con varios trabajadores/páginas, API directa entre organizaciones y exportación durante transición `needs_review`.
4. Mejorar el inicio administrativo para priorizar excepciones laborales sin duplicar navegación de presupuestos.

### P2 — consistencia visual

1. Reducir formularios largos en presupuestos y configuración mediante revelación progresiva.
2. Unificar estados vacío/carga/error/confirmación y mensajes en español.
3. Repetir capturas de accesibilidad, foco y teclado cuando se modifique cada módulo.

## Riesgos y dependencias

- La aprobación E2E local no certifica RLS ni configuración del proyecto remoto.
- `npm run build` mantiene un aviso no bloqueante de chunk >500 kB.
- Los backups y la política de restauración del destino deben verificarse antes de cualquier migración remota.
- Los cálculos salariales siguen siendo orientativos; no hay netos, IRPF, cotizaciones ni integración Sage 200.
- Ausencias, vacaciones, pausas y calendario pactado no están modelados como módulos aprobados.
- Storage depende de su línea base oficial y de la política legal de retención.
- La restauración SEG-1C reproduce buckets, metadatos y bytes Storage, pero la API restaurada devuelve `NoSuchKey`; se requiere el procedimiento oficial de índice/objetos antes de considerar recuperable el entorno.

## Hoja de ruta priorizada

| ID | Módulo | Tarea | Prioridad | Dependencias | Riesgo | Aceptación | Estado |
|---|---|---|---|---|---|---|---|
| SEC-01 | Operación | Inventariar destino, backups, Auth, dominios y variables sin extraer secretos | P0 | Autorización remota de lectura/escritura separada | Alto | Checklist firmado y rollback probado | Pendiente |
| SEC-02 | Documentos | Aprobar retención, archivo y acceso a documentos sensibles | P0 | Decisión legal/empresarial | Alto | Matriz por categoría y rol | Pendiente |
| LAB-01 | Calendario laboral | Definir planificación, ausencias y reglas de aviso | P0 | Decisión funcional | Alto | Días sin registro no generan falsos positivos | Pendiente |
| OPS-01 | CM | Completar evidencias CM-5 no bloqueantes | P1 | Fixtures E2E dedicadas | Bajo | PDF multipágina, cross-org API y stale export documentados | Pendiente de evidencia |
| UX-01 | Navegación | Priorizar excepciones en Inicio sin mezclar presupuestos y laboral | P1 | Auditoría UX con usuarios | Medio | Flujo principal medido en móvil/escritorio | Pendiente |
| ALERT-01 | Incidencias | Diseñar avisos internos y correo de tres jornadas sin fichar | P1 | LAB-01, proveedor SMTP | Alto | Scheduler, opt-out, auditoría y pruebas sin envío real | No iniciado |
| LIC-01 | Licitaciones | Diseñar expediente, requisitos, versiones, plazos y documentos | P1 | Alcance funcional aprobado | Alto | Modelo y matriz RLS aprobados antes de migrar | No iniciado |
| OBR-01 | Obras | Diseñar costes, documentación preventiva y seguimiento | P2 | LIC-01 y requisitos legales | Alto | No duplica presupuestos ni expedientes laborales | No iniciado |
| DOC-OBR-01 | Documentos de obra | Aprobar expediente documental privado, capacidades, categorías y conservación | P2 | OBR-01, DOC-1 y matriz jurídica | Alto | Modelo/RLS/Storage aprobados antes de migrar | DOC-OBR-1A–1D técnicas aprobadas; 1E parcialmente verificada; 1E.1 bloqueada por copia sin documentos y post-data Auth/Storage pendiente |
| UX-02 | Aplicación | Simplificar formularios y consistencia visual | P2 | UX-01 | Medio | Capturas y accesibilidad verificadas | Pendiente |
| TUT-01 | Tutorial | Tutorial interactivo contextual | Final | Todos los módulos cerrados | Medio | Recorridos guiados reales y accesibles | Aplazado |

## Próxima fase recomendada

No iniciar todavía un módulo de negocio nuevo. La siguiente acción recomendada es **SEC-01/SEC-02/LAB-01**, en modo de diseño y comprobación, antes de autorizar producción. Si se aprueba un módulo nuevo, el candidato funcional es LIC-01, no un sistema de nóminas.

## Criterios de completitud del producto

PRITECA Gestión solo podrá considerarse completa cuando, además de las fases locales aprobadas, exista: alcance v1 firmado, destino configurado y recuperable, política legal de documentos, avisos con calendario real, licitaciones/obras implementadas si forman parte del alcance, regresión integrada en el destino y procedimiento de soporte. La validación E2E local por sí sola no satisface esos criterios.
### SEG-1D — recuperación Storage pendiente

La restauración en volúmenes nuevos replica PostgreSQL/Auth, metadatos y bytes, pero la descarga autenticada continúa en `NoSuchKey`. El intento controlado de igualar `GLOBAL_S3_BUCKET`/`TENANT_ID` y de activar el modo multitenant no permite aprobar: el runtime requiere su control-plane de tenants y falla con una colisión de `migrations_pkey`. Falta un procedimiento oficial compatible de exportación/importación o bootstrap de Storage; no se deben duplicar archivos ni modificar RLS para sortearlo.

La prueba SEG-1E confirmó que los objetos nuevos funcionan por API (descarga y URL firmada HTTP 200), mientras los objetos copiados con `tar` no. La vía segura es importar por API/formato oficial y conservar las referencias lógicas; esta vía quedó ejecutada y verificada para los 13 documentos ficticios en SEG-1F.

### SEG-1F — recuperación Storage por API completada

La importación API se ejecutó en dos volúmenes desechables nuevos (`seg1f2` y `seg1f3`). Se recrearon los buckets privados y 13 objetos; las 13 descargas directas y 13 descargas firmadas devolvieron HTTP 200 con SHA-256 coincidente. Las 12 referencias de `worker_documents` resolvieron por ruta lógica, sin duplicados; el acceso anónimo fue rechazado y todos los buckets conservaron `public=false`. El procedimiento es válido para E2E local y no prueba todavía backups, cifrado, retención ni recuperación del proyecto gestionado.

### DOC-1 — política de conservación documental

Se completó el diseño en `docs/PRITECA-POLITICA-CONSERVACION-DOCUMENTAL.md`: inventario técnico, matriz por categoría, bloqueo LOPDGDD, registro de jornada de cuatro años (ET 34.9), documentación mercantil de seis años cuando aplica (Código de Comercio art. 30), relación con SEG-1 y estados operativos. Los plazos que dependen del documento (contratos, nóminas, Seguridad Social, PRL, fiscalidad específica y obras) no se han inventado y requieren validación jurídica.

**Estado:** DOC-1 diseño completado; pendiente de aprobación jurídica. Siguiente bloque: DOC-2 (validación de matriz y responsables), sin eliminación automática.

### CAL-1 — calendario laboral, vacaciones y ausencias

Diseño completado en `docs/PRITECA-CAL-1-CALENDARIO-LABORAL.md`. Define planificación jerárquica por organización/centro, turnos versionados, festivos territoriales, excepciones, solicitudes y saldos por movimientos, aislamiento RLS, auditoría y detección explicable. Un día sin fichaje permanece como “Sin registro” si no existe una regla planificada suficiente; no se infieren ausencias ni descuentos.

**Estado:** CAL-1 diseño completado; pendiente de aprobación funcional, laboral y jurídica. No se implementan migraciones ni avisos. Siguiente bloque propuesto: CAL-1A, decisiones de convenio, calendario y aprobadores.

### CAL-1A — implementación inicial preparada

La migración `20261127150000_phase_cal1a_labor_calendars.sql` y `supabase/tests/phase_cal1a_labor_calendars.sql` preparan calendarios, reglas, asignaciones y excepciones versionadas con RLS, capacidades laborales, auditoría y revisión optimista. No incluyen vacaciones, ausencias, festivos poblados, avisos ni cálculos salariales.

**Estado:** migración, correcciones incrementales y `20261127154000_phase_cal1a_update_revision_fix.sql` aplicadas en una distribución E2E nueva y completa, con Storage oficial (81 migraciones), Auth, PostgREST, Kong y worker-access en red interna sin puertos. Suite CAL-1A y regresiones SQL CM-1/CM-3, 1C–1E, 2A–2G y 3A.1 PASS; la concurrencia CAL-1A real confirmó `40001` sin sobrescritura. Las fixtures 1C/2E quedaron corregidas para ejecución repetible. Unitarias 223/223, lint, build y diff check PASS. El backend CAL-1A queda verificado en E2E local privado; la suite Playwright histórica no se ejecutó en esta composición porque no incluye frontend, por lo que la validación integrada de navegador queda pendiente. CAL-1 global y CAL-1B+ siguen pendientes de decisiones funcionales/laborales/jurídicas.
### CAL-1B — estado (27-11-2026)

Implementado el contrato HTTP de conflictos de revisión para calendarios (`40001` SQL directo, `PT409`/409 en PostgREST) y verificado con owner/employee ficticios y auditoría única. No se inicia la resolución de planificación ni el modelo de vacaciones/ausencias; quedan para CAL-1C–CAL-1F tras aprobación laboral y jurídica.
### CAL-1C — estado (27-11-2026)

Implementado el contrato backend de resolución de planificación efectiva por trabajador y fecha. Incluye asignación vigente, reglas semanales, excepciones, turnos partidos, medianoche, zona IANA y estado `unknown_planning`; mantiene RLS y no modifica fichajes. Pendiente la aprobación laboral/jurídica y las pruebas de integración específicas antes de declarar CAL-1C cerrada.
### CAL-1D — estado (27-11-2026)

Modelo técnico neutral de solicitudes de ausencia implementado y probado en E2E local. Quedan pendientes las decisiones de catálogo, devengo, saldos, justificantes, aprobadores y retención. No se inició CAL-1E ni CAL-1F.

### CAL-1D — cierre técnico (27-11-2026)

La migración `20261127180000_phase_cal1d_absence_requests.sql` y `phase_cal1d_absence_requests.sql` pasan en la distribución E2E completa. La matriz HTTP real verificó owner, employee, admin sin capacidad, organización ajena, anon y sesión inválida; la concurrencia dejó una sola resolución y auditoría. Se mantiene prohibido el UPDATE directo y no se exponen tipos ni solicitudes entre organizaciones.

El launcher `scripts/run-e2e-suite.ps1` usa la composición `priteca-cal1a-complete` y reinicializa fixtures antes de cada especificación. Dos ciclos reproducibles dieron 62/62 PASS por ciclo. El estado técnico de CAL-1D es **APROBADO EN E2E LOCAL PRIVADO**; la validación laboral/jurídica de reglas de ausencia permanece pendiente antes de CAL-1E/F.

### CAL-1D.1 — contrato HTTP (27-11-2026)

Implementada `20261127183000_phase_cal1d_absence_conflict_http.sql`: SQL directo conserva `40001`; PostgREST devuelve `409/PT409` solo para conflictos de revisión, con el código original en `details`. RLS, grants, auditoría y regresiones pasan; dos sesiones autorizadas dejan una única resolución.

La reconstrucción desde una base limpia sigue bloqueada en `20260719190000_release_1_business_data.sql` porque la composición base no inicializa `storage.buckets`. No se aprueba CAL-1D.1 hasta integrar una línea base oficial Storage reproducible. CAL-1E/F permanecen detenidas.
### CAL-1D.2 — Pendiente de cierre de reconstrucción limpia

La reconstrucción con la distribución oficial Supabase/Storage se ejecutó en un
proyecto Docker nuevo, con 80 migraciones Storage y 55 migraciones PRITECA
aplicadas. Las comprobaciones SQL, HTTP y la regresión de trabajadores pasan y
las definiciones CAL-1D coinciden con la copia E2E anterior.

Quedan dos bloqueos concretos antes de marcar CAL-1D.2 aprobada:

1. Hacer reproducible el bootstrap de contraseñas SCRAM de los roles técnicos
   (la imagen requiere ejecutar el script oficial con el superusuario efectivo,
   no con el rol `postgres` no-superusuario).
2. Aislar la suite Playwright integrada para que documentos y fichajes no
   compartan residuos; la ejecución conjunta actual demuestra contaminación
   posterior a la prueba documental, mientras que trabajadores aislado pasa
   25/25.

Hasta resolver ambos puntos, CAL-1D.2 permanece **PARCIALMENTE VERIFICADA** y no
se inicia CAL-1E.

### CAL-1D.3 — bootstrap y aislamiento completados (27-11-2026)

Se resolvieron los dos bloqueos de CAL-1D.2 en una composición nueva y
desechable: `bootstrap-roles` alinea automáticamente las contraseñas SCRAM de
los roles técnicos usando el superusuario efectivo de la distribución, y
`run-cal1d3-suite.ps1` reinicializa fixtures por especificación. La distribución
oficial utilizada registra 80 migraciones Storage (la cifra 81 de registros
anteriores pertenece a otra revisión; no se añadieron migraciones artificiales).

La ejecución integrada fue reproducible: 62/62 Playwright PASS en cada uno de
dos ciclos (124/124), 14/14 suites SQL PASS, HTTP de concurrencia 200/409
PT409, unitarias 223/223, lint, build, bundle local-only y diff check PASS.
La composición no publica puertos y conserva los volúmenes protegidos.

**CAL-1D.3: APROBADA EN E2E LOCAL PRIVADO.** CAL-1E/F siguen pendientes de las
decisiones laborales y jurídicas documentadas; no se inician en este bloque.

### CAL-1E — detección controlada completada (27-11-2026)

La migración `20261127190000_phase_cal1e_controlled_detection.sql` añade la RPC
de lectura `detect_labor_calendar_exceptions`. Compara calendario efectivo,
jornadas y solicitudes sin crear ausencias, modificar fichajes, calcular
descuentos ni enviar notificaciones. Distingue `no_punch` de
`unknown_planning`, y mantiene `pending_request` sin alterar horas.

La suite CAL-1E y las regresiones suman **15/15 SQL PASS**; HTTP mantiene
`200/409 PT409`; Playwright completo sobre el bootstrap oficial pasa **62/62**;
unitarias 223/223, lint, build, bundle local-only y diff check PASS. No se
ampliaron privilegios ni se tocaron `offline`, `rebuild4` o producción.

**CAL-1E: APROBADA EN E2E LOCAL.** La revisión laboral/jurídica de las reglas
continúa pendiente. CAL-1F (UX y avisos) queda explícitamente sin iniciar.

### CAL-1F — detección con límite temporal (27-11-2026)

Se corrigió mediante `20261127193000_phase_cal1f_detection_cutoff.sql` la
clasificación prematura de jornadas futuras como `no_punch`. La RPC calcula el
fin efectivo de los segmentos y mantiene `planned/not_started` hasta que el
horario termina, incluyendo medianoche y `Europe/Madrid`. La prueba CAL-1E
ampliada pasó en PostgreSQL E2E; no se crean avisos ni se escriben fichajes.

La subfase queda **PARCIALMENTE VERIFICADA**: faltan la aprobación de reglas
laborales/jurídicas y el diseño/implementación posterior de avisos internos o
correo. Las expectativas históricas de lectura directa de `workers` en 2B/2C
siguen incompatibles con el acceso protegido de la ficha propia; se conserva
el comportamiento actual y no se modifican esas suites en este alcance.

### CAL-1F.1 — cierre de incompatibilidades históricas (27-11-2026)

Se actualizó `phase2b_personal_time_tracking_read.sql` para verificar que el
empleado ve únicamente su ficha propia. Se añadió
`20261127194000_phase_cal1f_admin_listing_guard.sql`, que impide que un empleado
use `admin_list_work_sessions` como listado administrativo; owner/admin laboral
mantienen su alcance organizativo.

La regresión completa alcanzó **24/24 SQL PASS**, HTTP **17/17 PASS**, unitarias
223/223, lint, build y diff check PASS. **CAL-1F: APROBADA TÉCNICAMENTE EN E2E
LOCAL**. Persisten las decisiones laborales/jurídicas y el diseño futuro de
avisos; no se inicia scheduler ni correo.

### CAL-1F.2 — validación integrada y diseño de alertas (27-11-2026)

El conjunto Playwright integrado descubrió **62 pruebas en 10 archivos** y se
ejecutó con el bundle apuntando exclusivamente a Kong local y la clave pública
ficticia. SQL 24/24, HTTP 17/17, unitarias 223/223, lint, build y diff check
PASS. El incidente inicial `Failed to fetch` se corrigió reconstruyendo el
bundle con las variables E2E correctas.

La especificación de alertas de tres jornadas programadas sin fichar queda en
`docs/PRITECA-CAL-2-ALERTAS-PERSONAL.md`. Es diseño pendiente de aprobación;
no se activan cron, scheduler, correo ni comunicaciones disciplinarias.
### CAL-2A — motor interno de alertas (28-11-2026)

Implementada y verificada en E2E local la evaluación manual de tres jornadas
programadas finalizadas sin fichaje. Migración:
`supabase/migrations/20261127200000_phase_cal2a_internal_labor_alerts.sql`;
prueba: `supabase/tests/phase_cal2a_internal_alerts.sql`.

Resultados: 25 aserciones CAL-2A PASS, 25/25 suites SQL de regresión PASS,
HTTP 17/17 PASS, Playwright 62/62 PASS y unitarias 223/223 PASS; lint, build,
bundle local-only y diff check PASS. El motor mantiene RLS, auditoría,
idempotencia y supersesión tras reevaluación. No se activan scheduler, correo,
SMS, push ni comunicaciones disciplinarias.

Estado: **CAL-2A APROBADA TÉCNICAMENTE EN E2E LOCAL**. Pendientes: bandeja
Mobile First, resolución administrativa, concurrencia distribuida adicional y
validación laboral/jurídica de tolerancias, festivos, ausencias y retención.

### CAL-2C — evaluación controlada de alertas (30-11-2026)

Implementada la evaluación interna por organización mediante
`evaluate_labor_alerts_for_organization`, sin scheduler ni comunicaciones. La
ejecución es explícita, autorizada por capacidad laboral, serializada por
ventana y delegada en CAL-2A. Repeticiones y dos sesiones concurrentes no
duplican alertas ni auditorías y una alerta resuelta no se reabre.

SQL CAL-2C, concurrencia SQL, Playwright integrado 66/66, unitarias, lint,
build y diff check PASS. **CAL-2C APROBADA TÉCNICAMENTE EN E2E LOCAL**. Quedan
pendientes la autorización de cualquier scheduler de destino, las reglas
laborales definitivas y los canales externos.

### CAL-2D — pendiente de definición

La documentación vigente no define formalmente una subfase CAL-2D. El trabajo
relacionado con automatización y notificaciones permanece en `ALERT-01`, que
exige primero diseñar avisos internos y aprobar proveedor, consentimiento,
opt-out, horario, reintentos, retención y auditoría. No se crea scheduler ni
canal de notificaciones hasta contar con ese alcance aprobado.

### Licitaciones y obras — diagnóstico inicial (30-11-2026)

La auditoría solicitada para iniciar el módulo de licitaciones y obras confirma
que no existe todavía una fase formal aprobada ni un módulo persistente de
licitaciones, expedientes u obras. No se encontraron tablas, migraciones, RPC,
servicios React, rutas, pruebas RLS o fixtures específicas de esos dominios.
Por tanto, no se crean migraciones ni pantallas especulativas.

El módulo de presupuestos sí existe y permanece separado: utiliza sus tablas,
RPC, servicios y pantallas actuales (`budgets`, capítulos, partidas, clientes,
`Dashboard` y `NewBudget`). Sus campos de proyecto no se reinterpretan como
expedientes de licitación ni como obras.

El primer alcance recomendado, pendiente de aprobación, es **LIC-1 —
expedientes de licitación**: catálogo organizativo con expediente, órgano de
contratación, denominación, localidad, plazo, estado, responsable y una
referencia opcional a un presupuesto existente. Incluiría RLS, capacidades,
auditoría y revisión optimista, pero no adjudicación económica, obra, cálculo
de costes ni documentos sensibles hasta aprobar sus contratos. La fase
posterior **OBR-1** debería definir la creación y trazabilidad de una obra a
partir de una adjudicación, sin duplicar presupuestos.

Antes de implementar LIC-1 deben aprobarse la máquina de estados, la relación
licitación-presupuesto, unicidad del expediente, capacidades responsables,
semántica monetaria y de plazos, relación con obras, categorías documentales,
retención y criterios de aceptación E2E.

### LIC-1 — expedientes de licitación (30-11-2026)

Se implementó la primera estructura de expedientes en la migración
`20261130130000_phase_lic1_tender_expedients.sql`, con RPC seguras, RLS,
capacidad `tenders_manage`, auditoría y control de revisión. La interfaz
`src/pages/Tenders.jsx` está integrada en la navegación administrativa y móvil.
No se implementan obras, documentos comerciales ni ALERT-01.

La aprobación de LIC-1 queda pendiente de ejecutar el SQL/RLS, la matriz HTTP,
Playwright y las regresiones sobre la composición E2E privada.

### LIC-1.2 — cierre (30-11-2026)

Se estabilizaron las fixtures de Control mensual y Documentos 3A.2 y se fijó
el límite numérico requerido por Storage 1.90.1 en el override E2E. Las dos
regresiones afectadas pasaron (5/5 y 3/3) y la regresión integrada de nueve
suites alcanzó 52/52 casos Playwright, junto con 223/223 unitarias, lint, build
y diff check. **LIC-1 queda aprobada en E2E local privado.** OBR-1 permanece
pendiente y no se inicia en esta entrega.

### LIC-1.1 — validación E2E (30-11-2026)

La composición aislada aplicó 62/62 migraciones. SQL LIC-1, HTTP LIC-1 y
Playwright LIC-1 **2/2 PASS**. Se corrigieron los privilegios DML heredados de
`authenticated` con `20261130132000_phase_lic1_privilege_hardening.sql`.

La regresión integrada no está completamente verde: Control mensual y
documentos 3A.2 fallaron por fixtures no preparadas, mientras trabajadores,
acceso, correcciones, CAL, UX y LIC-1 pasaron. LIC-1 queda pendiente de cierre
hasta repetir esas dos suites con fixtures aisladas.

### OBR-1 — obras adjudicadas (01-12-2026)

OBR-1 queda implementada y aprobada técnicamente en E2E local privado. Incluye
expedientes de obra vinculados a licitaciones adjudicadas, auditoría, RLS,
capacidad `works_manage`, RPC con revisión optimista y navegación responsive.
SQL, HTTP y Playwright OBR-1 pasan; también pasan LIC-1, la regresión de
trabajadores, unitarias, lint, build y diff check. No se inicia todavía la
planificación operativa, certificaciones, costes, partes ni documentos de obra.

### DOC-OBR-1E.2 — recuperación documental completa (02-12-2026)

Restauración aislada Auth/PostgreSQL/Storage técnicamente verificada: manifiesto
`3/3` hashes iguales, integridad referencial y matriz de permisos PASS; SQL
DOC-OBR-1A/1B/1C y controles de código PASS. Estado **PARCIALMENTE
VERIFICADA**, pendiente de ejecutar la regresión Playwright integrada sobre el
nuevo volumen restaurado. No se reutiliza evidencia histórica como PASS nueva.
\n