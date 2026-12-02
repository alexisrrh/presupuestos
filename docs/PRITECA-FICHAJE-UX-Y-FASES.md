# PRITECA Gestión — fichaje, experiencia y fases

## Objetivo de experiencia

La aplicación debe resolver dos necesidades independientes en una misma cuenta: trabajo personal y gestión administrativa. Si una persona tiene condición de trabajador habilitada, ve siempre en Inicio su acción de jornada y su historial personal. Si además tiene permiso administrativo, conserva la gestión de la organización. Daniel y Alexis se tratan como ejemplos de cuentas con ambas condiciones; no se codifican nombres ni se infiere que un administrador sea trabajador.

El fichaje diario será una acción principal visible, responsive y de un máximo de dos pulsaciones: una para abrir la acción y una para confirmar cuando sea necesaria la confirmación de entrada/salida. No habrá formulario diario. El estado actual ("Fichar entrada" o "Fichar salida") y la última acción deben ser inequívocos.

## Sistema de diseño obligatorio: Mobile First con comportamiento de aplicación

Toda pantalla nueva de PRITECA Gestión se diseñará primero para móvil como una aplicación de pantalla completa, no como una página de escritorio reducida. React y la arquitectura actual se conservan; este criterio no autoriza todavía a implementar fichaje ni a conectar nuevos módulos a producción.

### Navegación y estructura móvil

- La experiencia móvil utilizará una barra inferior fija con **Inicio**, **Fichar**, **Calendario** y **Perfil**. Las opciones administrativas estarán en una sección independiente, visible solo para los permisos autorizados y accesible también desde móvil.
- La cabecera será compacta. Los controles táctiles tendrán área cómoda, las tarjetas serán limpias y la tipografía mantendrá contraste y tamaño legible.
- El layout respetará `safe-area-inset-*` en iPhone y Android: cabecera, contenido y navegación inferior no quedarán debajo de notch, cámara, indicador de inicio o barra de navegación del sistema.
- No se usarán tablas anchas ni desplazamiento horizontal para datos operativos en móvil. Listas, fichas y acciones se presentarán como tarjetas, resúmenes progresivos o detalle navegable.
- La navegación debe funcionar con interacción táctil, teclado, foco visible y lectores de pantalla. Se conservarán avisos antes de perder cambios y semántica de controles.

### Estado, interacción y formularios

- Las transiciones, cargas, errores y confirmaciones ofrecerán una respuesta visual clara sin bloquear silenciosamente la interfaz. Se priorizarán animaciones breves que respeten `prefers-reduced-motion`.
- Los formularios se organizarán para una sola columna, teclado apropiado por tipo de dato, etiquetas persistentes, validación comprensible y botones de acción grandes. No se pedirá a diario información ya configurada.
- La vista se adaptará progresivamente a tablet y escritorio, aprovechando más espacio sin perder el modelo de navegación ni convertir el móvil en una versión secundaria.

### Inicio y jornada personal

- Inicio mostrará el estado actual de la jornada para toda persona con condición de trabajador habilitada.
- El botón principal de fichaje será visible y permitirá entrada o salida en un máximo de dos pulsaciones, con la confirmación mínima necesaria.
- Historial personal y solicitudes estarán a un acceso directo de la pantalla principal. No se representarán operaciones simuladas como registros persistidos.

### Administración desde móvil

- Daniel y Alexis son ejemplos de cuentas que pueden combinar administración y condición de trabajador; la interfaz no codificará permisos por nombre.
- Una cuenta administrativa con ficha de trabajador habilitada conserva el mismo fichaje personal que cualquier empleado. Los permisos administrativos y la condición de trabajador siguen siendo independientes.
- La administración móvil permitirá gestionar los módulos autorizados desde una sección diferenciada, sin mezclar acciones de organización con el botón de jornada personal.

### PWA y verificación requerida

- Se evaluará una PWA instalable (manifest y service worker) cuando exista un flujo persistente que se beneficie de instalación o tolerancia a conectividad. No se añadirán dependencias ni cachés/offline de forma anticipada; primero se definirá qué datos pueden almacenarse y cómo se invalidan sin saltar RLS ni auditoría.
- Antes de declarar funcional una pantalla móvil se verificará visualmente en tamaños representativos de Android e iPhone, incluido al menos un dispositivo con notch/indicador de inicio, además de tablet y escritorio. Se comprobarán áreas seguras, navegación inferior, teclado, foco, ausencia de desplazamiento horizontal, estados de carga/error y contraste. Esta comprobación está pendiente porque los módulos de fichaje, calendario y perfil todavía no se han implementado.

## Requisitos funcionales

- La condición de trabajador se deriva de una vinculación activa entre cuenta, organización y ficha de trabajador; es independiente del rol `owner`/`admin`/`employee` de membresía.
- Inicio muestra el control de fichaje y el historial personal solo a cuentas con esa condición habilitada. Los administradores con vínculo de trabajador también lo ven.
- Administración se organiza por Trabajadores, Fichajes, Contratos, Nóminas, Obras e Informes. Que una sección figure en navegación no implica que esté implementada ni persistida.
- Las correcciones de fichaje crean un registro nuevo y trazable: referencia al original, actor, motivo, momento y resultado. Nunca sobrescriben silenciosamente el registro original.
- RLS conserva aislamiento por organización. Documentación salarial exige políticas específicas, privadas y por operación; no se reutilizan permisos generales de trabajadores.

## Estado actual reutilizable

| Elemento | Estado |
| --- | --- |
| Auth y contexto de membresía | Implementado para roles y organización; requiere ampliar condición de trabajador. |
| `workers` y auditoría SQL | Controles, revisión, archivo/recuperación y auditoría verificados offline y en E2E privado con Auth/API/PostgreSQL locales. No equivale a una validación contra producción. |
| Gestión de trabajadores | Lista, ficha, alta, edición, archivo y recuperación con revisión integradas para owner/admin. Archivo/recuperación usan RPC específicas y auditadas; no borran físicamente la ficha. |
| Demo de trabajadores | Solo memoria y datos ficticios; sigue separada de la ruta administrativa persistente. |
| Inicio / layout / sidebar | Reutilizable; la administración tiene barra inferior móvil para Inicio, Nuevo, Trabajadores y Ajustes, con áreas seguras y sin duplicación en escritorio. Todavía no contiene fichaje funcional ni rutas ficticias de Calendario/Perfil. |
| Fichajes, contratos, nóminas, obras e informes | No implementados. |

## Fases propuestas

1. **1E — integración de trabajadores:** completada en E2E local aislado. La capa de datos y UI administrativa están conectadas al contrato RLS/RPC, incluida alta, edición, archivo y recuperación con auditoría y revisión.
2. **2A — modelo de condición laboral y fichaje:** migraciones, RLS, auditoría de correcciones y pruebas SQL offline. Define vínculo cuenta-trabajador y operaciones transaccionales de entrada/salida; no UI persistida hasta superar pruebas.
3. **2B — experiencia móvil de jornada:** tarjeta fija de Inicio, máximo dos pulsaciones, historial propio y estados de carga/error reales. Reutiliza `AppLayout`, `Header`, `MembershipContext` y el patrón de servicios; no usa datos simulados como si fueran persistidos.
   - Estado actual: aprobada en E2E local privado. La lectura personal, entrada/salida, respuesta perdida, doble pulsación, concurrencia, foco/conexión, cambio de sesión y jornada previa se verificaron contra Auth/API/PostgreSQL locales reales. Hay capturas en 360, 375, 390 y 430 px. No equivale a una validación en producción.
4. **2C — administración de fichajes:** aprobada en E2E local privado. Owner/admin consultan jornadas de su organización, filtran por fecha/estado, consultan historial y realizan corrección, cierre olvidado o anulación sin borrado físico. Cada operación requiere revisión y motivo, conserva antes/después/actor/hora de servidor en auditoría y no permite acceso administrativo a employee, anon u otra organización. La interfaz presenta horas en Europe/Madrid y datos UTC persistidos; el cruce de medianoche sigue permitido.
5. **2D — altas y acceso de trabajadores:** aprobada en E2E local privado. La habilitación administrativa usa provisión transaccional, cuenta Auth creada sólo en Edge, vinculación auditada con revisión y login DNI/NIE; el acceso por correo administrativo permanece. La suite final de 26 pruebas incluye alta desde UI, vínculo, login DNI/NIE, primer fichaje, cambio de contraseña, rechazo de la credencial anterior, recuperación administrativa y archivo con sesión previa; el servidor rechaza nuevas transiciones de fichaje. La recuperación administrativa está conectada y restringida a employee de la organización. Evidencias: `.local/priteca-e2e/run-artifacts/20261123-171245-dedicated.log` y `.local/priteca-e2e/run-artifacts/20261123-171312-full.log`, ambos código `0`.
6. **2E — informes de tiempo y exportación CSV:** aprobada en E2E local privado. La consulta administrativa filtra trabajador y periodo inclusivo en `Europe/Madrid`, calcula solapamientos sobre instantes reales, separa abiertas pendientes, excluye anuladas, conserva archivados y exporta el mismo conjunto completo a CSV. La RPC es de solo lectura, `SECURITY INVOKER`, con RLS y ejecución limitada a `authenticated`; SQL `phase2e_time_reports.sql` código `0` cubre también DST y otra organización. E2E dedicado `1/1` y suite completa `27/27` (`.local/priteca-e2e/run-artifacts/20261124-094705-report.log`, `.local/priteca-e2e/run-artifacts/20261124-094753-full.log`). No se calculan horas extra, ausencias, descansos, salarios ni compatibilidad con Sage.

### Preparación del piloto

La puesta en marcha local está descrita en `docs/PRITECA-PILOTO-PUESTA-EN-MARCHA.md`. Mantiene las fases 2A–2E cerradas, distingue configuración pública del frontend y secretos exclusivos de `worker-access`, y conserva como requisito que el logo oficial `PRITECA_logo_OEPM.png` se muestre sin deformación en móvil y escritorio. Las URLs internas de Docker no se reutilizan como URLs de navegador del destino; la instalación real queda pendiente de verificación.

La inspección remota de solo lectura del 24-11-2026 identificó el proyecto Supabase `priteca` y Vercel `presupuestos`, pero confirmó que el destino remoto aún solo contiene el módulo de presupuestos. Las fases laborales 1C–2E siguen cerradas localmente y pendientes de instalación remota; no se considera el destino operativo.

La actualización propuesta queda ahora descrita con un manifiesto por migración y un ensayo aislado en `docs/PRITECA-PILOTO-PUESTA-EN-MARCHA.md`. El ensayo conservó un presupuesto sintético y sus relaciones tras aplicar Storage oficial y las migraciones locales, pero no sustituye una comprobación RLS/Auth con identidades del destino. La puesta en marcha remota sigue pendiente de autorización y de verificar copias de seguridad.
6. **3 — contratos y nóminas:** modelo, políticas y documentación salarial privada antes de UI. No se incluyen en el alcance de fichaje inicial.
6. **4 — obras e informes:** módulos independientes con permisos y auditoría propios.

7. **2F — solicitudes de fichaje olvidado:** aprobada en E2E local privado en la rama `codex/priteca-2f-fichajes-olvidados`. El trabajador puede proponer entrada, salida, corrección o jornada completa y consultar sus solicitudes; owner/admin disponen de cola de revisión. Las solicitudes no alteran jornadas hasta una resolución autorizada, no permiten autoaprobación y conservan auditoría. La UI es Mobile First y mantiene el fichaje normal separado. La migración, 10 aserciones estructurales, comportamiento RLS/ACL, medianoche/DST, doble resolución concurrente y recorrido Playwright (33/33; 6 casos 2F dedicados) pasan en la composición privada. Se verificaron viewports 360/375/390/430; no equivale a validación remota.
8. **2G — experiencia de fichaje y calendario administrativo:** implementación inicial en `codex/priteca-2g-jornadas-calendario`. El área personal muestra duración en vivo, historial con entrada/salida/duración, advertencias confirmables para turnos excepcionalmente cortos y contraseña en Perfil→Seguridad. Jornadas administrativas incorporan resumen, búsqueda, calendario mensual por trabajador y detalle de todos los tramos, sin clasificar días sin registro como ausencias. Validación local actual: unitarias 218/218, E2E 38/38 y viewports 360/375/390/430 sin overflow. Queda pendiente ejecutar fixtures dedicadas para varios turnos, jornada del día anterior, medianoche/DST y corrección de una sola hora antes de aprobar 2G.
9. **Cierre 2G:** la suite dedicada alcanza 6/6 y la suite completa 39/39 en dos ejecuciones consecutivas con fixtures Auth restablecidas automáticamente. SQL específico acredita varios turnos, jornada previa, medianoche/DST, anulaciones, correcciones parciales conservando segundos y fichaje de un administrador con condición de trabajador. La barra inferior no tapa Perfil en móvil; fase aprobada exclusivamente en E2E local privado.

## Fase 2A — contrato de persistencia y seguridad

La fase 2A queda delimitada al modelo de datos, RLS/RPC y pruebas SQL/E2E locales. No crea todavía la pantalla de fichaje, calendario, solicitudes, contratos, nóminas ni una corrección administrativa completa; esos elementos pertenecen a 2B, 2C y fases posteriores.

El contrato funcional autorizado para 2A es:

- Una persona tendrá condición de trabajador cuando exista una ficha `workers` activa, vinculada a su identidad autenticada y a una membresía activa de la misma organización. Esta condición será independiente de ser `owner` o `admin`; los roles sólo determinan acceso administrativo. Solo owner/admin activos pueden vincular, cambiar o desvincular una identidad existente de Auth; el vínculo exige motivo, revisión vigente, pertenencia activa de la identidad a la organización y unicidad global de identidad por ficha.
- Las jornadas se modelarán como sesiones persistentes con entrada y salida de servidor (`timestamptz`), nunca como filas ficticias para ausencias. Una sesión abierta por trabajador se protegerá con una restricción única parcial y la RPC bloqueará la ficha antes de decidir entre entrada y salida.
- La RPC de fichaje resolverá usuario, trabajador y organización exclusivamente mediante `auth.uid()` y datos protegidos. No aceptará `worker_id`, organización, rol ni marca temporal del navegador como autoridad. El cliente sólo recibirá el resultado de la transición confirmada.
- Las tablas de jornada serán de sólo lectura directa para cuentas de aplicación. Las transiciones y auditorías se harán desde funciones restringidas, con actor de sesión, marca de servidor, motivo cuando corresponda y sin `DELETE` físico.
- Las correcciones no sobrescribirán la evidencia original. 2A conserva sesiones y eventos inmutables frente al cliente; solicitudes persistentes, revisión administrativa, aprobación/rechazo e interfaz se implementarán exclusivamente en 2C.
- Las pruebas deberán cubrir owner/admin con ficha vinculada, employee con ficha propia, identidad sin ficha, inactiva, anon y otra organización; además de doble fichaje concurrente, integridad de una sesión abierta y ausencia de auditoría en rechazos.

### Decisiones resueltas para 2A

1. **Vinculación cuenta–trabajador:** el procedimiento se limita a owner/admin activos, verifica una identidad Auth ya existente y una membresía activa de la misma organización; no busca ni vincula automáticamente por DNI/NIE y nunca almacena contraseñas.
2. **Correcciones:** 2A prepara conservación de la sesión original y eventos auditables; solicitudes, resolución y UI son 2C.
3. **Jornada abierta y zona horaria:** existe una única sesión abierta por trabajador, protegida por índice único parcial y bloqueo transaccional. Las marcas se guardan como `timestamptz` de servidor (UTC); `Europe/Madrid` es la presentación predeterminada y no se calculan descansos, horas extra ni nóminas en esta fase.

## Criterios previos a implementar fichaje

- Pruebas de integridad y concurrencia de trabajadores completadas realmente en PostgreSQL offline.
- Operaciones de fichaje y corrección con pruebas RLS, concurrencia y auditoría separadas.
- Confirmación de que la cuenta puede ser administradora y trabajadora sin elevación de privilegios.
- Ningún prototipo visual marcado como operación persistida.

## Vacaciones, permisos, ausencias e incidencias

### Experiencia del trabajador

Desde el área personal, el trabajador podrá solicitar vacaciones, días personales u otros permisos mediante un calendario móvil; comunicar una ausencia; consultar estado y saldo; y solicitar una corrección de fichaje. La confirmación deberá indicar claramente si la petición se recibió, aprobó o rechazó. Una ausencia registrada no crea entrada, salida ni jornada ficticia.

### Experiencia administrativa

Administración mostrará solicitudes pendientes, calendario general y por obra, saldos y movimientos, incidencias de fichaje y una exportación de resumen para preparación de nóminas. Las incidencias se detectan comparando planificación, descansos, festivos y ausencias ya registradas; nunca se etiquetan automáticamente como ausencia injustificada ni producen descuentos automáticos.

Daniel y Alexis pueden solicitar sus propias ausencias y usar su ficha de trabajador si la tienen habilitada, pero no autoaprobarse. El circuito requerirá otro aprobador autorizado, una regla de escalado definida por organización o dejará la solicitud pendiente; esa decisión debe existir en base de datos y RLS, no solo en UI.

### Modelo y seguridad previstos

- Solicitudes de ausencia separadas de registros de jornada, con tipo, intervalo, estado, solicitante, aprobador, motivo mínimo y auditoría de transición.
- Saldos como movimientos trazables (devengo, ajuste, consumo), no como un contador editable. El cálculo depende de contrato, convenio, jornada, antigüedad y calendario laboral configurado; no se calculará hasta modelar esas fuentes.
- Centros de trabajo, calendario laboral y festivos se configuran por organización/centro. Obras pueden consumir esa planificación sin sustituirla.
- Correcciones de fichaje referencian el registro original y crean un resultado corregido trazable; no sobrescriben la evidencia original.
- Datos de salud y justificantes usan tablas/buckets privados separados, minimización, RLS por operación y permisos específicos. Nunca se exponen mediante permisos generales de trabajadores ni documentación salarial.
- Todas las consultas y operaciones se aíslan por organización; empleado ve solo lo propio, administradores autorizados gestionan su organización y no hay acceso entre organizaciones.

### Fases posteriores

1. **Estado de prerrequisito 1D:** integridad, roles, auditoría, concurrencia y reconstrucción limpia están verificadas en PostgreSQL offline. El requisito de fichaje desde inicio en un máximo de dos pulsaciones se conserva y todavía no está implementado.
2. **2D — planificación y solicitudes:** contratos/calendarios mínimos, solicitudes y saldo por movimientos, RLS y pruebas offline.
3. **2E — UX personal:** calendario responsive, saldo, solicitud y seguimiento; solo contra operaciones persistidas ya verificadas.
4. **2F — administración y correcciones:** cola de aprobación sin autoaprobación, calendarios, incidencias trazables y exportación de resumen no salarial definitivo.
5. **3A — documentación sensible y nóminas:** contratos, justificantes y permisos de documentación salarial antes de adjuntos o cálculos.

Estas fases permanecen bloqueadas por el cierre de integridad, numeración y concurrencia de trabajadores; no sustituyen ni adelantan esas pruebas.

### Refactor UX/UI Mobile First — iteración inicial

La primera iteración del rediseño mantiene la navegación y los contratos existentes, pero cambia la presentación: “Mi fichaje” usa una tarjeta de acción primaria y resumen diario; las incidencias usan un asistente guiado; y Jornadas organiza KPIs, búsqueda, calendario y detalle sin clasificar un día sin registro como ausencia. La contraseña permanece en Perfil y seguridad. La leyenda completa del calendario, el drawer móvil y la navegación administrativa ampliada quedan para la siguiente iteración.

### Fase 2H — comprobación visual y funcional (25-11-2026)

La iteración validada conserva el modelo Mobile First: acción primaria de fichaje, tarjetas de resumen, contador de jornada abierta, historial legible y seguridad separada en Perfil. El asistente de fichaje olvidado muestra un único paso, progreso, Atrás/Continuar y confirmación final; los controles de navegación no pueden enviar accidentalmente el formulario. Jornadas mantiene KPIs, leyenda (correcta, incompleta, anulada y sin registro), calendario mensual, múltiples tramos y detalle contextual responsive.

La ejecución Playwright privada terminó 16/16 (código 0) con capturas a 360×800, 390×844 y 1440×900, sin scroll horizontal. Las suites 2F y 2G se ejecutaron como regresión. La red Docker fue interna y no se publicaron puertos; no se tocó producción.

Permanece pendiente para el cierre completo de 2H convertir el detalle contextual en drawer modal lateral/inferior independiente y ampliar la navegación administrativa a Incidencias y Configuración sin duplicar la navegación de presupuestos. Hasta verificar esos dos puntos, 2H queda PENDIENTE, no aprobada.

### Cierre 2H — drawer y navegación (25-11-2026)

`WorkSessionDetailDrawer` implementa el detalle modal accesible: lateral en escritorio, inferior en móvil, overlay, bloqueo de scroll, Escape, foco contenido y restauración del foco. La navegación administrativa incorpora Incidencias y Configuración sin exponerlas al empleado; ambas reutilizan pantallas y permisos existentes. La validación Playwright privada terminó 4/4 para 2H y 16/16 para la regresión 2F–2H, sin scroll horizontal en las resoluciones cubiertas.

**FASE 2H: APROBADA EN E2E LOCAL PRIVADO.** No implica publicación remota ni cambios en producción.

### Auditoría operativa posterior a 2H (25-11-2026)

La validación de sistema completo reutilizó los contratos ya aprobados de 2A–2H: fichaje personal con hora de servidor, persistencia tras recarga, historial, solicitudes de fichaje olvidado, resolución administrativa, calendario por trabajador, múltiples tramos, medianoche, DST, anulaciones, concurrencia y aislamiento RLS. Las suites Playwright (16/16), SQL y unitarias pasaron en el E2E privado.

Los informes permiten revisar jornadas y exportar CSV, pero todavía distinguen únicamente tiempo registrado y jornadas pendientes/anuladas; no calculan pausas, horas computables legales, horas extra ni nóminas. Esa ampliación pertenece al siguiente bloque funcional, no a esta auditoría.

### Fase 3A — diseño previo

La siguiente fase formal diseña el expediente laboral y la documentación sensible antes de crear pantallas o migraciones. El diseño propuesto separa contratos/certificados/nóminas mediante Storage privado y auditoría, mantiene las horas registradas como origen y deja pendientes las decisiones legales de retención, permisos de nómina, cierre de periodos y futura integración Sage 200. Estado: **DISEÑO PENDIENTE DE APROBACIÓN**.

### Fase 3A.1 — base segura de expediente (25-11-2026)

La migración `20261125150000_phase_3a1_employment_documents.sql` está aplicada solo en el E2E privado. Crea expediente laboral versionado y no solapado, capacidades explícitas separadas para gestión laboral y nóminas, metadatos documentales por organización/trabajador y auditorías append-only. Owner, admin con capacidad, employee propio publicado y anon siguen las reglas de la matriz; el administrador general no hereda acceso salarial.

La prueba SQL `phase3a1_employment_documents.sql` termina con código 0 y rollback de fixtures. Storage API no está arrancado en la composición actual: no se han simulado buckets ni URLs firmadas. La subida, descarga autenticada con URL corta y auditoría de objeto requieren incorporar el servicio Storage oficial antes de declarar completa 3A.1. Nóminas, periodos y cálculos salariales permanecen fuera de alcance.

La integración se intentó con la imagen oficial local `storage-api:v1.90.1`, Kong y un volumen privado. El servicio quedó bloqueado por la propiedad/RLS del esquema Storage preexistente (`must be owner of table buckets` y `must be owner of function foldername`). No se desactivó RLS ni se concedió BYPASSRLS; las operaciones HTTP y URLs firmadas siguen pendientes.

Se creó además un volumen desechable separado para reconstrucción oficial, pero el script actual no consiguió producir un historial completo de migraciones Storage reproducible. No se utilizó esa base para declarar integración ni se alteraron `offline`, `rebuild4` o el volumen E2E aprobado.

### Storage documental HTTP (25-11-2026)

La línea base oficial self-hosted/v0.8.4 y el runner privado verificaron 20 aserciones HTTP de documentos laborales: capacidades separadas, aislamiento por organización, duplicados, rutas manipuladas, descargas y URLs firmadas. No existe todavía pantalla React de expediente/documentos; la validación visual queda pendiente de esa UI.

3A.1 backend queda aprobada en E2E local tras verificar la caducidad efectiva de URLs firmadas. La UI documental se inicia como 3A.2 separada: administración y trabajador tienen vistas distintas, con RLS como autoridad, sin claves privilegiadas ni URLs públicas. La aprobación de 3A.2 requiere Playwright visual y capturas responsive.

3A.2 queda aprobada en E2E local privado: Playwright 3/3 PASS, validación de subida/publicación/archivo/descarga y rechazo de tipos/tamaños, empleado limitado a documentos propios publicados y capturas responsive sin scroll horizontal. Las fases salariales y los cálculos de nómina siguen fuera de alcance.

La regresión de navegador 2F/2H sobre la base oficial documental no fue válida: 0/10 llegaron al caso porque faltaba su fixture de jornadas; se conserva la evidencia histórica 16/16 de la composición específica de fichajes.

### CM-2 — cierre de regresiones históricas (26-11-2026)

PostgREST 14 reintentaba indefinidamente los `40001` deterministas. La migración `20261126100000_phase_cm2_worker_conflict_http_mapping.sql` conserva `40001` en SQL y lo expone como `PT409`/HTTP 409 solo en la frontera PostgREST; el cliente muestra el conflicto y no reintenta la escritura. El runner `scripts/run-e2e-suite.ps1` reinicializa fixtures ficticias por archivo.

Se ejecutaron dos baterías reproducibles de los **51 tests E2E**: 51/51 PASS y 51/51 PASS. SQL, concurrencia CM-1, 220 unitarias, lint, build y diff check también pasan. CM-2 queda **APROBADA EN E2E LOCAL**; CM-3 no se inicia.

### Línea base oficial Storage (25-11-2026)

Se validó una distribución Supabase self-hosted/v0.8.4 en una red Docker interna nueva: Storage oficial completó sus migraciones, mantuvo RLS/propietarios, aceptó un bucket privado ficticio y conservó un objeto tras reinicio; las 40 migraciones PRITECA y SQL 3A.1 también pasaron. Esta validación no incluye el frontend/runner PRITECA ni URLs firmadas desde navegador, por lo que 3A.1 queda parcialmente verificada hasta ejecutar ese E2E.

### Integración E2E general (25-11-2026)

La regresión 2F–2H dejó de depender de datos implícitos del volumen oficial. El seed integrado versionable (`tests/e2e/fixtures/phase-integrated-official-seed.sql`) prepara jornadas cerradas ficticias, limpia solicitudes de corrección de los trabajadores de prueba y deja metadatos documentales privados para la suite HTTP; la preparación no modifica políticas ni concede permisos a la aplicación. El resultado histórico 0/10 se atribuyó a la ausencia demostrada de `work_sessions`/solicitudes en la línea base, no a un fallo funcional.

En la misma red oficial self-hosted/v0.8.4 se verificaron SQL 1C–3A.1 (13/13 suites, código 0), HTTP Storage (20/20 aserciones, código 0) y Playwright integrado 2F (6), 2H (4) y 3A.2 (3): **13/13 PASS**. Se conservaron las capturas responsive y no se detectó scroll horizontal. Unitarias 218/218, lint, build y `git diff --check` también pasan.

**INTEGRACIÓN E2E GENERAL: APROBADA EN E2E LOCAL PRIVADO.** No equivale a producción, Supabase remoto ni a una decisión sobre nóminas, pausas, horas extra o retención legal.

### Siguiente bloque — Control mensual y previsión salarial

La siguiente ampliación documentada de 3A será un **Control mensual** interno, no un programa de nóminas. Reutilizará informes de jornada, expedientes, correcciones y capacidades salariales; separará datos registrados, contractuales, manuales y estimados; y mostrará “Estimación no disponible” cuando falten fuentes suficientes. No calculará netos, IRPF, cotizaciones, prestaciones, horas extra legales ni descuentos, y no clasificará un día sin fichaje como ausencia injustificada.

El diseño, permisos, auditoría, exportaciones rotuladas como **BORRADOR INTERNO — NO ES UNA NÓMINA** y subfases CM-0–CM-5 están pendientes de aprobación en `docs/PRITECA-FASE-3A-DISENO.md`. No se han aplicado migraciones ni se ha iniciado desarrollo.

La directriz UX/UI obligatoria para este bloque es: **la plataforma prepara todo automáticamente; el administrativo únicamente revisa, corrige excepciones y confirma**. CM-1 deberá soportar un resumen mensual agrupado y trazable; CM-4 lo presentará con tarjetas, priorización de excepciones y detalle lateral/panel móvil, sin convertir la experiencia en formularios ni presentar estimaciones como nóminas oficiales.

Esta regla se eleva a principio global de PRITECA y se aplica a todos los módulos presentes y futuros. La referencia normativa de diseño y la auditoría inicial están en `docs/PRITECA-PRINCIPIOS-UX-UI.md`.

### CM-1 — backend verificado (25-11-2026)

CM-1 está implementada y aprobada en E2E local privado. `prepare_monthly_control` entrega un resumen mensual agregado y trazable; los borradores, ajustes y auditoría tienen RLS, capacidades separadas y revisión optimista. Las regresiones SQL 1C–3A.1 y CM-1 pasan, incluida la prueba de dos conexiones con conflicto 40001. No hay interfaz React ni cálculos salariales oficiales: CM-2 a CM-5 siguen pendientes.

CM-2 inicia la interfaz automatizada con `MonthlyControl.jsx` y `monthlyControlService.js`: mes actual, borradores persistidos, preparación explícita, tarjetas de excepción, drawer de detalle y transiciones CM-1 filtradas por capacidad. No muestra importes ni inventa estimaciones. Las unitarias alcanzan 220/220; la validación de navegador y capturas responsive de CM-2 siguen pendientes.

La validación posterior ejecutó CM-2 en la distribución oficial privada: 5/5 PASS en 360, 375, 390, 430 y 1440 px, con login real, tarjetas, drawer y Escape. La suite completa histórica quedó en 39/51 por 12 fallos de fixtures/configuración de 2G y fichajes (no de CM-2); por ello el estado formal permanece **PENDIENTE** hasta estabilizar esas regresiones sin rebajar expectativas.

### Estabilización CM-2 — resultado actual (26-11-2026)

Se corrigió el selector del calendario de 2G y el servicio E2E Edge de `worker-access` (servicio presente en la composición oficial, JWT local fijado, preflight/CORS para operaciones y login). Las pruebas aisladas de 2G y de altas/acceso pasan. La validación previa del bundle exige `http://kong:8000`, clave pública local y ausencia de URLs gestionadas o credenciales privilegiadas.

La regresión de trabajadores pasa 24/25; el caso restante reproduce un bloqueo del PostgREST oficial al propagar SQLSTATE 40001: queda una conexión `authenticator` abortada y el cliente recibe timeout en lugar del conflicto controlado. Se conserva la aserción de conflicto y no se modifica RLS ni el contrato de revisión. Las suites SQL, 220 unitarias, lint, build y diff check pasan. La suite conjunta de 51 no se considera superada ni se han ejecutado dos repeticiones válidas; CM-2 permanece **PENDIENTE** hasta resolver el pool/configuración y demostrar fixtures repetibles.
### CM-3 — previsión salarial orientativa (26-11-2026)

Implementación inicial limitada al entorno E2E: referencias salariales versionadas, ajustes manuales auditados y estimación mensual orientativa protegida por capacidades salariales. Las modalidades diaria y horaria permanecen sin cálculo hasta disponer de días/horas retribuibles validados. La interfaz mantiene el principio Mobile First y etiqueta los importes como **BORRADOR INTERNO — NO ES UNA NÓMINA**.

Estado: **PENDIENTE DE E2E LOCAL**; falta validar navegador y regresión integrada posterior a CM-3. No se implementan nóminas oficiales ni cálculos legales.

Verificación incremental 26-11-2026: migración y SQL CM-3 PASS, Playwright del drawer salarial 1/1 PASS, regresión integrada 51/51 PASS y unitarias 220/220 PASS. El estado sigue **PARCIALMENTE VERIFICADO** hasta completar vigencias cambiantes, concurrencia de referencias/ajustes y la cobertura visual final.

Actualización 26-11-2026: `20261126120000_phase_cm3_contract_and_adjustment_revision.sql` bloquea estimaciones cuando contrato o referencia no cubren íntegramente el mes y añade revisión optimista para ajustes. La suite SQL CM-3 terminó con código 0 y la regresión histórica con 51/51 PASS. Se mantienen como pendientes verificables los escenarios específicos de jornadas/incidencias pendientes, dos conexiones simultáneas sobre referencias/ajustes, borrador revisado desactualizado y capturas salariales móviles; no se declara aprobada CM-3 ni se inicia CM-4.

Verificación 26-11-2026: `20261126130000_phase_cm3_salary_source_fingerprint.sql` añade las referencias salariales al fingerprint. `phase_cm3_source_scenarios.sql` y la concurrencia CM-3 pasan; Playwright CM-3 pasa 6/6 en 360/375/390/430/1440 px y la regresión histórica pasa 51/51. El estado permanece **PARCIALMENTE VERIFICADO** por la cobertura aún no aislada de una corrección aprobada modificada después de revisar el borrador.

Cierre 26-11-2026: `phase_cm3_correction_invalidation.sql` demostró la modificación posterior legítima mediante una segunda solicitud 2F aprobada. El fingerprint cambió, el borrador revisado pasó a `needs_review`, se registró `stale_detected` una sola vez y las dos correcciones permanecieron auditables. Con las regresiones locales completas, **CM-3: APROBADA EN E2E LOCAL**. No se inicia CM-4 ni se realizan cambios remotos.

### CM-4 — exportación del Control mensual

La primera implementación añade exportación contextual CSV/PDF sobre los datos CM-1/CM-3 ya autorizados. El formato separa horas registradas, incidencias, estados y estimaciones; los importes solo se consultan con capacidad salarial efectiva. El PDF usa el logo oficial y la leyenda **BORRADOR INTERNO — NO ES UNA NÓMINA**. La experiencia evita formularios largos y mantiene la revelación progresiva mediante un diálogo breve.

Estado: **PENDIENTE DE E2E LOCAL** hasta verificar descargas, permisos, ausencia de datos salariales para perfiles no autorizados y adaptación móvil en navegador real.

Validación 26-11-2026: las descargas CSV y PDF se comprobaron mediante Playwright real en la composición privada; owner obtuvo datos autorizados, admin sin capacidad no recibió importes y employee no obtuvo la acción administrativa. La suite histórica quedó 51/51 y los controles técnicos 222/222, lint, build y bundle local-only PASS. **CM-4: APROBADA EN E2E LOCAL**. No se inicia CM-5.

Auditoría CM-5 26-11-2026: el flujo completo de Control mensual, la invalidación por fingerprints, la seguridad de capacidades y las exportaciones fueron revisados sin cambios estructurales. CSV/PDF y el periodo sin trabajadores se probaron desde navegador real; el módulo conserva el principio de automatización y no presenta una nómina oficial. **CM-5: APROBADA EN E2E LOCAL**.

### SEG-1 — continuidad operativa

La protección operativa se prueba únicamente en E2E local. Los dumps PostgreSQL se generan en formato estándar con hashes, y los binarios de Storage se respaldan por separado. La restauración de aplicación y Storage fue verificada en volúmenes nuevos; Auth/Storage gestionados, retención, cifrado y almacenamiento externo siguen pendientes para el destino real. No se modifican fichajes, documentos ni permisos productivos.

SEG-1B añadió datos ficticios de `auth.users`/`auth.identities` y metadatos de Storage. El login, los UUID y RLS se recuperan correctamente; la descarga autenticada restaurada aún devuelve `NoSuchKey`, por lo que no se declara recuperación integral aprobada.
### Evidencia CAL-1A (27-11-2026)

La base de calendarios laborales se validó en la distribución E2E privada completa, con Storage oficial, Auth, PostgREST y Kong en red interna sin puertos. La suite CAL-1A y las regresiones SQL CM-1/CM-3, 1C–1E, 2A–2G y 3A.1 terminaron con código 0. Esta evidencia cubre únicamente PostgreSQL/RLS/auditoría del backend; no inicia CAL-1B ni habilita todavía vacaciones, ausencias o avisos automáticos.
### Nota de validación CAL-1A (27-11-2026)

La base de calendarios laborales se verificó también desde frontend y navegador en `priteca-cal1a-complete`: 62/62 pruebas Playwright PASS, sin puertos publicados y con fixtures ficticias aisladas por especificación. Se mantienen las reglas Mobile First, no inferir ausencias desde días sin registro y no modificar jornadas desde el calendario. La validación no autoriza CAL-1B ni cambios en producción.

### CAL-2B — bandeja de alertas de personal (30-11-2026)

La bandeja administrativa se validó con revisión de alertas, nota obligatoria, auditoría, revisión optimista y navegación Mobile First. La migración `20261130100000_phase_cal2b_alert_review.sql` no modifica jornadas y conserva la separación entre detección manual y resolución administrativa. Playwright aislado pasó 4/4 y la regresión integrada pasó 66/66; unitarias, lint, build y `git diff --check` también pasaron. No se habilitan scheduler, correo ni automatizaciones externas. **CAL-2B: APROBADA TÉCNICAMENTE EN E2E LOCAL.**

### UX-FINAL — portal del trabajador (02-12-2026)

El área personal queda organizada en Inicio/Mi fichaje, Jornadas, Documentos
y Perfil. Inicio concentra la acción de entrada/salida, contador, identidad y
accesos contextuales a solicitudes, documentos y seguridad. El cambio de
contraseña no se muestra en Fichar. La navegación móvil usa una sola fila de
cuatro elementos y conserva las protecciones RLS, auditoría y concurrencia.

Evidencia: portal 4/4, regresiones afectadas 41/41, suite integral 73/73,
unitarias 223/223, lint, build y diff-check PASS en `priteca-uxfinal`.
Calendario personal no se presenta como funcionalidad activa mientras no haya
una planificación publicada respaldada por contrato de datos.

### Formación y certificados (3A.3) — implementación local

La formación se integra en `worker_documents` y Storage privado. El trabajador
puede subir PDF/JPG/PNG con curso, centro, fecha, duración y caducidad; el
administrativo revisa con motivo y conserva actor, estado, versión y auditoría.
RLS impide el acceso entre organizaciones y la descarga de documentos ajenos.
E2E específico: 1/1 PASS. Pendiente repetir la regresión integral con la nueva
migración antes de considerar esta extensión lista para publicación.

### Cierre de regresión integral — 02-12-2026

La composición `priteca-uxfinal` se preparó con runtime Edge reiniciado,
fixtures ficticias sembradas en orden y selección determinista del trabajador
tras recarga. Las diez incidencias iniciales quedaron explicadas y corregidas:
runtime `worker-access` no iniciado/estancado (ocho fallos en cascada), selector
de estado demasiado amplio y selección documental perdida tras reload. Se
ejecutaron dos ciclos completos independientes: **74/74 PASS** en ambos, sin
fallos, skips ni reintentos. Certificados, aislamiento entre trabajadores y
organizaciones, revisión, corrección, descarga privada y regresión de fichaje
quedaron incluidos. Unitarias 223/223, lint, build, bundle local-only y
`git diff --check` PASS. La validación sigue siendo exclusivamente local.
