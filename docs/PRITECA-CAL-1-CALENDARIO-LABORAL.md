# PRITECA Gestión — CAL-1: diseño de calendario laboral, vacaciones y ausencias

Estado: **CAL-1 DISEÑO COMPLETADO; CAL-1A VALIDADA EN E2E LOCAL PRIVADO**
Fecha: **27-11-2026 (Europe/Madrid)**
Alcance: diseño local. No se han creado tablas, migraciones, RPC, políticas, pantallas ni automatizaciones.

## 1. Objetivo y límites

CAL-1 define las fuentes necesarias para comparar planificación y fichajes sin clasificar un día sin registro como ausencia injustificada. El sistema distinguirá:

- **Planificado:** existe una regla de jornada/turno aplicable.
- **Registrado:** existe al menos un tramo en `work_sessions`.
- **Ausencia declarada:** existe una solicitud aprobada o una incidencia con causa válida.
- **No planificado / sin información:** no existe una regla suficiente para inferir obligación de trabajo.
- **Pendiente de revisión:** hay conflicto, solapamiento, jornada incompleta o solicitud pendiente.

CAL-1 no calcula nóminas, descuentos, horas extra legales ni sanciones. Tampoco modifica registros de jornada: las correcciones siguen usando el circuito 2F/2C y su auditoría.

## 2. Reutilización y carencias detectadas

| Fuente existente | Reutilización | Carencia para CAL-1 |
|---|---|---|
| `workers` y organización/membresías | Identidad, organización, estado activo/archivado y capacidades | Regla de calendario aplicable y centro habitual |
| `worker_employment_records` | Vigencia contractual, jornada pactada, categoría | Distribución concreta por día/turno y calendario aplicable |
| `work_sessions` y auditoría | Hechos registrados, tramos, revisiones y actor | Comparador planificado-vs-real, sin duplicar fichajes |
| Solicitudes 2F | Corrección/olvido, estado y resolución | Relación explícita con la excepción de calendario |
| CM-1–CM-5 | Resumen mensual, incidencias y fingerprints | Fuentes de planificación y estados de ausencia |
| Storage documental | Justificantes privados cuando se apruebe su uso | Categoría, retención y capacidad específica para justificantes |
| Navegación/calendario 2G | Componentes visuales, drawer y estados | Datos reales de planificación; no reutilizar datos simulados |

CAL-1A implementa únicamente la base versionada de calendarios, reglas semanales, asignaciones y excepciones; vacaciones, ausencias, festivos poblados y avisos siguen sin implementarse.

## 3. Modelo funcional propuesto

### 3.1 Jerarquía de calendarios

1. **Organización:** zona horaria por defecto, país y reglas generales.
2. **Centro de trabajo:** municipio/comunidad, zona horaria y calendario local.
3. **Calendario laboral:** conjunto versionado de reglas de laborabilidad y festivos.
4. **Turno/plantilla:** hora de inicio/fin, descansos previstos y tolerancias configuradas.
5. **Asignación:** trabajador o grupo, centro, calendario, turno y vigencia.
6. **Excepción individual:** cambio temporal de turno, día trabajado/no trabajado o ajuste pactado.

La resolución de una fecha debe devolver una única regla efectiva o `sin información suficiente`, además de las reglas que fueron descartadas y su motivo. Nunca se debe resolver por nombre del centro o por datos enviados desde React.

### 3.2 Vacaciones y ausencias

Las solicitudes deben ser entidades separadas de `work_sessions`:

- `absence_requests`: trabajador, organización, tipo, intervalo local, zona horaria, motivo mínimo, estado, solicitante, aprobador y revisión.
- `absence_request_audit_log`: transición, actor, motivo, fecha del servidor y revisión.
- `leave_balance_movements`: movimientos de devengo, ajuste, consumo y reversión; no un contador editable.
- `absence_types`: catálogo por organización con código, si consume saldo y si requiere justificante.
- `absence_attachments`: referencia privada a Storage, solo si se aprueba legalmente y con capacidad separada.

Estados mínimos: `draft`, `pending`, `approved`, `rejected`, `cancelled`, `needs_review`. Las transiciones y el aprobador efectivo deben validarse en PostgreSQL.

### 3.3 Festivos

Los festivos se modelan por fecha local y ámbito (`estatal`, `autonómico`, `municipal`, `empresa`), con fuente, año, ámbito territorial y vigencia. No se deben copiar calendarios oficiales automáticamente sin revisar la fuente y el año. Un festivo solo informa de la planificación; no prueba por sí solo que una persona no debiera trabajar.

### 3.4 Obras y centros futuros

Una obra podrá consumir una asignación de centro/calendario existente cuando el módulo de obras se implemente. No se crea en CAL-1 una segunda tabla de horarios por obra ni se sustituye el calendario del centro.

## 4. Reglas de detección

La detección debe producir hechos explicables, no juicios laborales:

| Situación | Resultado sugerido | Acción |
|---|---|---|
| Día planificado con entrada y salida coherentes | `complete` | Ninguna o revisión informativa |
| Día planificado con entrada sin salida | `open` / `incomplete` | Avisar al trabajador y priorizar revisión |
| Día planificado sin tramo | `no_punch` | Mostrar “Sin registro”; no descontar ni llamar ausencia injustificada |
| Solicitud pendiente | `pending_request` | Esperar resolución; no modificar horas computables |
| Solicitud aprobada | `approved_correction` o `approved_absence` | Aplicar solo el efecto definido y auditable |
| Día festivo aplicable | `holiday` | Informar de la regla; permitir excepciones/turnos |
| Turno partido | `multiple_segments` | Comparar todos los tramos, no solo el primero |
| Cruce de medianoche/DST | `timezone_review` si hay ambigüedad | Conservar instantes oficiales y mostrar hora local |
| Sin calendario o contrato suficiente | `unknown_planning` | No inferir obligación ni generar aviso automático |

Las alertas automáticas solo se podrán activar cuando exista una regla planificada inequívoca, un canal aprobado y una política de excepciones. El sistema no enviará avisos por simples huecos de datos.

## 5. Tiempo y zona horaria

- Persistir instantes de fichaje como `timestamptz` usando la hora oficial del servidor.
- Persistir en la regla la zona IANA (`Europe/Madrid` u otra autorizada), nunca solo un offset.
- Mostrar fechas y horas en la zona de la asignación efectiva.
- En cambios DST, conservar el instante y marcar horas locales ambiguas o inexistentes para revisión.
- Los intervalos de vacaciones se almacenan como fechas locales inclusivas, con una política explícita para medios días y turnos nocturnos.
- No convertir automáticamente un turno que cruza medianoche en dos jornadas.

## 6. Permisos y seguridad

| Operación | Owner | Admin laboral | Admin sin capacidad | Employee | Otra org./anon |
|---|---:|---:|---:|---:|---:|
| Consultar calendario de su organización | Sí | Sí, capacidad laboral | No, salvo vista mínima autorizada | Solo reglas propias necesarias | No |
| Crear/modificar calendario y turnos | Sí | Sí, capacidad laboral | No | No | No |
| Solicitar vacaciones/ausencia propia | Sí, si también es trabajador | Sí, si también es trabajador | Sí, si también es trabajador | Sí | No |
| Aprobar solicitud ajena | Sí, sin autoaprobación | Sí, sin autoaprobación | No | No | No |
| Consultar saldo propio | Sí, si aplica | Sí, si aplica | Sí, si aplica | Sí | No |
| Gestionar saldos ajenos | Sí | Capacidad laboral explícita | No | No | No |
| Ver justificantes | Capacidad específica | Capacidad específica | No | Solo propios publicados | No |

La autorización debe basarse en membresías/capacidades protegidas y `auth.uid()`, no en nombres, roles editables, `user_metadata` ni identificadores enviados por el navegador. Las políticas deberán aislar organización, centro y trabajador; las funciones privilegiadas solo se justificarán si RLS invoker no permite el flujo y deberán fijar `search_path` y comprobar actor/alcance.

Daniel/Alexis, si tienen ficha habilitada, podrán solicitar sus propias ausencias pero no autoaprobarlas. La organización debe elegir entre segundo aprobador, escalado o estado pendiente para solicitudes de owner/admin.

## 7. Auditoría y concurrencia

Toda modificación de calendario, asignación, festivo, solicitud o saldo registra actor, organización, objeto, operación, motivo, revisión y fecha de servidor. Las auditorías son append-only para la aplicación.

Se requiere revisión optimista para aprobar/rechazar, cancelar, consumir o revertir saldo y modificar asignaciones. Un conflicto devuelve un error identificable y no reintenta automáticamente. Una solicitud pendiente nunca cambia las horas registradas ni computables hasta una transición aprobada.

## 8. Experiencia administrativa y personal

La plataforma prepara automáticamente:

- Calendario efectivo y su fuente.
- Trabajadores con planificación incompleta.
- Días que requieren revisión.
- Solicitudes pendientes y saldos con movimientos.
- Excepciones DST, medianoche y solapamientos.

El administrativo revisa excepciones en tarjetas y drawer, confirma transiciones y aporta solo el motivo necesario. El trabajador ve su calendario, saldo, solicitudes y estados propios. En móvil se usa vista progresiva; en escritorio, calendario y detalle lateral. No se muestran botones de presupuestos dentro de fichaje/calendario laboral.

## 9. Criterios de aceptación futuros

1. Un empleado con calendario semanal obtiene la regla efectiva correcta por fecha.
2. Un centro de otra comunidad aplica sus festivos sin contaminar otra organización.
3. Un cambio de turno versionado no altera jornadas históricas.
4. Un día sin registro se presenta como “Sin registro”, sin descuento ni ausencia injustificada.
5. Una solicitud pendiente no cambia horas; una aprobada deja auditoría y efecto trazable.
6. Employee no ve solicitudes, saldos o justificantes de otros trabajadores.
7. Owner/admin no puede autoaprobar su solicitud.
8. Dos aprobaciones concurrentes producen una sola transición y un conflicto identificable.
9. Medianoche y DST conservan instantes oficiales y requieren revisión cuando proceda.
10. Repetir seeds ficticios en distinto orden no genera duplicados ni depende de residuos.
11. Fichajes, correcciones 2F y CM-1–CM-5 no sufren cambios de esquema no previstos.
12. No se activan avisos automáticos hasta validar planificación, canal y política de excepciones.

## 10. Subfases propuestas

- **CAL-1A — decisiones funcionales:** convenio/calendario aplicable, centros, turnos, medios días, aprobadores y reglas de saldo.
- **CAL-1B — modelo y RLS:** migraciones versionadas, capacidades, auditoría y contratos de lectura; sin automatizar avisos.
- **CAL-1C — resolución de planificación:** servicio/RPC que devuelve regla efectiva y excepciones explicables.
- **CAL-1D — vacaciones y ausencias:** solicitudes, movimientos de saldo, justificantes privados y concurrencia.
- **CAL-1E — detección controlada:** comparación con jornadas, estados y pruebas de falsos positivos.
- **CAL-1F — UX y avisos:** interfaz Mobile First y avisos solo después de aprobación funcional y legal.

## Decisiones pendientes

- Convenios y reglas de jornada por organización/centro.
- Fuente oficial y responsable de mantener festivos autonómicos/municipales.
- Política de devengo, redondeo, arrastre y caducidad de vacaciones.
- Tipos de ausencia, justificantes y plazos de solicitud.
- Aprobador alternativo para owner/admin y delegaciones.
- Tratamiento de trabajadores multi-centro o multi-obra.
- Retención de solicitudes, saldos y justificantes conforme a DOC-1.
- Canal, frecuencia y consentimiento/opt-out de futuros avisos.

## Estado

**CAL-1A: BACKEND VERIFICADO EN E2E LOCAL PRIVADO (PostgreSQL); regresión Playwright histórica pendiente en esta composición.**
**CAL-1 global: DISEÑO COMPLETADO — PENDIENTE DE APROBACIÓN FUNCIONAL, LABORAL Y JURÍDICA.**

### Evidencia sobre distribución E2E completa (27-11-2026)

- La composición aislada `.local/priteca-e2e/compose.cal1a-complete.yaml` utiliza red `internal=true`, volúmenes nuevos `priteca-cal1a-complete-db-data` y `priteca-cal1a-complete-storage-data`, y no publica puertos. Las imágenes locales quedaron fijadas a los digests de PostgreSQL 17.11, GoTrue 2.197.0, PostgREST 16.5, Storage 1.90.1, Kong 2.8.1 y Edge Runtime 1.78.1.
- Storage se inicializó mediante 81 migraciones oficiales. La imagen 1.90.1 requiere `FILE_STORAGE_BACKEND_PATH`; se añadió únicamente en el override E2E. Auth, PostgREST, Storage y Kong arrancaron saludables y la red fue comprobada como interna.
- Se aplicaron cronológicamente las 50 migraciones del repositorio, incluidas CM-1, CM-3 y CAL-1A con sus dos correcciones incrementales, y se cargaron únicamente fixtures ficticias de `.local/priteca-e2e/seed-fixtures.sql`.
- `phase_cal1a_labor_calendars.sql` terminó con código 0 y `phase_cal1a_labor_calendars: OK`. Pasaron asimismo CM-1, CM-3 (estimaciones y fuentes), 1C security/ACL, 1D general/negativas/roles, 1E archive/restore, 2A/2B/2C, 2E informes, 2F, 2G y 3A.1: 19 suites SQL PASS. `phase2e_report_e2e_seed.sql` es preparación y terminó con código 0.
- Se corrigieron únicamente fixtures: ACL 1C se ejecuta después de su preparación de seguridad y 2E limpia también la jornada ficticia `2e...0009`, evitando contaminación del día anulado. No se modificaron RLS, RPC ni datos protegidos.
- La concurrencia real detectó que la primera versión de `update_labor_calendar` comprobaba la revisión antes del `UPDATE` sin incluirla en la condición atómica. La migración incremental `20261127154000_phase_cal1a_update_revision_fix.sql` añadió `where id = p_id and revision = p_expected_revision`; dos conexiones independientes dejaron una sola actualización (`CAL A|2|2`) y la segunda recibió `40001`. La suite CAL-1A se repitió después con código 0.
- Unitarias: 223/223; lint, build y `git diff --check`: código 0. El build mantiene solo un aviso no bloqueante de chunk grande.

### Evidencia de ejecución

La migración principal se aplicó con `psql -X -v ON_ERROR_STOP=1` sobre una copia E2E sin red ni puertos. Dos defectos iniciales de triggers que accedían a columnas inexistentes en registros genéricos se corrigieron mediante las migraciones incrementales `20261127152000_phase_cal1a_audit_trigger_fix.sql` y `20261127153000_phase_cal1a_reassignment_trigger_fix.sql`. La suite `supabase/tests/phase_cal1a_labor_calendars.sql` terminó con código 0 y rollback de fixtures.

Regresiones SQL PASS: 1D general, negativas y roles; 2A, 2B, 2C, 2G y 3A.1. CM-1 y CM-3 quedaron NO EJECUTADAS/ BLOQUEADAS en esta copia porque no contiene `prepare_monthly_control` ni `monthly_control_adjustments`; no se alteró esa línea base para forzar un resultado.
### Cierre integrado de CAL-1A (27-11-2026)

La composición `priteca-cal1a-complete` incorporó frontend y Playwright a la red interna sin publicar puertos. Las fixtures se reiniciaron por archivo y se ejecutaron **62/62 pruebas Playwright PASS**. La única corrección fue actualizar la expectativa documental para que un documento archivado no sea visible ni descargable para el empleado.

La API real confirmó owner/admin autorizado, employee denegado (403) y aislamiento. La concurrencia devolvió SQLSTATE `40001` en la segunda escritura; PostgREST lo expone como HTTP 500 con el código SQL en el cuerpo, que el cliente trata como conflicto. No se relajaron RLS, permisos ni auditoría.

Controles: 223/223 unitarias, lint, build, bundle local-only y `git diff --check` PASS. La validación de navegador no inicia CAL-1B.

**Estado CAL-1A: VALIDADA EN E2E LOCAL PRIVADO.**
### CAL-1B — contrato HTTP y límites (27-11-2026)

Se implementó la corrección incremental `20261127160000_phase_cal1b_calendar_conflict_http.sql`. `update_labor_calendar` mantiene SQLSTATE `40001` para SQL directo y devuelve `PT409`/HTTP 409 únicamente cuando PostgREST establece una ruta no vacía. La prueba aislada verifica auditoría única, revisión optimista y ausencia de sobrescritura. El modelo/RLS/capacidades/auditoría de CAL-1A se reutiliza sin duplicar tablas.

No se incorporan vacaciones, ausencias, festivos, resolución de planificación ni avisos: siguen asignados a CAL-1C–CAL-1F y pendientes de validación funcional/laboral/jurídica.

**CAL-1B: IMPLEMENTACIÓN TÉCNICA PARCIAL VALIDADA EN E2E LOCAL.**
### CAL-1C — resolución de planificación efectiva (27-11-2026)

Se añadió `public.get_effective_labor_calendar(uuid, date)` como contrato de lectura `SECURITY INVOKER`. Devuelve una regla explicable por fecha o `unknown_planning`, conserva la zona IANA, devuelve todos los segmentos de turnos partidos, respeta excepciones individuales y marca `ends_next_day` para medianoche. No interpreta un día sin fichaje como ausencia, no modifica jornadas y no calcula remuneración.

La migración `20261127170000_phase_cal1c_effective_calendar.sql` califica además las subconsultas de las políticas de lectura de calendarios y reglas para que un empleado pueda leer su propia asignación sin obtener datos de otra organización. La prueba `phase_cal1c_effective_calendar.sql` pasa con owner y employee ficticios.

**CAL-1C: IMPLEMENTACIÓN TÉCNICA VALIDADA EN E2E LOCAL; pendiente de aprobación funcional/laboral/jurídica.** Vacaciones, ausencias, festivos poblados y avisos siguen fuera de alcance.
### Cierre CAL-1C y CAL-1D (27-11-2026)

CAL-1C se verificó por SQL, PostgREST y Playwright. La autorización se comprueba dentro de la RPC: un empleado solo obtiene su propia planificación; UUID ajeno, otra organización y anon reciben rechazo controlado. `unknown_planning` no se transforma en ausencia, día libre ni horas pagaderas.

CAL-1D añade solicitudes neutrales de ausencia/vacaciones, sin catálogo universal ni saldos automáticos. Las solicitudes son fechas locales inclusivas con zona IANA, motivo, estado, actor, revisión y auditoría append-only. Se permiten crear, cancelar y resolver mediante RPC; la resolución no altera `work_sessions` ni consume saldo. Employee, owner/admin laboral y otra organización quedan separados por RLS.

**CAL-1C: BACKEND APROBADO EN E2E LOCAL.** **CAL-1D: IMPLEMENTACIÓN TÉCNICA PARCIAL VALIDADA EN E2E LOCAL; pendiente validación laboral/jurídica.**

### CAL-1D — cierre técnico y seguridad (27-11-2026)

La migración `20261127180000_phase_cal1d_absence_requests.sql` quedó validada en E2E privado. El modelo neutral incluye tipos de ausencia, solicitudes con fechas civiles y zona IANA, estados `pending/approved/rejected/cancelled`, revisión optimista y auditoría append-only. Las solicitudes no consumen saldos ni modifican jornadas.

La matriz HTTP (owner, admin sin capacidad laboral, employee, organización ajena, anon y sesión inválida) comprobó creación/lectura/resolución/cancelación, no autoaprobación, aislamiento, UPDATE directo denegado y una única transición concurrente. La corrección RLS permite al empleado leer únicamente su propio trabajador y el catálogo de su organización, sin exponer otras fichas.

`create_absence_request` es SECURITY INVOKER; resolución y cancelación usan SECURITY DEFINER restringido por necesidad de mantener UPDATE directo revocado. Todas las funciones fijan `search_path`; anon no tiene EXECUTE. El trigger de auditoría no es invocable por roles de aplicación.

El launcher de regresión reinicializa fixtures por archivo. Dos ciclos Playwright aislados terminaron 62/62 PASS cada uno; la ejecución integrada sin reset queda documentada como contaminación histórica, no como resultado válido. CAL-1A–1D, CM-1/CM-3 y regresiones relevantes pasaron; unitarias 223/223, lint, build y diff check pasaron.

**CAL-1D: BACKEND APROBADO EN E2E LOCAL PRIVADO.** Pendientes únicamente decisiones laborales/jurídicas sobre catálogo, devengo, saldos, justificantes, aprobadores y retención; CAL-1E/F no iniciadas.

### CAL-1D.1 — contrato HTTP y consistencia de migraciones (27-11-2026)

La migración incremental `20261127183000_phase_cal1d_absence_conflict_http.sql` mantiene `40001` para SQL directo y mapea exclusivamente el conflicto de revisión a `PT409`/HTTP 409 en PostgREST, con `details.code=40001`. La matriz verificó creación, resolución, cancelación, autoaprobación, organizaciones, capacidades, anon, UPDATE directo y dos resoluciones simultáneas (`200/409`).

La copia E2E actual y una instancia nueva producen las mismas definiciones cuando se dispone del esquema Storage oficial. Sin embargo, la instancia nueva creada con la composición base no alcanza las migraciones de aplicación: falla en `20260719190000_release_1_business_data.sql` por ausencia de `storage.buckets`. No se simuló Storage ni se modificaron migraciones históricas.

**CAL-1D.1: PARCIALMENTE VERIFICADA.** El contrato HTTP, RLS, auditoría y regresiones pasan; queda bloqueada la aprobación formal hasta disponer del bootstrap oficial Storage para reconstrucción limpia. La validación laboral/jurídica de CAL-1D continúa separada y pendiente.
### CAL-1D.2 — Resultado de reconstrucción oficial

La instancia desechable `priteca-cal1d-official` se levantó sin puertos
publicados y con red `internal`. Storage oficial creó sus esquemas y aplicó 80
migraciones; se aplicaron las 55 migraciones PRITECA en orden hasta
`20261127183000_phase_cal1d_absence_conflict_http.sql`. SQL CAL-1A–1D/CM y la
matriz HTTP CAL-1D.1 pasaron; `resolve_absence_request` y
`cancel_absence_request` mantienen huellas idénticas entre la copia previa y la
reconstrucción (incluidos propietario, `SECURITY DEFINER`, `search_path`, RLS y
grants).

Bloqueo restante: el bootstrap oficial de esta revisión deja desalineadas las
contraseñas SCRAM de los roles técnicos cuando `roles.sql` se ejecuta con el rol
`postgres`; fue necesario ejecutarlo con `supabase_admin` en el volumen nuevo
para que Auth, REST y Storage arrancaran. Además, la suite Playwright completa
no es todavía independiente en una sola ejecución: la prueba documental de
archivo contamina posteriormente fichajes. La regresión de trabajadores aislada
pasó 25/25 y los controles unitarios/lint/build/diff pasaron.

Estado: **CAL-1D.2 PARCIALMENTE VERIFICADA**. No se declara cierre definitivo
hasta disponer de un bootstrap oficial reproducible y fixtures Playwright
aisladas por suite.

### CAL-1D.3 — cierre de reconstrucción limpia (27-11-2026)

La composición `priteca-cal1d3` automatiza el ajuste de roles técnicos mediante
`bootstrap-roles` ejecutado como `supabase_admin`; Auth, PostgREST y Storage
arrancan sanos sin intervención manual. La red es interna y no publica puertos;
los volúmenes CAL-1D.2 y los entornos `offline`/`rebuild4` permanecen intactos.

La revisión oficial usada registra 80 migraciones Storage (no 81); el número
distinto de documentación anterior corresponde a otra revisión y no se forzó
con migraciones ficticias. Se aplicaron 55 migraciones PRITECA en orden.

El launcher `scripts/run-cal1d3-suite.ps1` prepara cuatro seeds antes de cada
archivo y la fixture `tests/e2e/fixtures/phase-cal1d3-period.sql` limpia solo
el documento sintético creado por la prueba documental. Tras corregir el
selector para localizar la tarjeta por su título, se obtuvieron dos ciclos
completos de 62/62 Playwright PASS (124/124). SQL CAL-1A–1D, CM-1/CM-3 y
regresiones de seguridad (14/14), matriz HTTP `200/409 PT409`, unitarias
223/223, lint, build, bundle local-only y diff check pasaron con código 0.

**CAL-1D.3: APROBADA EN E2E LOCAL PRIVADO.** La validación laboral y jurídica
de las reglas de ausencias sigue pendiente y CAL-1E/F no se inicia.

### CAL-1E — detección controlada (27-11-2026)

CAL-1E se implementó exclusivamente como comparación de lectura entre la regla
efectiva de CAL-1C, jornadas reales y solicitudes CAL-1D. La RPC
`detect_labor_calendar_exceptions` devuelve estados explicables y conserva la
diferencia entre `no_punch` y `unknown_planning`; una solicitud pendiente no
altera horas registradas ni computables. No hay avisos automáticos, descuentos,
nóminas ni escrituras sobre `work_sessions`.

La migración es `20261127190000_phase_cal1e_controlled_detection.sql` y la
prueba `supabase/tests/phase_cal1e_controlled_detection.sql`. Usa invoker,
RLS existente, zona IANA de la asignación y permisos `authenticated`; anon,
empleados sobre otra organización y sesiones no autorizadas quedan rechazados.

Resultado en la distribución oficial CAL-1D.3: SQL **15/15 PASS**, HTTP
**200/409 PT409 PASS**, Playwright **62/62 PASS**, unitarias **223/223**,
lint/build/bundle local-only/diff check PASS. El fallo inicial de login fue de
configuración del bundle E2E (clave genérica), se corrigió reconstruyendo con la
clave pública ficticia oficial y se repitió la suite.

**CAL-1E: APROBADA EN E2E LOCAL.** La validación laboral y jurídica permanece
separada; CAL-1F no se inicia.

### CAL-1F — auditoría de fin de jornada (27-11-2026)

`20261127193000_phase_cal1f_detection_cutoff.sql` evita emitir `no_punch` para
turnos futuros o todavía en curso y calcula el fin del último segmento con la
zona IANA y `ends_next_day`. El contrato sigue siendo de solo lectura y no
activa avisos, descuentos ni modificaciones de `work_sessions`.

La prueba ampliada valida jornada futura, turno partido, planificación
desconocida, solicitud pendiente, aislamiento entre organizaciones y ausencia
de escrituras. Resultado aislado: PASS. Convenios, festivos, aprobadores,
saldos, retención y canal de avisos siguen pendientes de validación laboral y
jurídica; no se implementan scheduler, correo ni UI de avisos.

**CAL-1F: PARCIALMENTE VERIFICADA EN E2E LOCAL.**

### CAL-1F.1 — contrato de acceso histórico (27-11-2026)

La lectura de la ficha propia del empleado es intencionada y está protegida
por RLS; la suite 2B se actualizó para comprobar ficha propia y ausencia de
filas ajenas. La consulta administrativa de jornadas se corrigió con
`20261127194000_phase_cal1f_admin_listing_guard.sql` para exigir una membresía
owner/admin antes de devolver cualquier fila.

Las 24 suites SQL, la matriz HTTP, las pruebas unitarias, lint, build y diff
check pasan. No se añadieron avisos, correo ni scheduler. **CAL-1F queda
aprobada técnicamente en E2E local**, manteniéndose separada la validación
laboral y jurídica del calendario completo.

### CAL-1F.2 — cierre integrado (27-11-2026)

La composición CAL-1D.3 descubrió y ejecutó **62/62 pruebas Playwright PASS
(código 0) en 10 archivos** con el bundle local-only reconstruido
correctamente. `test-results/.last-run.json` conserva el estado `passed` sin
fallos. La evidencia estructurada queda en
`evidence/phase1e-e2e/cal1f2-final-20261127.json`. El listado
administrativo mantiene la barrera owner/admin laboral y la lectura personal
del empleado sigue limitada por RLS. SQL 24/24, HTTP 17/17, unitarias 223/223,
lint, build y diff check pasan.

El diseño de la siguiente fase de alertas se documenta en
`docs/PRITECA-CAL-2-ALERTAS-PERSONAL.md`. No se implementan notificaciones ni
envíos. **CAL-1F: APROBADA TÉCNICAMENTE EN E2E LOCAL**; la validación laboral y
jurídica global de CAL-1 continúa pendiente.
\n