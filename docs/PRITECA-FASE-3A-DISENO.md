# PRITECA Gestión — Fase 3A: diseño de expediente laboral y documentación sensible

Estado: **3A.1 IMPLEMENTADA PARCIALMENTE EN E2E LOCAL**. El diseño aprobado para la base de datos se materializa en `20261125150000_phase_3a1_employment_documents.sql`; Storage HTTP/URLs firmadas y decisiones legales de conservación siguen pendientes.

## 1. Alcance comprobado

El repositorio ya dispone de `workers`, `worker_audit_log`, `worker_identity_audit_log`, `work_sessions`, `work_session_audit_log`, solicitudes de corrección, `admin_time_report` y Storage privado para los recursos de empresa. Los informes distinguen jornadas registradas, abiertas, anuladas y correcciones auditadas; no calculan nóminas, pausas, horas extra ni horas computables legales.

3A añade el expediente laboral y el metadato de documentos sin duplicar trabajadores, jornadas, auditorías ni informes existentes. La migración se ha aplicado solo en el E2E privado; no existe aplicación remota.

## 2. Modelo propuesto (sin implementar)

### `worker_employment_records`

Un registro versionado por trabajador y periodo de vigencia: `worker_id`, `organization_id`, tipo de contrato, porcentaje/jornada pactada, fecha de alta, fecha de baja opcional, convenio, categoría profesional, vigencia, actor y motivo. No contiene importes salariales ni interpreta convenios. La organización se deriva de la ficha y se valida en base de datos.

### `worker_documents`

Metadatos, no contenido binario: `worker_id`, `organization_id`, categoría (`contract`, `certificate`, `payslip`), periodo de referencia, nombre mostrado, MIME permitido, tamaño, hash, ruta privada, estado, fecha de carga, actor y revisión. La ruta la genera el servidor; el cliente nunca elige una ruta de otra organización.

### `worker_document_audit_log`

Append-only para carga, consulta autorizada, descarga, sustitución lógica, archivo y eliminación lógica: actor, trabajador, organización, documento, operación, motivo, timestamp y referencia técnica. No se registran contenidos ni URLs firmadas.

### Periodos de nómina (fase posterior)

`payroll_periods` y una relación de cierre/snapshot se diseñarán después de decidir calendario, responsable, bloqueo del periodo y tratamiento de correcciones. No se reutilizará `admin_time_report` como nómina ni se modificarán sus horas registradas.

## 3. Permisos propuestos

| Documento/acción | Owner | Admin autorizado | Employee | Anon/otra organización |
| --- | --- | --- | --- | --- |
| Metadatos de contrato | Gestionar su organización | Gestionar si la política lo autoriza | Solo sus propios metadatos mínimos publicados | Denegado |
| Contrato/certificado privado | Leer, cargar, archivar con motivo | Leer/cargar según permiso laboral explícito | Solo sus documentos autorizados | Denegado |
| Nómina | Acceso explícito de nóminas pendiente de decidir | No por defecto; requiere capacidad separada | Solo su propia nómina publicada | Denegado |
| URL/descarga | URL firmada corta emitida tras autorización | Igual, nunca URL pública | Solo propio documento autorizado | Denegado |
| Auditoría documental | Lectura de su organización, sin DML | Lectura autorizada, sin DML | Solo eventos propios que el contrato permita | Denegado |

La matriz final debe decidir si admin puede leer nóminas, quién cierra periodos y si owner conserva acceso total. No se resolverá por `user_metadata`, parámetros de React ni una clave privilegiada en el navegador.

## 4. Storage y auditoría

Se propone un bucket privado separado de `company-assets`, por ejemplo `labor-documents`, con objetos bajo `organization_id/worker_id/category/period/random-id`. No se usarán URLs públicas. Una RPC/Edge Function futura validará `auth.uid()`, membresía activa, rol/capacidad, trabajador y documento antes de emitir una URL firmada de corta duración. La descarga no aceptará una ruta arbitraria como autoridad.

Los documentos no se guardarán en Git, backups de logs de aplicación, `localStorage`, errores de consola ni respuestas de depuración. La retención, archivo y eliminación física quedan pendientes de asesoramiento laboral/privacidad y de la política de la empresa.

## 5. Relación con nóminas

El origen horario seguirá siendo `work_sessions` y sus correcciones aprobadas. Para un periodo futuro se deberá mostrar separadamente:

- tiempo efectivamente registrado y sus tramos;
- jornada contractual vigente;
- ausencias/correcciones y estado de revisión;
- incidencias pendientes que impiden cerrar el periodo;
- conceptos salariales, todavía no configurados.

No se calcularán salario, Seguridad Social, IRPF, horas extraordinarias ni descuentos. Sage 200 se trata como posible integración futura; no se asume API, formato ni licencia disponibles.

## 6. Subfases propuestas

1. **3A.1 — decisiones legales y funcionales:** categorías, responsables, retención, eliminación, permisos de nómina y cierre de periodo.
2. **3A.2 — esquema y RLS:** expediente versionado, metadatos documentales, auditoría append-only y pruebas por organización/rol.
3. **3A.3 — Storage privado:** bucket separado, nombres generados, límites MIME/tamaño, URLs firmadas y pruebas de no acceso cruzado.
4. **3A.4 — integración de informes:** snapshot de periodo que referencia horas y correcciones, sin recalcular ni alterar jornadas.
5. **3A.5 — UI:** expediente, documentos autorizados y revisión administrativa; solo después de aprobar 3A.1–3A.4.

## 7. Dependencias y decisiones bloqueantes

- Política legal de conservación y supresión.
- Roles que pueden leer nóminas y justificantes sensibles.
- Categorías documentales y límites de tamaño/formato.
- Firma y cierre de periodos, correcciones posteriores y reapertura.
- Calendario laboral/convenio y definición de horas computables.
- Requisitos reales de cualquier exportación o futura integración Sage 200.

Hasta resolverlas, la fase 3A permanece en diseño y no deben aplicarse migraciones nuevas.

### Validación de línea base oficial Storage (25-11-2026)

La distribución oficial self-hosted/v0.8.4 se levantó en un proyecto desechable aislado, con 80 migraciones Storage, RLS y propietarios técnicos correctos. Bucket privado, subida, descarga, reinicio y persistencia se verificaron con datos ficticios. Las 40 migraciones PRITECA y la suite SQL 3A.1 se aplicaron sobre esa base con código 0. El frontend/runner no forma parte de esta distribución y no se conectó a otra red; por tanto URLs firmadas desde la aplicación y E2E documental siguen pendientes. La fase 3A.1 permanece parcialmente verificada.

## 8. Estado 3A.1 y Storage E2E

La migración `20261125150000_phase_3a1_employment_documents.sql` y su suite SQL están verificadas en la base E2E. La imagen oficial local `storage-api:v1.90.1` se añadió a la composición junto con Kong y un volumen independiente, pero no alcanza estado operativo: las migraciones oficiales encuentran que el esquema Storage existente pertenece a `supabase_admin` y requieren propiedad del conjunto interno (`storage.buckets` y funciones como `foldername`), además de una configuración compatible de RLS para `storage.migrations`.

No se desactivó RLS, no se habilitó BYPASSRLS ni se transfirió masivamente la propiedad de funciones. La composición quedó detenida y los volúmenes se conservaron. Subida, descarga, URLs firmadas y auditoría HTTP permanecen sin verificar; la fase sigue **PARCIALMENTE VERIFICADA**.

El diagnóstico confirmó que el volumen actual fue inicializado con propietarios `supabase_admin`, mientras Storage v1.90.1 espera controlar sus objetos internos con el rol técnico oficial. Una reconstrucción desechable separada tampoco alcanzó un historial oficial completo mediante el script actual; no se usó para declarar pruebas. La documentación oficial de Supabase exige `ANON_KEY`, `SERVICE_KEY`, `PGRST_JWT_SECRET`, `DATABASE_URL` y `POSTGREST_URL` para Storage autocontenido; la `SERVICE_KEY` permanece confinada al servicio y nunca al frontend.

### Políticas Storage documentales verificadas (25-11-2026)

La migración incremental `20261125153000_phase_3a1_storage_document_policies.sql` crea `labor-documents` privado y políticas RLS para subida, descarga y firma según organización, capacidades y trabajador propietario. La suite HTTP dentro del runner privado cubre owner, admin laboral, admin de nóminas, employee, otra organización, duplicados, rutas manipuladas y revocación. La interfaz React de expediente y su E2E visual siguen pendientes.

### Separación formal 3A.1 / 3A.2 (25-11-2026)

3A.1 queda aprobada en E2E local tras verificar también la caducidad efectiva de una URL firmada de un segundo (`200` antes, `400` después), GoTrue real y RLS. Una URL emitida conserva validez hasta su expiración aunque se revoque posteriormente la capacidad.

La interfaz pertenece a 3A.2. Su primera implementación reutiliza `worker_documents` y Storage privado mediante `src/services/supabase/documentService.js` y `src/pages/Documents.jsx`, con vistas administrativas y “Mis documentos” para empleados. La aprobación de 3A.2 requiere validación Playwright visual.

La validación Playwright finalizó con 3/3 PASS en la red privada oficial, incluyendo persistencia, publicación, archivo lógico, permisos del empleado, validación de tamaño/tipo y capturas a 360, 375, 390, 430 y 1440 px. La política de actualización se corrigió mediante `20261125154500_phase_3a2_document_update_policy_fix.sql` para impedir cambios de organización al archivar/publicar. **3A.2 queda aprobada en E2E local.**

La regresión 2F/2H no se considera ejecutable sobre esta línea base porque sus 10 pruebas fallaron antes de los casos, durante el login/fixture de jornadas; la evidencia 16/16 de esas fases permanece asociada a su composición dedicada.

## 9. Preparación de gestión de nóminas — diseño pendiente de aprobación

La hoja de ruta no define una fase 3B separada. El siguiente bloque formal es la continuación de **3A**, dedicada a periodos salariales y a la preparación de nóminas. Esta sección es únicamente diseño: no crea tablas, RPC, cálculos ni pantallas.

### 9.1 Inventario actual y límites

| Necesidad | Estado actual | Tratamiento propuesto |
| --- | --- | --- |
| Trabajador y organización | `workers`, membresías y RLS existentes | Referencia obligatoria; nunca copiar autoridad desde React |
| Contrato/jornada vigente | `worker_employment_records`: tipo, horas, convenio, categoría, alta/baja y vigencia versionada | Seleccionar la versión vigente al inicio del periodo; conservar snapshot al preparar |
| Horas registradas | `work_sessions`, auditoría y correcciones 2F aprobadas | Lectura de sesiones aprobadas; no modificar ni recalcular jornadas |
| Incidencias/correcciones | Solicitudes 2F y estados auditados | Bloquear cierre si quedan pendientes, salvo decisión explícita y auditada |
| Ausencias/vacaciones | No existe aún un módulo persistente aprobado | Dependencia bloqueante; no inferir ausencias desde días sin fichaje |
| Documentos salariales | `worker_documents` categoría `payslip`, Storage privado y capacidades separadas | Asociar recibos publicados al periodo; sin URLs públicas |
| Conceptos e importes | No existen | Requieren reglas laborales, tablas de conceptos y origen autorizado |

### 9.2 Modelo versionado propuesto

No se aplicará hasta aprobar las reglas legales y funcionales.

1. `payroll_periods`: organización, año/mes, zona horaria, fechas inclusivas, estado (`draft`, `review`, `approved`, `closed`, `reopened`), actor y motivos. Restricción única por organización/año/mes y control de revisión.
2. `payroll_worker_snapshots`: periodo, trabajador, `worker_employment_record_id`, jornada contractual, convenio/categoría, fechas de alta/baja y versión del snapshot. Es inmutable tras aprobación; una reapertura crea una revisión explícita.
3. `payroll_time_inputs`: referencia a sesiones y correcciones aprobadas, minutos/instantes observados y origen. No sustituye `work_sessions` ni convierte automáticamente tiempo registrado en tiempo computable legal.
4. `payroll_absence_inputs`: referencia futura a ausencias/vacaciones/incapacidad con estado verificado, sin almacenar diagnósticos en el módulo salarial.
5. `payroll_concepts` y `payroll_lines`: concepto versionado, base, deducción/cotización/retención, importe y origen. No se rellenan fórmulas ni importes hasta validar convenio, contrato y reglas fiscales.
6. `payroll_period_audit_log`: actor, transición, revisión, motivo y resumen de cambios; append-only.
7. `worker_documents` se reutiliza para recibos: `category='payslip'`, periodo, hash, ruta privada y estado. No se duplica el binario ni se registra la URL firmada.

### 9.3 Estados y controles

- **Borrador:** preparación administrativa; no visible al trabajador.
- **En revisión:** exige resolver o justificar incidencias pendientes.
- **Aprobada:** snapshot y líneas congeladas; requiere capacidad salarial.
- **Cerrada:** no admite cambios ordinarios; una reapertura debe registrar motivo y nueva revisión.
- **Reabierta:** vuelve a revisión sin borrar el cierre anterior.

Cada transición debe comprobar organización, capacidad, revisión esperada y actor de `auth.uid()`. La concurrencia debe producir conflicto `40001`, nunca sobrescritura silenciosa. No se permitirá DML directo a líneas, snapshots ni auditoría desde cuentas de aplicación.

### 9.4 Matriz preliminar de permisos

| Operación | Owner | Admin `payroll_documents_read` | Admin `payroll_documents_manage` | Admin laboral sin capacidad salarial | Employee | Anon/otra organización |
| --- | --- | --- | --- | --- | --- | --- |
| Preparar periodo y snapshot | Sí, su organización | No por defecto | Sí, si se aprueba capacidad de preparación | No | No | Denegado |
| Ver importes y deducciones | Supervisión según decisión pendiente | Lectura si se concede explícitamente | Sí, su organización | No | Solo su recibo publicado | Denegado |
| Aprobar/cerrar/reabrir | Sí, con circuito de doble control pendiente | No | Responsable designado, nunca autoaprobación | No | No | Denegado |
| Subir/archivar recibo | Sí | No | Sí | No | No | Denegado |
| Consultar recibo publicado propio | Sí | Sí según capacidad | Sí | No | Sí, solo el propio | Denegado |
| Auditoría | Lectura autorizada | Lectura mínima autorizada | Lectura autorizada | No | Solo eventos propios si se decide | Denegado |

La capacidad no se derivará automáticamente del rol `admin`; seguirá almacenada en `organization_member_capabilities` y protegida por RLS. Quedan por decidir owner, responsable de cierre, doble aprobación y acceso del empleado a conceptos desglosados.

### 9.5 Datos laborales todavía necesarios

Antes de cualquier fórmula deben confirmarse: convenio y vigencia, grupo/categoría, jornada y distribución, salario base, pagas extra, complementos, variables, incapacidad temporal, vacaciones/ausencias, bases de cotización, retenciones IRPF, redondeos, prorrateos, atrasos y reglas de reapertura. No se inventarán importes ni se harán descuentos automáticos.

### 9.6 Sage 200: investigación preliminar y preguntas abiertas

La documentación pública de Sage describe cálculo de nóminas, variables, IT, ausencias, pagas y trazabilidad, pero no acredita una API contratada para este proyecto. La documentación de soporte menciona importación/exportación contable en MDB/XML/TXT según módulo y configuración. Antes de integrar hay que confirmar con el proveedor: producto/edición exacta, licencia del módulo laboral, formato de importación disponible, catálogo de códigos, identificador de empresa/empleado, codificación decimal/fechas, tratamiento de duplicados, sandbox, soporte de API, trazabilidad de importaciones y procedimiento de reversión. Hasta entonces solo se recomienda una exportación controlada y revisable; no se implementará un conector.

### 9.7 Subfases propuestas

1. **3A-P0 — decisiones legales:** convenio, retención, acceso salarial, cierre/reapertura y conservación.
2. **3A-P1 — contratos y calendarios:** completar fuentes de jornada, ausencias y vacaciones versionadas.
3. **3A-P2 — periodos y snapshots:** tablas, RLS, revisión optimista y auditoría append-only, sin importes calculados.
4. **3A-P3 — conceptos y revisión:** catálogo validado, importes introducidos por fuente autorizada y doble control.
5. **3A-P4 — documentos y portal:** recibos privados asociados a periodos, publicación individual y pruebas E2E.
6. **3A-P5 — exportación Sage 200:** solo tras confirmar formato/licencia y con ensayo offline reversible.

**Estado:** diseño de nóminas pendiente de aprobación; no se han aplicado migraciones ni se han creado datos salariales.

## 10. Control mensual y previsión salarial — diseño pendiente de aprobación

PRITECA no será un programa de nóminas. Este bloque propone un control mensual interno y una estimación transparente, dejando el cálculo oficial, cotizaciones, retenciones e IRPF a una plataforma especializada.

### 10.1 Resumen mensual

El panel recibirá trabajador, organización y periodo `Europe/Madrid`, y mostrará separadamente:

- días con actividad y jornadas/tramos registrados;
- jornada pactada solo cuando exista un `worker_employment_records` vigente y datos suficientes;
- días sin fichaje como **Sin registro / requiere revisión**, nunca como ausencia injustificada;
- horas y duración efectivamente registradas;
- jornadas abiertas, incompletas, anuladas y correcciones aprobadas;
- ausencias únicamente cuando exista un registro aprobado del futuro módulo de ausencias;
- incidencias y solicitudes pendientes que impiden revisar el periodo;
- observaciones administrativas y estado del borrador.

El resumen será de solo lectura respecto a `work_sessions`; una corrección se tramita por el flujo 2F existente.

### 10.2 Estimación, sin nómina

La estimación solo se mostrará si existe una fuente contractual autorizada y suficiente:

1. salario mensual bruto de referencia, si se aprueba almacenar ese dato en el expediente;
2. o tarifa por hora/día con unidad, vigencia y origen explícitos;
3. periodo contractual aplicable;
4. conceptos adicionales introducidos manualmente por una persona con capacidad salarial, cada uno con importe decimal exacto, motivo y autor;
5. ajustes pendientes de revisión.

La UI distinguirá con etiquetas y colores **Registrado**, **Contractual**, **Manual** y **Estimado**. Si falta cualquier dato necesario, mostrará **Estimación no disponible**. No habrá salario neto, IRPF, cotizaciones, prestaciones, horas extra legales, descuentos automáticos ni clasificación salarial de ausencias.

### 10.3 Borrador mensual

Flujo propuesto: seleccionar trabajador/mes → revisar resumen → revisar incidencias → añadir observaciones → añadir ajustes autorizados → guardar borrador → marcar revisado → exportar. Las exportaciones CSV/PDF reutilizarán los generadores existentes y llevarán una cabecera visible: **BORRADOR INTERNO — NO ES UNA NÓMINA**.

El borrador conservará autor, timestamps, revisión y cambios; nunca escribirá en fichajes ni aprobará correcciones. El PDF/CSV incluirá origen de cada cifra, periodo, zona horaria y avisos de datos faltantes.

### 10.4 Seguridad y auditoría

- Owner: supervisión de su organización y acceso salarial según decisión aprobada.
- Admin con capacidad salarial: lectura y preparación de estimaciones de su organización.
- Admin laboral sin capacidad salarial: jornadas e incidencias permitidas, sin importes ni ajustes salariales.
- Employee: sin panel administrativo ni borradores; solo sus recibos publicados cuando corresponda.
- Anon y otras organizaciones: denegados.

Las capacidades seguirán en PostgreSQL (`organization_member_capabilities`), con RLS, funciones invocadoras y auditoría append-only. Los ajustes manuales, cambios de estado y exportaciones sensibles tendrán actor, motivo y revisión. No se usarán claves privilegiadas en React.

### 10.5 Datos contractuales requeridos

Para habilitar una estimación se deben validar: trabajador/organización, contrato y vigencia, jornada y distribución, convenio/categoría, salario bruto o tarifa y unidad, pagas/complementos aplicables, y fuente del dato. Vacaciones, ausencias, IT y correcciones deben llegar con estado aprobado; un día sin fichaje no basta.

### 10.6 Subfases propuestas

1. **CM-0 — decisión funcional/legal:** fuentes permitidas, acceso salarial, conservación, doble revisión y texto obligatorio de borrador.
2. **CM-1 — modelo seguro:** periodo, resumen/snapshot, ajustes manuales, revisiones optimistas, RLS y auditoría; sin modificar fichajes.
3. **CM-2 — resumen mensual:** reutilizar `admin_time_report`, expedientes, correcciones y futuras ausencias, con estados y datos faltantes.
4. **CM-3 — estimación:** solo salario/tarifa configurados, decimal exacto, sin fórmulas legales ni descuentos automáticos.
5. **CM-4 — interfaz Mobile First:** selector de mes/trabajador, calendario, incidencias, observaciones, revisión y exportación marcada como borrador.
6. **CM-5 — E2E y exportación:** aislamiento, capacidades, decimales, contratos parciales, meses vacíos, correcciones y CSV/PDF.

### 10.7 Criterios de aceptación previstos

Se probarán jornadas completas/incompletas, contratos que comienzan o terminan durante el mes, meses sin actividad, correcciones aprobadas y pendientes, ausencia de datos salariales, ajustes manuales, importes decimales exactos, aislamiento entre organizaciones, permisos salariales, auditoría, exportaciones rotuladas y ausencia de cambios en `work_sessions`.

**Estado esperado: DISEÑO DE CONTROL MENSUAL PENDIENTE DE APROBACIÓN.** No se han aplicado migraciones ni se ha creado una interfaz o cálculo salarial.

### 10.8 Implementación CM-1 (25-11-2026)

El diseño de backend fue aprobado para CM-1 y se implementó en la migración `20261125170000_phase_cm1_monthly_control_backend.sql`. Las tablas, contratos agregados, estados, revisiones optimistas, RLS, capacidades salariales y auditoría descritos arriba están verificados en la instancia E2E local oficial. No se implementan todavía interfaz React, exportaciones ni cálculos salariales; esas piezas quedan para CM-2 a CM-5.

**Estado actual: CM-1 APROBADA EN E2E LOCAL.** La aprobación no autoriza nóminas oficiales, despliegue remoto ni cambios en presupuestos, fichajes u organizaciones reales.

### CM-3 — previsión salarial orientativa implementada (26-11-2026)

La migración `20261126113000_phase_cm3_salary_estimates.sql` añade únicamente referencias salariales versionadas y auditadas. Cada referencia tiene modalidad mensual/diaria/horaria, importe bruto EUR, vigencia y versión; una restricción de exclusión impide solapamientos por trabajador. No se sobrescriben contratos históricos.

`get_monthly_control_estimate` exige owner o capacidad salarial y devuelve un contrato separado por origen. Solo calcula una referencia mensual que cubra el periodo completo, más ajustes explícitamente participantes; las tarifas diarias/horarias requieren una clasificación de días u horas retribuibles que todavía no existe y se muestran como `Estimación no disponible — requiere revisión`. Los importes usan `numeric(12,2)`/`numeric(14,2)` y redondeo explícito. Los ajustes informativos quedan fuera del total.

La interfaz del drawer de Control mensual consulta esta RPC bajo demanda, oculta importes a perfiles sin capacidad y muestra siempre **BORRADOR INTERNO — NO ES UNA NÓMINA**. No se implementan salario neto, IRPF, cotizaciones, prestaciones, descuentos automáticos, exportación ni integración Sage 200.

La suite SQL CM-3 pasó en E2E local. La aprobación formal queda pendiente de Playwright CM-3, regresión integrada posterior a la migración y pruebas de concurrencia específicas sobre referencias/ajustes.

La validación incremental del 26-11-2026 añadió una prueba Playwright 1/1 del drawer con referencia mensual ficticia, una regresión integrada 51/51 y la regresión aislada de trabajadores 25/25. Continúan pendientes, antes de aprobar CM-3, los casos de cambio de importe/vigencia dentro del periodo, concurrencia específica y la revisión visual completa.

La corrección incremental `20261126120000_phase_cm3_contract_and_adjustment_revision.sql` exige cobertura completa del contrato y la referencia salarial durante el periodo, sin prorrateo implícito, y protege los ajustes con revisión esperada. La suite SQL y la regresión E2E pasan; la fase sigue parcialmente verificada porque no se han ejecutado todavía jornadas/incidencias pendientes, concurrencia independiente específica, borrador revisado obsoleto ni la matriz visual móvil completa.

La migración `20261126130000_phase_cm3_salary_source_fingerprint.sql` incorpora las referencias salariales al fingerprint de fuentes. Las pruebas adicionales de jornadas/incidencias, cambio contractual, ajuste posterior, concurrencia CM-3, Playwright responsive y Storage documental pasan en E2E privado. La aprobación formal continúa pendiente únicamente de la mutación aislada de una corrección aprobada como fuente posterior y de ampliar la comprobación de sesiones salariales no autorizadas.

### Cierre CM-3 (26-11-2026)

La prueba aislada `supabase/tests/phase_cm3_correction_invalidation.sql` verificó la rectificación mediante el RPC 2F existente: corrección aprobada inicial, borrador revisado, segunda corrección aprobada y nueva preparación. La jornada conservó su trazabilidad y revisión 2→3; el borrador conservó el fingerprint histórico, pasó a `needs_review`, registró un único `stale_detected` y dejó de estar preparado para Sage. La prueba fue reversible y terminó en `ROLLBACK`, sin modificar fichajes directamente.

Con las regresiones documentadas (51/51 E2E históricas, 6/6 CM-3, 20/20 Storage HTTP, SQL CM-1/CM-3, 220 unitarias, lint, build, bundle local-only y diff check), **CM-3 queda APROBADA EN E2E LOCAL**. Esta aprobación no habilita cálculos legales ni CM-4.

### CM-4 — exportación administrativa (implementación inicial, 26-11-2026)

La exportación reutiliza `monthly_control_drafts` y `get_monthly_control_estimate`; no duplica fichajes, contratos ni referencias salariales. La UI presenta una acción contextual y una confirmación breve antes de descargar. CSV y PDF se etiquetan como **BORRADOR INTERNO — NO ES UNA NÓMINA**, excluyen importes cuando la RPC no autoriza la capacidad y mantienen advertencias sobre jornadas/incidencias.

La implementación está cubierta por pruebas unitarias y controles de compilación. La aprobación de CM-4 requiere aún E2E real de descarga y autorización en la composición privada.

Validación final 26-11-2026: Playwright CM-4 **4/4 PASS**. Se verificaron descargas efectivas, contenido CSV (BOM/separador/periodo/importe), PDF válido, ocultación de importes para admin sin capacidad salarial y ausencia de exportación para employee. La regresión histórica terminó 51/51 y las unitarias 222/222. **CM-4 queda APROBADA EN E2E LOCAL**; no se inicia CM-5.

### CM-5 — consolidación del Control mensual

La auditoría final no detectó operaciones duplicadas ni cambios necesarios en RPC/RLS. Se verificaron fuentes CM-1/CM-3, fingerprints desactualizados, capacidades salariales, exportaciones CSV/PDF y periodo vacío. Las pruebas avanzadas alcanzan 223 unitarias, 51/51 E2E históricas, 4/4 exportación y 1/1 periodo vacío. **CM-5 queda APROBADA EN E2E LOCAL**.

### 10.9 CM-2 — interfaz automatizada

La primera implementación de interfaz usa tarjetas por trabajador, prioridad de excepciones y un drawer accesible para el detalle. La preparación persistente solo se ejecuta mediante acción explícita; la lectura inicial consulta borradores existentes. Las transiciones reutilizan exclusivamente las RPC de CM-1 y se filtran por capacidades salariales. La interfaz no muestra importes en esta fase y no calcula nóminas.

Estado: **PENDIENTE DE E2E LOCAL** hasta ejecutar navegador real contra Auth/PostgREST en 360, 375, 390, 430 y 1440 px.

## 11. Directriz UX/UI obligatoria del Control mensual

El principio rector será:

> **La plataforma prepara todo automáticamente; el administrativo únicamente revisa, corrige excepciones y confirma.**

No se diseñará como una sucesión de formularios administrativos. Al seleccionar un mes, el sistema generará un resumen agregado de todos los trabajadores autorizados y señalará primero los casos que requieren revisión.

### Contratos de datos para CM-1

La arquitectura deberá entregar un contrato de resumen mensual por trabajador con, al menos:

- identidad y organización autorizadas;
- días registrados, horas y tramos;
- jornada contractual vigente y fuente;
- incidencias, correcciones y ausencias con su estado;
- disponibilidad o imposibilidad de estimación;
- observaciones y ajustes manuales separados;
- origen de cada valor (`fichaje`, `contrato`, `correccion`, `ausencia`, `ajuste_manual`);
- revisión del resumen y estado (`requiere_revision`, `listo`, `confirmado`);
- motivos de bloqueo para preparar el borrador.

El contrato debe poder cargar el mes completo en una respuesta paginada/agrupada, sin obligar a la interfaz a consultar trabajador por trabajador. Los datos calculados serán de lectura y los cambios de observaciones/ajustes usarán operaciones específicas con revisión optimista y auditoría. No se aceptarán campos de autorización, organización o rol procedentes del cliente.

### Aplicación en CM-4

La futura interfaz deberá:

- mostrar tarjetas con días, horas, incidencias y estimación disponible;
- ordenar o destacar trabajadores que necesitan revisión;
- abrir el detalle en drawer lateral en escritorio y panel adaptado en móvil;
- mostrar solo acciones válidas para el estado actual;
- guardar observaciones y ajustes desde controles contextuales pequeños;
- indicar el origen de cada dato junto a su valor;
- ofrecer una acción clara para preparar el borrador cuando no existan bloqueos;
- mantener carga, éxito, error y conflicto comprensibles;
- conservar accesibilidad, contraste, foco y teclado sin animaciones decorativas;
- mostrar siempre **BORRADOR INTERNO — NO ES UNA NÓMINA** cerca de cualquier estimación o exportación.

Las pantallas grandes facilitarán la supervisión con lista, resumen y detalle simultáneos; en móvil se usará navegación progresiva sin tablas desbordadas. La experiencia no solicitará datos que ya existan en contrato, fichajes o incidencias.

Esta directriz es criterio de aceptación de CM-1 y CM-4. No autoriza todavía tablas salariales, cálculos legales, migraciones ni implementación visual.
