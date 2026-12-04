# Estado de desarrollo

## Fase 0 — estabilizacion de presupuestos

- Estado: completada localmente el 2026-11-12, pendiente de integrar mediante el flujo habitual de Git.
- Se corrigio la actualizacion parcial del estado desde el panel. Antes se enviaba a `save_budget_with_details` un presupuesto normalizado a partir de `{ status }`, con riesgo de borrar campos no incluidos.
- `updateBudget` ahora carga el presupuesto existente y fusiona el cambio antes de usar el guardado remoto. Se preservan cliente, datos generales, capitulos y partidas, condiciones, informe tecnico, descuentos e impuestos.
- Se anadio una prueba de regresion que simula el cambio de estado con datos ficticios y dependencias de Supabase simuladas. Comprueba que el payload conserva cliente, condiciones, partidas e importes.

## Documentacion de arranque

En esta copia del repositorio no estaban disponibles `AGENTS.md`, `AGENTS-PRITECA-propuesto.md`, `docs/PRITECA_Gestion_Especificacion_Funcional_v1_1.md`, ni los documentos `docs/arranque/01-HOJA-DE-RUTA.md`, `02-TAREA-0.md` y `03-SUPABASE-TRASLADO.md`. Por ello no se ha podido verificar ni ejecutar requisitos adicionales descritos exclusivamente en esos documentos.

## Cierre adicional de la fase 0

- El cambio de estado del dashboard ya no utiliza el guardado completo. El flujo es `App.jsx` -> `useBudgets.updateBudgetStatus` -> `budgetService.updateBudgetStatus`.
- La operacion especifica valida los estados del proyecto y ejecuta solamente `UPDATE budgets SET status = ...`, filtrando por ID y por la organizacion de la membresia actual. No usa `save_budget_with_details`, no crea organizaciones, ni reenvia datos del presupuesto.
- Una respuesta con cero, mas de una, o una fila diferente de la solicitada se trata como error. Por tanto, un presupuesto inexistente o inaccesible no puede convertirse en un alta.
- Las pruebas usan mocks; validan el contrato del payload y las rutas de error, pero no sustituyen una validacion real de RLS, concurrencia ni permisos contra Supabase.
- Entorno de pruebas: en Windows con Node 24.15.0 y npm 11.12.1, Vitest 4.1.10 esta instalado y `bin-links=true`, pero `node_modules/.bin/vitest` es un enlace de 0 bytes y faltan `vitest.cmd` y `vitest.ps1`. Por ello `npm run test` y `npm run test:run` no pueden iniciar. La alternativa ejecutada es `node .\\node_modules\\vitest\\vitest.mjs run`; no se ha reinstalado ni modificado dependencias.
- Tarea posterior: revisar el aviso de Vite sobre un chunk de mas de 500 kB; no se ha aumentado su limite para ocultarlo.

## Fase 1A — base de roles y separacion de accesos

- Se creo documentacion base desde el encargo recibido, no desde la especificacion v1.1 ausente: alcance, hoja de ruta y seguridad/permisos.
- La aplicacion resuelve una membresia antes de habilitar servicios comerciales. Solo `owner` y `admin` cargan presupuestos y configuracion; `employee` entra en un area minima con “Fichaje pendiente de activar”. Roles legacy `member`, desconocidos, inactivos, sin membresia o varias organizaciones quedan denegados o pendientes de seleccion explicita.
- Se preparo `supabase/sql-drafts/roles_y_aislamiento_fase_1a.sql`. No se aplico: la CLI de Supabase no esta disponible y la seguridad de base de datos queda pendiente de verificacion en instancia local aislada.
- El borrador no reclasifica miembros existentes, plantea denegacion por defecto para empleados sobre datos comerciales y documenta el endurecimiento pendiente de RLS, RPC, bootstrap, trigger de altas y Storage.
- Vitest sigue sin lanzador Windows tras `npm rebuild vitest --ignore-scripts --bin-links=true`; se conserva la alternativa documentada. La siguiente fase propuesta es 1B: seleccion explicita de organizacion y flujo autorizado de altas, sin ejecutarla.
- Pruebas ejecutadas: `node .\\node_modules\\vitest\\vitest.mjs run` correcto (21 archivos, 163 pruebas), `npm run lint` correcto, `npm run build` correcto y `git diff --check` correcto. `npm run test:run` sigue bloqueado antes de ejecutar pruebas por la ausencia de `vitest.cmd`.
- Las pruebas SQL locales no se ejecutaron: no hay CLI de Supabase y Docker no pudo conectar con su daemon. Seguridad de base de datos pendiente de verificacion.

## Fase 1B — trabajadores (demo local)

- Implementada una demo aislada en memoria: `npm run demo:workers` y abrir `http://127.0.0.1:5173/demo.html`. No inicializa Supabase, Auth, Storage ni usa sesiones o localStorage; sus datos ficticios se reinician al recargar.
- Se añadieron normalización y validación de formato/letra DNI/NIE. La fuente es el Ministerio del Interior; comprobar formato no acredita identidad.
- El borrador SQL `trabajadores_fase_1b.sql` no se aplicó. Seguridad de base de datos pendiente de verificación SQL local.
- Revisión de cierre: el flujo normal incorpora la sección Trabajadores con “Integración pendiente”; la demo sigue siendo exclusivamente ficticia y en memoria. No se ha realizado validación SQL/RLS ni revisión visual automatizada completa.
- Corrección local aplicada desde `PRITECA_1B_Correcciones_Locales_v1.zip`: verificador de solo lectura con 25 archivos y 0 conflictos; se integraron dominio, repositorio protegido, componentes, guard de demo y pruebas Node.
- Revisión visual real de la demo: comprobados detalle, edición descartada con diálogo de cambios sin guardar, archivo con motivo obligatorio, error de motivo vacío y cancelación. Se detectó un defecto pendiente durante recuperación: tras confirmar la recuperación, el texto del motivo aparece en el filtro de búsqueda y el listado queda sin resultados. La fase 1B no está cerrada hasta corregir y repetir esta prueba.
- Revisión posterior del supuesto defecto de recuperación: no se reprodujo usando controles semánticos. El diálogo nativo abrió como modal, el foco inicial estuvo en `archive-reason`, el motivo se escribió y quedó en el textarea, el buscador permaneció vacío tras confirmar y el historial registró archivo y recuperación con motivos distintos. El informe anterior procedía de una interacción de prueba con objetivo incorrecto, no de una llamada de la aplicación a `setQuery`.
- Vista móvil emulada a 390×844: listado y formulario sin desbordamiento horizontal; no equivale a una prueba en teléfono físico. Consola del navegador sin errores o violaciones CSP. La herramienta disponible no permite interceptar/bloquear requests en tiempo real, por lo que queda pendiente una comprobación de red con instrumentation que cubra fetch/XHR/WebSocket.
- Fase 1B local verificada. La integración remota y la seguridad de base de datos siguen pendientes.


## 2026-11-12 - Parche correctivo preparado sobre copia del ZIP

- Se corrigen contratos de edición, aislamiento por organización, validación, idempotencia, revisión e historial del adaptador de trabajadores en memoria.
- Se escriben formularios/listado/historial reutilizables, motivos de archivo/recuperación y protección de cambios no guardados.
- Se endurece la entrada de demo y se completa su HTML. Los borradores SQL se marcan INCOMPLETOS/NO EJECUTAR.
- Ejecutado en la copia de revisión: 38 pruebas Node correctas, comprobaciones de sintaxis y viewport HTML de 393 px.
- Pendiente: integrar en la carpeta local si no existen conflictos, suite completa, lint/build, UI React y red real en navegador, implementación y pruebas SQL/RLS. No se ha tocado Supabase.
- Esta entrada no certifica el estado actual del ordenador del usuario ni cierra la fase. Ver docs/REVISION-CORRECTIVA-1B.md.

## 2026-11-13 - Fase 1C.1, seguridad SQL local

- Se anadio la CLI oficial `supabase` como dependencia de desarrollo exacta `3.1.0`. No se actualizaron otras dependencias de forma deliberada.
- Se creo `supabase/config.toml` para la instancia local aislada `priteca-db-tests`, con puertos locales 55420--55429 para no reutilizar la otra pila Docker presente. No se ejecuto `login`, `link`, `--remote` ni ninguna operacion contra Supabase alojado.
- La nueva migracion `20261113102152_phase_1c_roles_workers_security.sql` hace efectivos los roles activos (`owner`, `admin`, `employee`, `member`), limita los datos comerciales y trabajadores a owner/admin, mantiene a employee fuera de datos comerciales y a member/inactivo sin acceso, y protege el ultimo owner activo.
- Se implementaron `workers` y `worker_audit_log`, con archivo/recuperacion auditados, sin DELETE para `authenticated` y sin reasignacion de organizacion o identidad desde una actualizacion de ficha. El trigger de alta de Auth queda limitado a crear el perfil; no crea empresa ni membresia automaticamente.
- La base local se reconstruyo con `supabase db reset --no-seed` y `supabase/tests/phase1c_security.sql` finalizo `phase1c_security: OK`. Las aserciones de acceso se ejecutaron bajo el rol `authenticated` con identidades ficticias, no como `postgres` ni `service_role`.
- Regresiones reales: 38 pruebas Node, 201 pruebas Vitest, lint, build normal y `git diff --check` correctos. `npm run build -- --mode local-demo` fue rechazado como se esperaba. El aviso de chunk mayor de 500 kB permanece como tarea posterior.
- Limites: no se han probado RLS, concurrencia ni Storage contra un proyecto remoto; tampoco se ha conectado la interfaz a trabajadores ni se ha realizado una prueba de concurrencia con dos sesiones independientes. La carpeta `supabase/.temp` ya contenia una referencia de proyecto previa y no se modifico.

## 2026-11-13 - Fase 1C.1, bloqueo de aislamiento de red

- Se consulto la ayuda de `supabase@3.1.0` y la documentacion oficial vigente. La CLI admite `--network-id` y Supabase recomienda una red Docker con `com.docker.network.bridge.host_binding_ipv4=127.0.0.1`.
- Se detuvo solo `priteca-db-tests` conservando sus volumenes, se creo la red `priteca-db-tests-loopback` con esa opcion y se arranco la misma instancia con `npx supabase start --network-id priteca-db-tests-loopback`.
- Comprobacion real posterior: Docker Desktop siguio publicando API, PostgreSQL, Studio, Mailpit y Analytics como `0.0.0.0` y `[::]`. La red tenia la opcion solicitada, pero no limito las publicaciones en este entorno Windows/Docker Desktop.
- Por seguridad, se detuvo de nuevo solo `priteca-db-tests` con `npx supabase stop --project-id priteca-db-tests`, sin `--no-backup`, sin prune y sin borrar volumenes. La red restringida y los volumenes quedan preservados.
- No se continuaron Storage, bootstrap ni pruebas de concurrencia nuevas porque requieren levantar la API local y no se puede afirmar que quede limitada a loopback. No se modificaron firewall, configuracion global Docker, Supabase remoto ni credenciales.
- Para reintentar una vez resuelto el comportamiento de Docker Desktop: `npx supabase start --network-id priteca-db-tests-loopback`; se debe volver a inspeccionar todas las publicaciones antes de ejecutar pruebas. No se considera suficiente acceder mediante `localhost`.

## 2026-11-13 - Comprobacion tras activar Docker Desktop “Localhost by default”

- Se conservaron los tres volumenes de `priteca-db-tests` y su red `priteca-db-tests-loopback`; no se uso reset, prune ni se modificaron otros proyectos.
- La instancia se arranco con `npx supabase start --network-id priteca-db-tests-loopback --ignore-health-check`. La publicacion Docker siguio mostrando `0.0.0.0` y `[::]` en API (55421), PostgreSQL (55422), Studio (55423), Mailpit (55424) y Analytics (55427).
- Windows confirmo la discrepancia relevante: cada puerto respondia por IPv4/IPv6 loopback y tenia listeners `::1`, pero tambien un listener `::`. Este ultimo es una escucha IPv6 no restringida a loopback; por ello no se considera aislada, aunque `localhost` funcione.
- No se ha probado desde otro equipo y no se afirma esa comprobacion. La ausencia de escucha externa se verifico solo despues de detener la instancia: `npx supabase stop --project-id priteca-db-tests` dejo cero listeners en esos puertos y preservo los volumenes.
- Storage, bootstrap y concurrencia permanecen pendientes hasta disponer de una publicacion realmente limitada a loopback, sin modificar firewall ni configuracion global.

## 2026-11-13 - Pruebas SQL offline sin puertos

- Se identifico y copio el volumen detenido `supabase_db_priteca-db-tests` (PostgreSQL 17, imagen local exacta `public.ecr.aws/supabase/postgres:17.6.1.147`) a `priteca-sql-tests-offline-data` mediante montaje de origen solo lectura y `cp -a`, preservando el clúster completo, `pg_wal` y configuracion.
- El auxiliar `priteca-sql-tests-offline` uso la misma imagen, el volumen copiado, `NetworkMode=none`, cero `PortBindings`, `PublishAllPorts=false` y reinicio `no`. Windows no mostro listeners nuevos; las pruebas se ejecutaron con `docker exec` por socket interno.
- `phase1c_security.sql` se repitio correctamente en la copia. La preparacion administrativa solo uso UUID ficticios; las aserciones de RLS siguieron bajo `authenticated`.
- Se anadio `20261113105649_phase_1c_bootstrap_storage_hardening.sql` y se aplico solo a la copia offline: revoca bootstrap a `anon` y `authenticated`, sustituye las politicas de `company-assets` por cuatro politicas owner/admin de ruta validada y revoca UPDATE/DELETE del historial para `authenticated`. Las ACL efectivas se comprobaron.
- Pendiente: pruebas HTTP de Storage, pruebas reales de concurrencia con dos procesos psql y reconstruccion total con la ultima migracion. El auxiliar se detiene al finalizar; el volumen de copia se conserva para reanudar.

## 2026-11-13 - ACL y membresias, pruebas de comportamiento offline

- Nueva migracion `20261113112928_phase_1c_acl_membership_hardening.sql`: revoca privilegios sobrantes, incluido DELETE/TRUNCATE de trabajadores, conserva solo SELECT/INSERT/UPDATE de trabajadores y SELECT de auditoria para `authenticated`, y separa las politicas de trabajadores por operacion.
- La lectura de membresias se limito: owner/admin activos leen las filas de su organizacion; employee activo solo su propia fila.
- `phase1c_acl_membership.sql` paso en `priteca-sql-tests-offline` con `NetworkMode=none` y cero puertos: ACL denegadas, identidad employee y lectura propia, denegacion de trabajadores a employee, lectura administrativa, actualizacion de trabajador con actor de auditoria y DELETE denegado con ficha conservada.
- Pendiente de este bloque: escenarios completos anon/inactivo/B, intento directo sobre cada operacion de auditoria, truncado comportamental y segunda persona employee; no se marcan como comprobados.

## 2026-11-13 - Cierre de escenarios ACL offline

- `phase1c_acl_membership.sql` finalizo con salida 0 y `phase1c_acl_membership: OK` en `priteca-sql-tests-offline`; antes del arranque se verificaron `NetworkMode=none`, cero puertos y el volumen de copia exclusivo.
- Fixtures ficticios: A con owner, admin, dos employees e inactivo; B con owner, admin, trabajador e historial. Los bloques de aplicacion verifican `current_user` y `auth.uid()`.
- Anon e inactivo no leen negocio; ambos employees solo ven su propia membresia. A no ve ni modifica trabajador/auditoria B; el owner B si ve su trabajador.
- Owner/admin no pueden modificar directamente el historial; una actualizacion legitima de worker por admin crea el evento con actor de sesion. Los intentos de borrado indirecto de la organizacion no borran las filas protegidas.
- Pendientes fuera de este cierre: concurrencia real, contrato SQL completo de trabajadores, numeracion de presupuestos y Storage HTTP.

## Requisitos funcionales y UX de fichaje

- Se documenta `PRITECA-FICHAJE-UX-Y-FASES.md`: condición de trabajador independiente de permisos administrativos, fichaje móvil de hasta dos pulsaciones, historial personal y correcciones trazables sin sobrescribir originales.
- Daniel y Alexis son casos de uso de cuenta con doble condición, no reglas codificadas por nombre.
- No se implementó ni simuló fichaje persistido. La demo de trabajadores sigue siendo memoria con datos ficticios; contratos, nóminas, obras e informes continúan sin implementar.
- La fase de integridad, numeración y concurrencia mantiene prioridad antes de conectar interfaz de fichaje.

## Diseño de vacaciones, permisos, ausencias e incidencias

- Se amplía `PRITECA-FICHAJE-UX-Y-FASES.md` con solicitudes, saldo por movimientos, calendarios, incidencias de fichaje y circuito anti-autoaprobación para cuentas con doble condición administrativa/trabajador.
- Inspección previa: no hay tablas ni interfaz persistida para estos módulos; solo existe la demo local de trabajadores. Por ello no se marca ninguna función como implementada ni se crean fichajes ficticios.
- Se mantienen como prioridad las pruebas de integridad, numeración y concurrencia; las nuevas fases se planifican después de esos cierres y antes de documentación salarial sensible.

## Fase 1D — guardado general con revisión (parcial)

- Aplicadas en la copia offline las migraciones de cadena controlada y campos editables. `phase1d_worker_general.sql` finalizó con salida 0: admin autenticado guarda un patch permitido, conserva campos omitidos, vacía un opcional, incrementa una revisión, crea una auditoría con el actor de sesión y rechaza revisión antigua, UPDATE directo, patch vacío y campo protegido.
- La prueba se ejecutó dentro de transacción y revirtió sus datos ficticios. No equivale todavía al cierre de 1D: faltan concurrencia de la entrada general, los nueve campos como casos individuales, identidades denegadas, regresión ACL/1C y reconstrucción limpia offline.

- Repetición posterior de `phase1d_worker_general.sql`: salida 0 y `phase1d_worker_general: OK`. El guardado parcial de teléfono conserva los demás campos de negocio; el conflicto de revisión conserva el teléfono confirmado `600654321`, la revisión vigente y el historial dentro de la transacción de prueba.

### Fase 1D — validación JSON, autorización y concurrencia (14-11-2026)

- Aplicadas y verificadas sólo en la copia PostgreSQL offline las migraciones incrementales `20261114111352_phase_1d_worker_document_validation.sql`, `20261114111534_phase_1d_worker_document_validation_fix.sql` y `20261114111922_phase_1d_worker_authorization_before_document_validation.sql`. La implementación privada conserva propietario `priteca_worker_writer`, `SECURITY DEFINER`, `search_path` fijo, ausencia de `CREATE` temporal y `authenticated` continúa sin `UPDATE` directo sobre `workers`.
- `phase1d_worker_negatives.sql` terminó con salida 0 y `phase1d_worker_negatives: OK`. Comprueba tipos JSON escalares/containers, fecha inválida, null obligatorio, null opcional que sí vacía el dato, patch vacío, claves protegidas/desconocidas, documento duplicado y checksum DNI inválido; cada rechazo contrasta ficha completa, revisión e historial dentro de una transacción revertida.
- `phase1d_worker_roles.sql` terminó con salida 0 y `phase1d_worker_roles: OK`. Owner y admin activos escriben sólo su organización; employee, miembro inactivo, admin de otra organización y anon quedan denegados. También confirma que `UPDATE` directo no elude la revisión.
- `phase1d_worker_concurrency.ps1` terminó con salida 0. En dos escenarios realmente solapados (mismo campo y campos distintos), A confirmó y B finalizó con SQLSTATE `40001`; una tercera conexión leyó revisión `2`, sólo el cambio de A y dos auditorías (alta del fixture y una modificación). Los PID de ambas conexiones se comprobaron desde cada sesión y B seguía en ejecución mientras A mantenía el bloqueo asesor transaccional.
- Regresión 1C: no cerrada. `phase1c_security.sql` terminó 3 al reutilizar fixtures persistentes (`auth.users` duplicado); `phase1c_acl_membership.sql` terminó 3 en la expectativa desactualizada de lectura de trabajador B y todavía contiene positivos de `UPDATE` directo incompatibles con el contrato controlado. Deben hacerse idempotentes y adaptar únicamente los positivos a `update_worker_with_revision`, conservando las denegaciones directas.
- Pendiente para cerrar 1D: regresión 1C adaptada y ejecutada, reconstrucción limpia desde una base Supabase auténtica y revisión final de la numeración de expedientes. No se implementaron fichaje, vacaciones ni interfaz.

### Fase 1D — regresión 1C y reconstrucción limpia (14-11-2026)

- Se hicieron reproducibles `phase1c_security.sql` (8 aserciones) y `phase1c_acl_membership.sql` (27 aserciones): fixtures ficticios con `ON CONFLICT`, consultas acotadas por organización y instantáneas de auditoría, sin borrar datos existentes. Las modificaciones positivas usan `public.update_worker_with_revision`; las rutas de `UPDATE` directo continúan como casos de denegación.
- Ambas suites pasaron dos ejecuciones consecutivas en `priteca-sql-tests-offline`: seguridad `0/0` y ACL/membresías `0/0`. También volvieron a pasar `phase1d_worker_general.sql`, `phase1d_worker_negatives.sql` y `phase1d_worker_roles.sql`, todos con salida `0`.
- Permisos efectivos comprobados: `priteca_worker_writer` es `NOLOGIN`, `NOSUPERUSER`, `NOCREATEROLE`, `NOBYPASSRLS`, no conserva `CREATE` en `priteca_private`; `authenticated` no tiene `UPDATE` directo. `anon` no ejecuta ni la entrada pública ni la implementación privada. El acceso privado de `authenticated` sigue sujeto a la misma identidad, organización y revisión; la prueba employee confirma rechazo `40001`.
- Reconstrucción limpia: creada una base nueva `priteca-sql-tests-rebuild` en el volumen independiente `priteca-sql-tests-rebuild-data`, red `none` y sin puertos. Las migraciones `20260719000000_initial_schema.sql` se aplicaron; `20260719190000_release_1_business_data.sql` falló con salida `3` en `relation "storage.buckets" does not exist`. La imagen PostgreSQL oficial contiene `auth.users`, pero no inicializa el esquema Storage de la pila Supabase completa. No se simuló esa tabla ni se declaró reconstrucción superada.
- Fase 1D permanece abierta exclusivamente por la reconstrucción limpia desde una línea base Supabase completa compatible. Numeración de presupuestos sigue siendo una tarea independiente. No se implementaron fichaje, vacaciones ni interfaz.

### Fase 1D — reconstrucción limpia y cierre offline (15-11-2026)

- Línea base utilizada: Supabase CLI local `3.1.0`, imagen oficial `public.ecr.aws/supabase/postgres:17.6.1.166` e imagen oficial `public.ecr.aws/supabase/storage-api:v1.71.0`, todas ya disponibles localmente. El contenedor `priteca-sql-tests-rebuild4` y el volumen `priteca-sql-tests-rebuild4-data` fueron independientes de la copia de trabajo, con `NetworkMode=none`, cero puertos publicados y sin red externa.
- El inicializador oficial PostgreSQL creó roles, Auth y esquemas de plataforma. Después se aplicaron, en orden numérico, las migraciones tenant oficiales incluidas en Storage API con `storage.install_roles=false`, usando `supabase_admin`, que ya es el administrador de plataforma previsto por esa base. Esto instaló `storage.buckets`, `storage.objects`, funciones y RLS reales; no se creó ninguna tabla parcial ni se relajaron permisos.
- Se aplicaron cronológicamente todas las migraciones PRITECA, desde `20260719000000_initial_schema.sql` hasta `20261114111922_phase_1d_worker_authorization_before_document_validation.sql`, con salida 0. La dependencia Storage de `20260719190000_release_1_business_data.sql` quedó satisfecha por la base oficial.
- Todas las suites pasaron sobre la reconstrucción: `phase1c_security.sql`, `phase1c_acl_membership.sql`, `phase1d_worker_general.sql`, `phase1d_worker_negatives.sql`, `phase1d_worker_roles.sql` y `phase1d_worker_concurrency.ps1`, todas salida 0. El coordinador se dirigió explícitamente al contenedor reconstruido y confirmó en ambos escenarios una confirmación, un conflicto `40001`, revisión final 2 y una única auditoría de modificación.
- **Fase 1D completada en PostgreSQL offline.** Este cierre no valida producción, servicios remotos, Storage HTTP, interfaz de fichaje ni numeración de presupuestos; esos ámbitos siguen pendientes e independientes.

### Fase 1E — integración de trabajadores con persistencia (18-11-2026)

- Se sustituyó la pantalla de integración pendiente por el espacio de trabajadores ya existente, reutilizando sus filtros, edición responsive, aviso de cambios sin guardar e historial. La demo sigue siendo una entrada separada en memoria y continúa señalándose explícitamente como tal.
- Se añadió `src/services/workers/supabaseWorkerRepository.js`: lista y ficha se limitan a `organization_id` de la membresía resuelta; el alta usa `INSERT` normal sujeto a RLS; la edición proyecta solamente los nueve campos autorizados y llama a `public.update_worker_with_revision(p_worker_id, p_expected_revision, p_changes)`. No reenvía organización, identidad, estado, revisión, metadatos de archivo ni otros campos protegidos.
- La capa traduce conflicto `40001`, validación `22023`, duplicado `23505`, denegación `42501`, ficha no accesible y fallo de conexión a mensajes específicos. Ante conflicto, el formulario conserva el borrador para que se pueda refrescar antes de decidir; no reintenta ni sobrescribe automáticamente.
- El historial persistente se consulta en `worker_audit_log` solo para administradores autorizados por las políticas ya verificadas. No se expone actor como un parámetro del cliente y no se usan `service_role`, secretos ni credenciales administrativas en el navegador.
- Archivo y recuperación permanecen sin conectar en modo persistente: el esquema actual no tiene una operación pública autorizada que aplique motivo, revisión y auditoría para esas transiciones. La interfaz los informa como pendientes en vez de intentar un `UPDATE` directo. El estado sigue siendo editable únicamente mediante una operación futura específica y probada.
- Pruebas locales de servicio: `npm run test:run` y `node .\\node_modules\\vitest\\vitest.mjs run` pasaron con 26 archivos y 206 pruebas; incluyen mapeo de filas, payload de alta, proyección cerrada de cambios y llamada RPC con revisión. `npm run lint`, `npm run build` y `git diff --check` pasaron. El build mantiene el aviso preexistente de chunk superior a 500 kB; no se aumentó su límite.
- No se hizo prueba extremo a extremo en navegador ni se accedió a Supabase remoto. La consulta no destructiva de Docker desde esta sesión falló al abrir `//./pipe/dockerDesktopLinuxEngine`; por tanto no hay API/Auth local verificable disponible para React. La copia PostgreSQL offline de 1D no publica HTTP por diseño y no sustituye una pila Supabase local. Siguiente paso: disponer de una pila local autenticada y aislada, con API publicada solo en loopback y usuarios ficticios, para comprobar alta, guardado, recarga e historial desde el navegador.

### Fase 1E — diagnóstico de entorno de integración y móvil (18-11-2026)

- Docker Desktop estaba detenido: el cliente `29.7.2` no encontraba `//./pipe/dockerDesktopLinuxEngine`. Se solicitó su arranque normal mediante la aplicación instalada; el motor Linux quedó disponible (`Server=29.7.2`, `linux/amd64`). No se cambió ninguna configuración de Docker Desktop, red, imagen, volumen ni credencial.
- Se inspeccionaron sin arrancar las copias PRITECA. `priteca-sql-tests-offline` monta exclusivamente `priteca-sql-tests-offline-data`; `priteca-sql-tests-rebuild4` monta exclusivamente `priteca-sql-tests-rebuild4-data`. Ambas mantienen `NetworkMode=none`, `PortBindings={}` y `PublishAllPorts=false`. Todas las copias anteriores siguen detenidas y conservadas.
- Existe una pila Supabase activa de otro proyecto (`job-search-automation`) con publicaciones en todas las interfaces. Está fuera del alcance y no se ha utilizado ni modificado. No hay una pila PRITECA con Auth y API REST disponible para React.
- `.env.local` contiene URL y clave pública configuradas, pero su URL no es loopback. Sus valores no se han mostrado ni utilizado, pues hacerlo habría podido conectar con un servicio remoto.
- La prueba E2E React queda **NO EJECUTADA**: la base offline de 1D está deliberadamente sin red ni HTTP y no puede sustituir a Auth/API. No se afirma alta, guardado, recarga, historial, conflicto entre sesiones ni denegación de empleado desde navegador.
- Plan pendiente de autorización para E2E local: crear una instancia Supabase nueva e independiente para integración, con volumen y proyecto Docker propios, datos/identidades ficticios y las migraciones PRITECA aplicadas desde cero; exponer exclusivamente API/Auth de esa instancia en `127.0.0.1` mediante una red Docker con enlace de host explícitamente loopback; crear un archivo local de entorno no versionado con URL loopback y solamente la clave pública local; ejecutar Vite contra ese entorno y las pruebas de owner/admin/employee descritas para 1E. Antes de realizarlo hay que autorizar la creación de recursos, las publicaciones loopback y, si faltan, las descargas de imágenes oficiales. No se reutilizarán las copias offline ni la pila de otro proyecto.
- Revisión estática Mobile First de trabajadores: a partir de 760 px se usan tarjetas en lugar de tabla, los formularios pasan a una columna y los controles tienen altura mínima de 44 px. La comprobación visual real a 320, 375, 390, 430 px, tablet y escritorio sigue **NO EJECUTADA**, porque no se arrancó un servidor web local sin autorización para publicar loopback. No hay capturas que presentar.

### Fase 1E — intento controlado de pila E2E y bloqueo (18-11-2026)

- Se verificó la CLI local `supabase@3.1.0` con telemetría desactivada y se consultó la ayuda de `start`. La documentación oficial vigente confirma que la CLI v3 opera localmente por defecto y permite `--workdir` y `--network-id`; no se ejecutó `login`, `link` ni ninguna operación alojada.
- Se creó el directorio aislado `.local/priteca-e2e/supabase/config.toml` con `project_id` y puertos distintos, y la red independiente `priteca-integration-e2e-net` con `com.docker.network.bridge.host_binding_ipv4=127.0.0.1` e IPv6 desactivado. Las copias `offline` y `rebuild4` no fueron arrancadas ni alteradas.
- **Incidente y contención:** al ejecutar `supabase start` con servicios no necesarios excluidos, la CLI intentó descargar imágenes más recientes de PostgreSQL, Auth, PostgREST y Storage pese a que había imágenes Supabase locales. Esto incumplía la restricción de no descargar imágenes; el flujo se interrumpió al observarlo. El arranque parcial creó únicamente `supabase_db_priteca-integration-e2e` y su volumen homónimo.
- Además, la publicación que creó la CLI para ese contenedor fue `HostIp=""`, visible en Docker como `0.0.0.0:55442` y `[::]:55442`, no un enlace exclusivo a loopback. Se detuvo inmediatamente **solo** `supabase_db_priteca-integration-e2e`; su volumen y la red nueva se conservan para análisis, sin borrar ni modificar recursos ajenos. No se aplicaron migraciones, fixtures ni se conectó React.
- Resultado E2E: **NO EJECUTADO** para login, listado, alta, edición, recarga, auditoría, conflicto de revisión, RLS por roles, persistencia PostgreSQL y error de conexión. Resultado visual móvil: **NO EJECUTADO** para 360×800, 375×812, 390×844 y 430×932; no se generaron capturas ni se modificó CSS porque no había una aplicación persistente local segura que inspeccionar.
- Bloqueo para cerrar 1E: se requiere una autorización o procedimiento que permita fijar versiones de imágenes ya locales y publicar explícitamente cada puerto con `127.0.0.1:host:container` (por ejemplo mediante una composición local revisada), sin delegar el bind en `supabase start`. Antes de reintentar deben definirse los componentes y versiones exactos, las variables ficticias de Auth/Kong y el mecanismo reproducible de línea base/migraciones. Hasta entonces la fase no puede aprobarse.
- Regresiones no E2E después de la contención: `npm run test:run` pasó (26 archivos, 206 pruebas), `npm run lint` pasó, `npm run build` pasó y `git diff --check` pasó, todos con salida 0. El build conserva el aviso conocido de chunk superior a 500 kB; no se modificó su límite.

### Fase 1E — Docker Compose aislado y bloqueo de conectividad (18-11-2026)

- Auditoría de imágenes locales: PostgreSQL `public.ecr.aws/supabase/postgres:17.11.0.018@sha256:7c31363a3f7434ff14945f1b8a4880e6eca8b362e197e88b87c476c77aa3cf8c`; GoTrue `v2.197.0@sha256:1736a63078f5922b198c4cbe50f80ab9a2d3b54fe8b7b6cfb2e9dc5dbbc12c6b`; PostgREST `v16.5@sha256:1347d7552b88f17832912c06afbf7c43209af6eeeb60834b04aae12c9bd9d5cc`; Kong `2.8.1@sha256:1b53405d8680a09d6f44494b7990bf7da2ea43f84a258c59717d4539abf09f6d`; y Storage API `v1.90.1@sha256:b2a04ca607b6cfdeafc47f5fa8cc22fc386d40cc25e7f11bbfda65954f3ae949`. Se comprobó dentro de la imagen Storage, sin red, la existencia de sus migraciones oficiales tenant.
- Se añadieron `.local/priteca-e2e/compose.yaml` y `kong.yml`. La composición declara `pull_policy: never` en todos los servicios, usa imágenes por digest, un volumen nuevo `priteca-e2e-compose-db-data`, red propia `priteca-e2e-compose-net` marcada `internal`, y solo Kong declara `127.0.0.1:55441:8000`. PostgreSQL, Auth y PostgREST no declaran puertos. `docker compose config` validó la composición y sus imágenes sin iniciar nada.
- Bootstrap comprobado dentro de la base E2E: el inicializador oficial creó los roles `supabase_admin`, `supabase_auth_admin` y `authenticator`; se configuraron credenciales ficticias internas como parte exclusiva de esa base. Auth, PostgREST y Kong llegaron a estar `Up` y saludables en la red interna. No se aplicaron migraciones PRITECA, migraciones Storage, fixtures ni operaciones de la aplicación porque el acceso HTTP no superó la validación de red.
- Validación de publicación: con una red no interna, Docker Desktop publicó `[::]:55441` aunque Compose declaraba `127.0.0.1`, por lo que se detuvo la pila de inmediato. Con la red interna de la composición, Docker no creó ningún listener Windows en 55441 (`NO_WINDOWS_LISTENER`) y `curl http://127.0.0.1:55441/rest/v1/` terminó con salida 7. Es decir, no hay simultáneamente aislamiento requerido y un gateway accesible desde el navegador en esta configuración de Docker Desktop.
- Los cuatro contenedores de Compose E2E están detenidos; se conservan el volumen y la red para diagnóstico. También se detuvieron los cinco contenedores parciales creados previamente por la CLI, incluido Kong que mantenía la publicación wildcard; el puerto 55441 terminó sin listener. `offline` y `rebuild4` siguen detenidos con `network=none` y sin puertos.
- Resultado de las diez pruebas E2E requeridas y de las cuatro pruebas móviles: **NO EJECUTADO**, porque no existe endpoint HTTP local seguro al que el navegador pueda conectarse. No hay capturas ni correcciones visuales atribuibles a 1E. La composición demuestra compatibilidad de arranque interno, no persistencia real desde React.
- Bloqueo vigente para aprobar 1E: se necesita una solución de publicación loopback de Docker Desktop que no cree el listener `[::]`, o una autorización explícita para otro mecanismo de aislamiento del host. Solo después se pueden aplicar la línea base Storage y migraciones PRITECA, crear identidades ficticias y ejecutar E2E real. No se iniciará 2A mientras esta comprobación permanezca pendiente.

### Fase 1E — alternativa E2E íntegramente privada en Docker (18-11-2026)

- Se adaptó exclusivamente `.local/priteca-e2e/compose.yaml`: la red `priteca-e2e-compose-net` permanece con `internal: true` y se retiró la única publicación `ports` de Kong. Todos los servicios conservan `pull_policy: never`, imágenes fijadas por digest, volumen propio y no usan `network_mode: host`, `host.docker.internal` ni redes de otros proyectos.
- Validación no destructiva: `docker compose -f .local/priteca-e2e/compose.yaml config --quiet` terminó con salida `0`; los cuatro contenedores de esa composición (`db`, `auth`, `rest`, `kong`) están detenidos, no hay contenedor E2E en ejecución y Windows no tiene listener en `55441`. No se arrancó ni modificó `offline`, `rebuild4`, la pila de otro proyecto ni el volumen original.
- Inventario de ejecución E2E: las imágenes locales disponibles cubren PostgreSQL, GoTrue, PostgREST, Kong y Storage API, pero no existe ninguna imagen local de Node.js, Chromium, Playwright, Puppeteer ni navegador equivalente. El repositorio tampoco contiene `playwright`, `@playwright/test` ni `puppeteer` en `node_modules` o `package.json`; sus scripts son Vite/Vitest, no un runner de navegador.
- Por tanto, la arquitectura privada de datos es válida, pero no puede ejecutar las dos capas obligatorias restantes sin descargas: (1) una imagen Node fijada y compatible con el Node del proyecto para servir React/Vite dentro de la red privada; y (2) una imagen de navegador automatizado con Chromium junto con el paquete de runner de la misma versión. El host usa Node `v24.15.0` y npm `11.12.1`, pero el proyecto no declara `engines` ni un runner de navegador. No se inventó una versión: el inventario local no contiene un candidato Node/Chromium/Playwright que pueda fijarse honestamente. La elección de ambos artefactos debe aprobarse como un par versionado antes de descargarlos.
- **E2E React, persistencia por navegador y capturas 360×800, 375×812, 390×844 y 430×932: NO EJECUTADOS.** Tampoco se aplicaron migraciones PRITECA, Storage, fixtures ni usuarios a esta pila incompleta: no se presentan pruebas de servicio como E2E. La fase 1E permanece **BLOQUEADA** por esos componentes locales faltantes.

### Fase 1E — E2E privado con Playwright (19-11-2026)

- Se autorizó e instaló exclusivamente `@playwright/test@1.64.1` como dependencia de desarrollo exacta. La imagen oficial usada es `mcr.microsoft.com/playwright:v1.64.1-noble@sha256:2f05f8a734509a7b3f26a912639488ee08f58a7b292d14d62271bcff9038768f`; integra Node `v26.13.0`. No se descargaron imágenes Node adicionales, ni se ejecutó `npm audit fix`.
- `.local/priteca-e2e/compose.yaml` conserva la red `internal: true`, servicios separados DB/Auth/PostgREST/Kong, imágenes fijadas por digest y `pull_policy: never`. El runner Playwright sirve el build React desde dentro de esa misma red; no hay `ports`, `host network`, `host.docker.internal`, redes de otros proyectos ni listeners Windows. Las copias `offline` y `rebuild4` no se modificaron.
- Se inicializó en el volumen E2E la línea base real de Auth/roles de PostgreSQL, las migraciones tenant oficiales de Storage API `v1.90.1` hasta `0046-buckets-objects-grants.sql`, y todas las migraciones PRITECA hasta `20261114111922_phase_1d_worker_authorization_before_document_validation.sql`. La migración tenant `0047-iceberg-table-metadata.sql` no es compatible con esta base aislada porque falta `iceberg_namespaces`; Storage HTTP/funcionalidad Iceberg no forma parte del módulo de trabajadores ni se declara verificada.
- Se generaron únicamente fixtures ficticios: owner, admin, employee y owner de otra organización, dos organizaciones y tres trabajadores. La preparación administrativa no cuenta como prueba de permisos: las acciones E2E se ejecutan con sesiones reales emitidas por GoTrue a través de Kong y PostgREST, con las políticas RLS aplicadas.
- `docker compose -f .local/priteca-e2e/compose.yaml --profile e2e run --rm e2e npm run test:e2e` terminó con salida `0`: 8/8 pruebas Playwright. Confirma login y logout, alta y edición de trabajador, recarga con persistencia PostgreSQL, historial/auditoría, denegación de panel a employee, aislamiento de la organización B, conflicto de revisión entre owner/admin con borradores de la misma revisión y preservación del borrador, además de respuesta recuperable ante gateway `503`.
- Verificación posterior en PostgreSQL E2E: `E2E-UI-001` terminó con teléfono `600444445`, revisión `2` y exactamente los eventos `created` y `updated` con actor owner; la ficha base recibió un único evento de modificación con actor owner en el escenario de conflicto, sin evento de éxito del admin rechazado. No se usó `service_role` en React.
- Se añadió un timeout de cuatro segundos en el repositorio de trabajadores para impedir que una consulta HTTP pendiente deje la interfaz indefinidamente en “Cargando fichas”; los errores 502/503/504 se muestran como conexión recuperable. La prueba unitaria correspondiente está incluida.
- Validación móvil real mediante Chromium en `360×800`, `375×812`, `390×844` y `430×932`: 4/4 pasan sin desplazamiento horizontal en la lista de trabajadores. Capturas: `evidence/phase1e-e2e/workers-360x800.png`, `workers-375x812.png`, `workers-390x844.png` y `workers-430x932.png`. La comprobación visual se hizo tras el cierre estable de la navegación lateral.
- Regresiones finales: `npm run test:run` pasó (26 archivos, 207 pruebas), `npm run lint` pasó y `npm run build` pasó. Se mantiene el aviso conocido de chunk superior a 500 kB; no se aumentó el límite. Falta ejecutar el `git diff --check` final tras la documentación.
- Estado de fase: la **persistencia de trabajadores de 1E está verificada E2E en Docker privado**. La fase global queda **PENDIENTE**, no aprobada aún, porque archivo/recuperación siguen sin RPC pública segura y el shell móvil no incorpora todavía la barra inferior nativa de Inicio/Fichar/Calendario/Perfil exigida por el diseño; no se implementó fichaje ni se simuló.

### Fase 1E — cierre funcional y de seguridad (19-11-2026)

- Nueva migración `20261119083528_phase_1e_worker_archive_restore.sql`, aplicada **solo** a `priteca-e2e-db`. Añade `archived_previous_status` y las RPC públicas `archive_worker_with_revision` y `restore_worker_with_revision`. No existe borrado físico: la ficha, sus referencias y su auditoría permanecen. Ambas transiciones exigen motivo de 3–500 caracteres y revisión vigente; archivo guarda el estado previo y recuperación lo restituye.
- La escritura directa de `workers` continúa revocada para `authenticated`. Las implementaciones privadas son `SECURITY DEFINER` porque el rol técnico `priteca_worker_writer` es el único con `UPDATE`; recuperan el actor con `request_actor_id()`, comprueban la pertenencia owner/admin activa en la organización de la ficha y fijan `search_path`. Los wrappers públicos son `SECURITY INVOKER`, se revocaron para `PUBLIC`/`anon` y se concedieron solo a `authenticated`. La auditoría obtiene el actor de sesión y registra una acción `archived` o `recovered` con su motivo.
- Verificación SQL real en E2E: `phase1e_worker_archive_restore.sql` terminó con salida `0` y `phase1e_worker_archive_restore: OK`. Comprueba archivo por owner, recuperación por admin, revisión `+1`, conservación física, exactamente un evento y actor/motivo; rechazos `40001` para revisión desfasada, employee y otra organización; denegación de `UPDATE` directo y de `anon`; y la llamada directa a la implementación privada sin posibilidad de saltar su autorización. Se repitieron `phase1c_security`, `phase1c_acl_membership`, `phase1d_worker_general`, `phase1d_worker_negatives` y `phase1d_worker_roles`, todas con salida `0`.
- Concurrencia real específica: `phase1e_worker_archive_concurrency.ps1` abrió dos conexiones PostgreSQL independientes a `priteca-e2e-db`. La primera confirmó archivo (`AExit=0`); la segunda permaneció esperando y recibió `40001` (`BExit=3`). Una tercera conexión verificó `revision=2`, `status=archived`, un solo evento de archivo y actor owner. Las pruebas previas de navegador también conservan el conflicto de edición owner/admin.
- React ya usa las dos RPC en `supabaseWorkerRepository`, conserva `expectedRevision`, no reenvía organización/rol/estado y muestra error de conexión sin comunicar éxito. Una prueba Playwright fuerza una desconexión real durante archivo y confirma que el diálogo sigue abierto con error y sin estado exitoso.
- Se incorporó una barra inferior exclusiva de móvil para secciones existentes y autorizadas de la administración: Inicio, Nuevo, Trabajadores y Ajustes. Respeta `safe-area-inset-bottom`, reserva espacio al contenido y está ausente en escritorio. No se añadieron rutas ficticias de fichaje/calendario/perfil: esas acciones pertenecen a la fase posterior cuando existan operaciones persistentes y autorizadas.
- E2E real, dentro de la red Docker privada sin puertos Windows: `npm run test:e2e` terminó con salida `0`, 11/11. Incluye login, CRUD y recarga PostgreSQL, historial, RLS empleado/otra organización, conflicto de revisión, archivo/recuperación por RPC, error de red, barra móvil y escritorio. Capturas verificadas: `evidence/phase1e-e2e/workers-360x800.png`, `workers-375x812.png`, `workers-390x844.png`, `workers-430x932.png` y `workers-desktop.png`.
- Regresiones de aplicación: `npm run test:run` pasó con 26 archivos y 208 pruebas; `npm run lint`, `npm run build` y `git diff --check` pasaron con salida `0`. Se mantiene, sin ocultarlo, el aviso conocido de chunk superior a 500 kB. Al terminar se detuvieron únicamente `priteca-e2e-db`, `auth`, `rest` y `kong`; el volumen `priteca-e2e-compose-db-data` y la red interna se conservaron.
- **Estado: FASE 1E: APROBADA en entorno local E2E privado.** Sin validación contra Supabase remoto/producción. Fichaje, calendario, perfil personal, contratos, nóminas y módulos posteriores siguen sin implementar.

### Fase 2A — análisis de alcance (19-11-2026)

- Se revisaron el estado de 1E, la hoja de ruta, la matriz de roles, migraciones/RPC de trabajadores, componentes React y el contrato de experiencia móvil. La fase está definida como modelo SQL de condición de trabajador y fichaje, RLS, auditoría y pruebas; no incluye aún interfaz persistente de fichaje (2B) ni administración/correcciones completas (2C).
- Se detectaron tres decisiones funcionales que cambian el modelo y no están fijadas: quién puede vincular una identidad a `workers.user_id` de forma segura; si 2A implementa sólo la base auditable de correcciones o también sus solicitudes; y la regla de una jornada abierta/zona horaria contractual. La documentación incorpora una propuesta conservadora y sus dependencias en `PRITECA-FICHAJE-UX-Y-FASES.md`.
- No se han creado migraciones ni se han modificado RLS, funciones, UI, Docker o datos de prueba de fase 2A hasta resolver esas decisiones. El módulo de presupuestos, trabajadores y la pila E2E aprobada permanecen intactos.
- **Estado de fase 2A: PENDIENTE DE DEFINICIÓN FUNCIONAL.**

### Fase 2A — persistencia y seguridad de identidad/jornada (20-11-2026)

- Se resolvieron las decisiones funcionales y se implementó exclusivamente el contrato SQL de 2A en `priteca-e2e-db`, la pila local privada sin puertos Windows. No se creó interfaz de fichaje: corresponde a 2B; solicitudes y correcciones administrativas siguen en 2C.
- Migración base `20261120073318_phase_2a_worker_identity_time_tracking.sql`: índice único parcial para `workers.user_id`, auditoría de vínculos, `work_sessions` con una única sesión abierta por trabajador, revisión, marcas `timestamptz` de servidor y eventos de sesión. Las funciones públicas `set_worker_identity_with_revision`, `clock_in_current_worker` y `clock_out_current_worker` son `SECURITY INVOKER`; sus implementaciones privadas controladas resuelven actor con `auth.uid()`, validan organización/membresía protegidas y no aceptan trabajador, organización ni hora del cliente como autoridad.
- Las migraciones incrementales `20261120074246_phase_2a_attendance_auth_access_fix.sql`, `20261120074516_phase_2a_attendance_membership_policy_access_fix.sql`, `20261120074553_phase_2a_attendance_membership_helper_access_fix.sql` y `20261120074625_phase_2a_attendance_open_session_read_fix.sql` corrigen dependencias reales del rol técnico NOLOGIN con Auth y las políticas RLS heredadas. No conceden DML ni capacidad de asumir el rol a `authenticated`/`anon`.
- Prueba SQL reproducible `phase2a_time_tracking.sql`: salida 0 y `phase2a_time_tracking: OK`. Comprueba vínculo owner/admin, cambio/desvinculación auditados con motivo, denegación employee/inactivo/otra organización, unicidad, entrada/salida, doble entrada, salida sin entrada, cruce de medianoche, sesión olvidada abierta, actor, RLS, anon y denegación de DML directo. Usa únicamente fixtures ficticias y `ROLLBACK`.
- Concurrencia real `phase2a_time_tracking_concurrency.ps1`: dos conexiones independientes, ambas PID verificadas; A salida 0 abre una jornada, B salida 0 recibe `open_session_exists`. Verificación de tercera conexión: `1|1|1|1|00000000-0000-0000-0000-000000000106` (una sesión abierta, revisión 1, una auditoría de entrada, una de rechazo y actor correcto).
- Regresiones SQL E2E: `phase1c_security`, `phase1c_acl_membership`, `phase1d_worker_general`, `phase1d_worker_negatives`, `phase1d_worker_roles`, `phase1e_worker_archive_restore` y `phase2a_time_tracking`, todas salida 0/`OK`.
- Regresiones finales: `npm run test:run` salida 0 (26 archivos, 208 tests), `npm run lint` salida 0, `npm run build` salida 0 y `git diff --check` salida 0. `npm run test:e2e` se ejecutó dentro del runner Playwright de la red Docker privada (11 pruebas existentes); no se modificó la interfaz ni se añadieron flujos visuales en 2A. Persiste el aviso conocido de Vite sobre un chunk mayor de 500 kB, sin cambio de límite.
- Seguridad final comprobada: `priteca_attendance_writer` es `NOLOGIN`, `NOSUPERUSER`, `NOBYPASSRLS`, `NOCREATEROLE` y `NOCREATEDB`; ni `authenticated` ni `anon` pueden asumirlo. `authenticated` no tiene `INSERT/UPDATE/DELETE` en `work_sessions` y `anon` no puede ejecutar `clock_in_current_worker`.
- **Estado: FASE 2A: APROBADA en PostgreSQL E2E local privado.** No equivale a una validación en producción. Siguiente fase: 2B, UI móvil persistente de jornada conectada exclusivamente a estas RPC; 2C continúa pendiente para solicitudes y correcciones administrativas.

### Fase 2B — interfaz personal de fichaje (20-11-2026)

- Se añadió una lectura personal mínima con `20261120101311_phase_2b_personal_time_tracking_read.sql`, aplicada solo en `priteca-e2e-db`: las RPC públicas recuperan exclusivamente la ficha activa vinculada a `auth.uid()`, su jornada abierta y su historial propio. No se concedió acceso directo de empleado a `workers` ni a escrituras de jornada.
- `EmployeeArea` ahora muestra el fichaje Mobile First, fecha/hora Europe/Madrid, jornada abierta incluso de otro día, historial, estados de carga/denegación/error y actualización manual. Las mutaciones usan exclusivamente `clock_in_current_worker`/`clock_out_current_worker`; el cliente bloquea doble pulsación y ante timeout no reintenta: informa de resultado pendiente y fuerza consulta persistida.
- Se añadieron `timeTrackingService`, `useTimeTracking` y tres pruebas unitarias de mapeo de estado/error. `npm run test:run` pasó con 27 archivos y 211 tests; `npm run lint`, `npm run build` y `git diff --check` también pasaron. El aviso conocido de chunk >500 kB continúa sin ocultarse.
- Se amplió Playwright con entrada, recarga, salida e historial, más cuatro viewports móviles. La ejecución E2E no alcanzó un resultado válido: varios runners arrancaron antes de que GoTrue estuviera disponible y recibieron `Failed to fetch`; un reinicio de la herramienta dejó runners en curso, que fueron detenidos explícitamente. No se generaron capturas nuevas verificables ni se declara la fase aprobada.
- **Estado: FASE 2B: PENDIENTE DE VALIDACIÓN E2E REAL.** Pendiente concreto: estabilizar el readiness del runner privado sin modificar permisos/producto y repetir los 16 E2E, incluidas capturas 360/375/390/430. Los servicios E2E se han detenido preservando `priteca-e2e-compose-db-data`; `offline` y `rebuild4` no se tocaron.

### Fase 2B — validación E2E real y cierre (20-11-2026)

- Se confirmó la causa de los `Failed to fetch`: el `dist` servido al navegador se había compilado con la URL remota presente en `.env.local`; no incorporaba `http://kong:8000`. Auth y REST locales sí estaban disponibles. Se añade `.local/priteca-e2e/wait-for-services.mjs`, un sondeo interno con límite de 45 s que comprueba `/auth/v1/health` y `/rest/v1/` desde el runner antes de ejecutar Playwright. No usa pausas fijas ni reintenta la suite.
- El build E2E se compila en el host con las dos variables públicas ficticias del entorno interno. Compilar Vite dentro del runner no es viable con el `node_modules` Windows montado de solo lectura: falta el binario Linux opcional de Rolldown. El navegador, Auth, Kong, PostgREST y PostgreSQL siguen ejecutándose íntegramente en la red Docker `internal`; no hay puertos host publicados.
- Se encontró y corrigió un defecto real de la RPC de lectura: `get_current_worker_time_tracking_state_impl` devolvía SQLSTATE `42702` por `worker_id` ambiguo. La migración incremental `20261120110122_phase_2b_time_tracking_read_ambiguity_fix.sql`, aplicada solo a `priteca-e2e-db`, cualifica `ws.worker_id` sin alterar propietario (`postgres`), `SECURITY DEFINER`, `search_path` ni ACL. La entrada pública conserva ejecución para `authenticated` y queda denegada a `anon`.
- Recorrido real confirmado: login GoTrue → lectura personal → entrada → recarga con jornada abierta → salida → recarga con historial. PostgreSQL terminó con una sesión `closed`, revisión `2`, y auditoría de entrada/salida del actor ficticio. La prueba de respuesta perdida deja que el RPC persista, aborta exclusivamente la respuesta al navegador, muestra “Resultado pendiente de comprobar” y recupera la jornada mediante consulta sin repetir la mutación.
- `phase2b_personal_time_tracking_read.sql` terminó con salida 0/`OK`: employee autenticado solo recibe su ficha/historial propio y sigue sin `SELECT` directo de `workers`; identidad sin ficha y `anon` reciben denegación. No hay parámetro de trabajador u organización manipulable en esas RPC.
- Playwright final: **17/17** con salida 0, incluyendo 360×800, 375×812, 390×844 y 430×932 sin desbordamiento horizontal. Capturas revisadas: `evidence/phase1e-e2e/time-tracking-360x800.png`, `time-tracking-375x812.png`, `time-tracking-390x844.png`, `time-tracking-430x932.png`, `time-tracking-open.png`, `time-tracking-closed-history.png` y `time-tracking-pending-verification.png`.
- **Estado: FASE 2B: PENDIENTE DE CIERRE COMPLETO.** El recorrido principal, seguridad de lectura, respuesta perdida y vistas móviles están verificados en E2E local privado. Antes de aprobarla faltan pruebas explícitas de UI para doble pulsación/concurrencia de fichaje, recuperación de foco/conexión, cambio de sesión y una jornada previa visible; las garantías SQL de concurrencia y cruce de medianoche de 2A no sustituyen esas comprobaciones de interfaz. Administración/correcciones de fichaje (2C), calendario, ausencias, contratos y nóminas siguen fuera de alcance.

### Fase 2B — ampliación de cierre (20-11-2026)

- E2E nuevos correctos: doble pulsación durante entrada (una mutación), dos sesiones desactualizadas del mismo trabajador (reconciliación), foco/reconexión sin recarga ni mutación automática y salida persistida con respuesta perdida/reconciliación. Se añadió un bloqueo síncrono `mutationInFlight` al hook para cerrar la ventana entre dos eventos antes del siguiente render.
- Se incorporó cierre de sesión visible al área personal y fixture independiente de jornada abierta iniciada el día anterior (`seed-previous-open-session.sql`). El intento final de cambio de sesión y jornada previa no dejó una salida verificable del runner; los contenedores privados fueron detenidos y el volumen se conserva. Por tanto esos dos criterios, la ejecución completa posterior y la aprobación quedan pendientes.

### Fase 2B — cierre definitivo E2E (23-11-2026)

| Criterio | Prueba o evidencia | Resultado |
| --- | --- | --- |
| Cambio de sesión A → B | `workers.e2e.spec.js:189`, salida 0; B entra desde “Mi fichaje” y no conserva datos de A | PASS |
| Jornada abierta previa | Fixture `seed-previous-open-session.sql` y `workers.e2e.spec.js:203`, salida 0 | PASS |
| Suite E2E completa | Lanzador `run-playwright.ps1`, 22/22, salida 0 | PASS |
| Unitarias | `npm run test:run`, 211/211 | PASS |
| Calidad | `npm run lint`, `npm run build`, `git diff --check`, salida 0 | PASS |

- Se añadió el lanzador reproducible `.local/priteca-e2e/run-playwright.ps1`: usa un array de argumentos e invocación directa de Docker. El wrapper `run-playwright.mjs` espera Auth/REST y ejecuta `node_modules/@playwright/test/cli.js` sin `npx` ni descarga.
- Correcciones de cierre: selector/texto accesible unificado a “Cerrar sesión”; selector de escritorio B corregido a “Mi fichaje”; limpieza de fixtures ampliada para borrar también jornadas y auditoría del trabajador B; import explícito de `node:process` para lint.
- **Estado: FASE 2B: APROBADA EN E2E LOCAL PRIVADO.** El volumen `priteca-e2e-compose-db-data` se conserva; no equivale a producción.

### Fase 2C — administración de jornadas e incidencias (23-11-2026)

- Migraciones incrementales `20261123103000_phase_2c_administrative_work_sessions.sql`, `20261123104000_phase_2c_voided_status_constraint_fix.sql` y `20261123105000_phase_2c_private_rpc_permission_fix.sql`, aplicadas **solo** a `priteca-e2e-db`. Añaden listado e historial administrativo bajo RLS, corrección de horas, cierre de jornada olvidada y anulación sin borrado físico. Cada mutación exige revisión y motivo de 3–500 caracteres, obtiene actor y organización desde la sesión/jornada y escribe antes/después, actor, razón, revisión y hora de servidor en la misma transacción.
- Defectos encontrados y corregidos durante verificación: el CHECK heredado impedía `voided`; se retiró en una migración posterior. La implementación privada requería EXECUTE de `authenticated`; el wrapper público pasa a ser `SECURITY DEFINER` de búsqueda fija y la implementación queda revocada para cuentas de aplicación. Ambos controles se validaron mediante SQL real.
- SQL `phase2c_admin_work_sessions.sql`: salida 0/`OK`. Cubre owner/admin, employee, anon y otra organización; DML directo; revisión obsoleta; motivo vacío; corrección; cierre; anulación y conservación de auditoría. `phase2c_admin_work_sessions_concurrency.ps1`: dos PIDs reales por escenario. Admin/admin: A confirma y B recibe `40001`; revisión final 2 y una auditoría. Admin/employee: corrección y salida quedan serializadas, revisión final 3 y una auditoría de cada operación.
- React: pantalla administrativa **Jornadas**, filtros por fecha/estado, detalle, historial, propuesta previa, operaciones protegidas, mensajes de conflicto/red y bloqueo de envío duplicado. En móvil se integra como destino `Jornadas` de la navegación existente sin tabla horizontal.
- E2E privado: 25/25 Playwright, incluyendo corrección/cierre por owner, denegación a employee, respuesta administrativa perdida, y viewport 390×844 sin desbordamiento; evidencia `evidence/phase1e-e2e/work-sessions-390x844.png`. Regresiones SQL 2A, 2B y 2C: salida 0. No equivale a una validación de producción.
- **Estado: FASE 2C: APROBADA EN E2E LOCAL PRIVADO.**
# Fase 2D — altas y acceso de trabajadores (implementación local E2E)

- Se incorporó `supabase/functions/worker-access/index.ts` como función Edge versionada. Expone únicamente `enable_access`, `login` por DNI/NIE y `change_password`; la credencial de Auth Admin se genera exclusivamente dentro del contenedor y nunca se entrega al navegador.
- La provisión reutiliza `begin_worker_access_provision` y `finalize_worker_access_provision`, conserva `auth.uid()` del administrador, revisión, motivo y auditoría de 2A, y usa metadatos sellados para reintentar una cuenta creada sin apropiarse de una cuenta preexistente.
- Se añadió la migración incremental `20261123121000_phase_2d_worker_access_invoker_fix.sql`: las entradas públicas de inicio y finalización son `SECURITY DEFINER` con propietario `postgres`, `search_path` fijo y ejecución limitada a `authenticated`; no se concedió `EXECUTE` sobre los helpers privados ni `UPDATE` directo a la aplicación.
- La UI persistente muestra «Habilitar acceso» sólo para fichas activas sin identidad y conserva el modo demo separado. El login ofrece un acceso DNI/NIE que entrega la sesión normal de Supabase; el acceso por correo de administración permanece sin cambios.
- Verificación real en la composición privada `priteca-integration-e2e-compose`: admin ficticio inició provisión, se creó la cuenta `workers.e2e.invalid`, se vinculó la ficha con revisión `95→96` y auditoría de actor administrativo; el login DNI/NIE devolvió sesión y `clock_in_current_worker` persistió la primera entrada (`200`, jornada abierta). Credenciales/tokens no se imprimieron.
- La suite Playwright final, con fixtures recién sembradas e idempotentes, terminó `26 passed (28.6s)`, código `0`. Incluye alta/habilitación desde la pantalla administrativa, login DNI/NIE, primer fichaje, cambio de contraseña, rechazo de la contraseña anterior, nuevo acceso y archivo con una sesión previa: el servidor rechaza el fichaje posterior y la interfaz muestra el estado no disponible.
- Unitarias de trabajadores: `33 passed`; lint, build y `git diff --check` pasan. Build conserva el aviso preexistente de chunk >500 kB.
- La recuperación administrativa de contraseña quedó conectada como operación Edge restringida a owner/admin de la organización y sólo para identidades employee; la UI persistente ofrece «Restablecer acceso». La prueba E2E dedicada cubre en navegador el cambio de contraseña, el rechazo de la credencial anterior, el restablecimiento administrativo, el acceso con la nueva credencial y la baja con una sesión preexistente. El reintento de alta parcial permanece verificado a nivel de servicio/HTTP; no se ha accedido a producción.
- Evidencia nueva de cierre: `.local/priteca-e2e/run-artifacts/20261123-171245-dedicated.log` (caso dedicado, `1 passed`, código `0`) y `.local/priteca-e2e/run-artifacts/20261123-171312-full.log` (suite completa, `26 passed (30.5s)`, código `0`). La corrección aplicada fue únicamente el selector E2E de «Restablecer acceso», acotándolo a la fila de escritorio para evitar el duplicado de la vista móvil; no cambia permisos ni lógica de negocio.
- Controles finales de esta entrega: `npm run test:run` (`28` archivos, `213` pruebas, código `0`), `npm run lint` (`0`), `npm run build` (`0`, conserva el aviso preexistente de chunk >500 kB) y `git diff --check` (`0`).
- **Estado del bloque 2D: APROBADO EN E2E LOCAL PRIVADO.**

### Fase 2E — informes de tiempo y exportación CSV (24-11-2026)

- Se añadió la migración `20261124100000_phase_2e_time_reports.sql`, aplicada únicamente a `priteca-e2e-db`. La RPC `admin_time_report` es `SECURITY INVOKER`, usa las políticas RLS existentes, limita el acceso a `authenticated` y devuelve el conjunto completo filtrado con totales, detalle, jornadas abiertas pendientes y zona `Europe/Madrid`.
- Las fechas de usuario son inclusivas; PostgreSQL convierte el inicio del primer día y el inicio del día siguiente al último mediante `AT TIME ZONE`, sin sumar 24 horas. Las jornadas se solapan por instantes reales, se excluyen anuladas del total, no se computan abiertas y se conserva el historial de trabajadores archivados.
- React incorpora `WorkReports`, la navegación administrativa «Informes», `timeReportService` y exportación CSV con separador `;`, comillas, acentos, zona horaria y protección de valores que podrían interpretarse como fórmulas. La interfaz es responsive y muestra carga, error, vacío, pendientes y acumulados superiores a 24 horas.
- Prueba SQL `supabase/tests/phase2e_time_reports.sql`: salida `0`, `phase2e_time_reports: OK`. Verifica solapamiento, límites locales exactos, total de 16 h 30 min, transición DST de 3 horas reales, jornada abierta pendiente, anulación excluida, historial de trabajador archivado, aislamiento de otra organización, employee sin filas y anon sin ejecución.
- E2E dedicado `tests/e2e/work-reports.e2e.spec.js`: `1 passed`, código `0`; acredita consulta y descarga CSV desde navegador. Suite completa: `27 passed (32.0s)`, código `0`. Evidencias: `.local/priteca-e2e/run-artifacts/20261124-094705-report.log` y `.local/priteca-e2e/run-artifacts/20261124-094753-full.log`.
- Regresiones de aplicación: `npm run test:run` (`29` archivos, `216` pruebas), `npm run lint`, `npm run build` y `git diff --check`, todos con código `0`. Se mantiene el aviso conocido de chunk superior a 500 kB.
- **Estado del bloque 2E: APROBADO EN E2E LOCAL PRIVADO.** No se atribuye compatibilidad con Sage ni se calculan horas extra, ausencias, descansos o salarios.

### Identidad visual oficial PRITECA (24-11-2026)

- Se incorporó `src/assets/branding/PRITECA_logo_OEPM.png` como logo horizontal oficial, conservando el símbolo, arco, colores, tipografía, lema y proporciones originales. `LOGO_HORIZONTAL` de `src/config/branding.js` lo utiliza ahora en acceso, cabecera y plantillas que consumen la identidad por defecto; el isotipo independiente se mantiene para espacios compactos.
- Se añadió `COMPANY_LEGAL_NAME` y `docs/PRITECA-LOGO-OFICIAL.md` con la instrucción reutilizable para futuros materiales. El recurso se comprobó visualmente y el build genera `PRITECA_logo_OEPM-dL--lfr-.png` sin transformaciones de color.
- Verificación: `npm run test:run` 216/216, `npm run lint` y `npm run build` con código `0`. El aviso de chunk superior a 500 kB continúa siendo preexistente.

### Preparación local del piloto (24-11-2026)

- Se creó `docs/PRITECA-PILOTO-PUESTA-EN-MARCHA.md` con alcance, inventario ordenado, variables sin valores, separación Docker/navegador, primer uso, comprobaciones posteriores y detención segura. También se añadió `supabase/functions/worker-access/.env.example` para documentar únicamente la configuración servidor de la función.
- `PRITECA_logo_OEPM.png` ya está integrado como recurso versionable y se carga mediante `LOGO_HORIZONTAL` en acceso y cabecera; sus proporciones se mantienen con `object-contain`. No se consultó ni configuró ningún destino remoto.
- La preparación del piloto está documentada; la instalación en un destino real permanece **pendiente de verificar** (URL, Auth, Storage, claves, cuentas y migraciones). No se declara producción operativa.

### Inspección remota de preparación (24-11-2026)

- Lectura remota autorizada: el proyecto Supabase identificado es `priteca` (`yugpxenxjpjicxyznlxz`) en la organización `Proyectos`; su URL coincide con el host presente en `.env.local`. Está saludable, pero solo tiene las 10 migraciones históricas de presupuestos hasta `20260720130000`; no existen todavía tablas/RPC de trabajadores, fichaje, jornadas, informes ni Edge Functions, y Storage no tiene buckets.
- Vercel identifica el proyecto `presupuestos` (`prj_k6XSPgcHgmd5Nw89OKfczoeypUjN`) del equipo `alexisrrh's projects`, enlazado a `alexisrrh/presupuestos`; el último deployment READY de producción es `main` en `a31b182`, que coincide con el HEAD local base pero no incluye los cambios sin commit del piloto.
- Vercel declara las variables `VITE_SUPABASE_URL` y `VITE_SUPABASE_PUBLISHABLE_KEY` para preview/production; sus valores no se descifraron. No se leyeron secretos, no se aplicaron migraciones, no se desplegó y no se modificó ninguna configuración remota.
- La comparación y la secuencia pendiente están en `docs/PRITECA-PILOTO-PUESTA-EN-MARCHA.md`. El destino remoto **no está listo para abrir el piloto laboral**; requiere una revisión y autorización posterior para aplicar la línea de migraciones y publicar `worker-access`.

### Manifiesto y ensayo local de actualización (24-11-2026)

- Se compararon las diez migraciones remotas (`20260719000000`–`20260720130000`) con los archivos locales: nombres y versiones coinciden. El destino remoto no contiene todavía las migraciones laborales `202611...` ni Edge Functions.
- Se concretó en `docs/PRITECA-PILOTO-PUESTA-EN-MARCHA.md` una tabla por migración pendiente, con orden, dependencias, objetos, permisos, efecto sobre presupuestos y actuación ante fallo. Se separaron explícitamente aplicación, bootstrap E2E y fixtures.
- Ensayo aislado: `priteca-pilot-rehearsal-db`, PostgreSQL Supabase `17.11.0.018`, `NetworkMode=none`, sin puertos y volumen nuevo `priteca-pilot-rehearsal-data`. La primera aplicación reprodujo el bloqueo `storage.buckets` ausente (código 3); tras aplicar las migraciones oficiales Storage locales `v1.90.1` completas, las diez históricas y las 28 pendientes de aplicación terminaron con código 0.
- Fixture sintético `PILOTO-0001`: cliente, capítulo y partida conservados (`1/1/1`) después de la actualización; `workers`, `work_sessions`, `admin_time_report` y permisos de `save_budget_with_details` presentes. No se simuló RLS ni Auth con `postgres`, por lo que la persistencia HTTP y la autorización con identidades de aplicación quedan pendientes de una prueba específica.
- No se consultaron ni modificaron datos remotos, cuentas, credenciales, migraciones ni dominios. La disponibilidad y fecha de backups del destino no están expuestas por las herramientas de lectura usadas y permanece **no comprobada**.
- Control local posterior a la documentación: `npm run test:run` 29 archivos/216 pruebas, `npm run lint`, `npm run build` y `git diff --check`, todos código 0. El build conserva el aviso conocido de chunk >500 kB; no se aumentó el límite.
- Pendientes de autorización: confirmar backups/Auth en lectura, aplicar el manifiesto remoto, publicar `worker-access`, publicar el frontend y definir el procedimiento de cuentas iniciales. No se ejecutó ninguna de esas acciones.

### Fase 2G — experiencia de fichaje y calendario administrativo (24-11-2026)

- Rama de trabajo: `codex/priteca-2g-jornadas-calendario`, creada sobre `codex/priteca-2f-fichajes-olvidados`. Se conservaron las migraciones, servicios, pruebas y evidencias de 2F; no se modificó Supabase remoto.
- Área personal: se mantiene la hora oficial de servidor y el bloqueo de mutación de `useTimeTracking`; se añadió contador de duración en jornadas abiertas e historial, advertencia confirmable para cierres excepcionalmente cortos o reapertura inmediata, y el formulario de contraseña queda únicamente en «Perfil y seguridad». La navegación personal sigue siendo Inicio, Fichar, Historial y Perfil.
- Jornadas administrativas: `WorkSessions` incorpora resumen de trabajadores/jornadas/incidencias/solicitudes pendientes, buscador, lista por trabajador, calendario mensual Europe/Madrid con estados abierto/cerrado/anulado, detalle de todos los tramos seleccionados y mensaje explícito de que un día sin registro no se clasifica como ausencia.
- Pruebas unitarias: `npm run test:run` terminó `30 archivos, 218 pruebas, código 0`; `npm run lint`, `npm run build` y `git diff --check` terminaron con código 0. El aviso de chunk superior a 500 kB continúa siendo preexistente.
- E2E dedicado `tests/e2e/phase2g-experience.e2e.spec.js`: **5/5**, código 0; verificó el panel/calendario y la vista personal con Perfil→Seguridad sin desbordamiento a 360×800, 375×812, 390×844 y 430×932. Capturas nuevas: `evidence/phase2g-worker-{360,375,390,430}.png`.
- Regresión E2E completa, con fixtures ficticias restablecidas antes de ejecutar: **38/38**, código 0. Incluye las suites 2A–2F y el nuevo bloque 2G; se adaptó el caso de cambio de contraseña para abrir Perfil antes de editarla. La composición mantuvo red interna y volumen `priteca-e2e-compose-db-data`; no se publicaron puertos.
- Una repetición posterior para capturar una vista administrativa de escritorio no pudo iniciar sesión tras varias ejecuciones que modificaron credenciales de fixtures (las pruebas terminaron antes de cargar la aplicación); no se cuenta como PASS ni se usa para sustituir la ejecución 38/38. La captura administrativa nueva queda pendiente; las capturas de escritorio previas de Jornadas se conservan sin atribuirles esta validación adicional.
- Cobertura aún no acreditada en esta entrega: fixtures específicas de varios turnos del mismo día, jornada del día anterior, cruce de medianoche/DST y una corrección administrativa de una sola hora con datos preparados exclusivamente para 2G. La UI soporta múltiples tramos y correcciones existentes, pero estos escenarios no se declaran probados aquí.
- **Estado de fase 2G: PENDIENTE DE CIERRE E2E COMPLETO.**

### Fase 2F — solicitudes de fichaje olvidado (24-11-2026)

- Rama de trabajo: `codex/priteca-2f-fichajes-olvidados`, basada en el estado publicado de PRITECA y conservando 1C–2E.
- Implementación local añadida: `20261124123000_phase_2f_time_correction_requests.sql`, `timeCorrectionService`, formulario personal de solicitud y panel administrativo integrado en Jornadas. Las solicitudes están separadas de `work_sessions`, tienen RLS por solicitante/organización, deduplicación pendiente, revisión, resolución sin autoaprobación y auditoría de envío/aprobación/rechazo.
- El fichaje normal sigue usando exclusivamente las RPC existentes y hora de servidor. No se añadieron vacaciones, permisos generales ni saldos.
- Validación local de aplicación: `npm run test:run` 30 archivos/218 pruebas, `npm run lint`, `npm run build` y `git diff --check`, todos código 0. El aviso de chunk >500 kB continúa.
- Validación SQL estructural en `priteca-pilot-rehearsal-db`: aplicación de `20261124123000_phase_2f_time_correction_requests.sql` código 0 y `supabase/tests/phase2f_time_correction_requests.sql` código 0 (10 aserciones de tablas, RPC y ACL; transacción con rollback).
- Pendiente: aplicar la migración solo en el entorno E2E privado y ejecutar pruebas SQL/RLS y Playwright de empleado→solicitud→admin→aprobación/rechazo, duplicados, revisión obsoleta, doble resolución, DST, medianoche, archivados y respuesta perdida. La fase 2F queda **PENDIENTE**, no aprobada.

### Fase 2F — validación E2E y seguridad (24-11-2026)

- La migración `20261124123000_phase_2f_time_correction_requests.sql` se aplicó con `ON_ERROR_STOP=1` en el entorno E2E privado `priteca-e2e-db`; no se aplicó a ningún destino remoto. El volumen `priteca-e2e-compose-db-data` se conservó y la red `priteca-e2e-compose-net` continúa `internal`, sin puertos de host.
- `phase2f_time_correction_requests.sql`: código 0, 10 aserciones estructurales. `phase2f_time_correction_requests_behavior.sql`: código 0, transacción con rollback y aserciones para employee/admin/otra organización/anon, solicitud pendiente sin mutación, duplicado `23505`, archivado `42501`, autoaprobación `40001`, aprobación/rechazo, revisión +1, auditoría única con actor admin, jornada completa, cruce de medianoche y transición DST de Europe/Madrid.
- `phase2f_time_correction_concurrency.ps1`: código 0; dos procesos PostgreSQL independientes (PID A=31404, PID B=32792 en la ejecución registrada), A confirmó manteniendo la transacción abierta, B esperó y recibió el conflicto `40001`; estado final `approved`, revisión de jornada `2` y una auditoría `admin_corrected`.
- Regresiones SQL: `phase2a_time_tracking.sql`, `phase2b_personal_time_tracking_read.sql`, `phase2c_admin_work_sessions.sql` (tras limpiar fixtures dedicados), `phase2e_time_reports.sql` y ambas suites 2F terminaron con código 0. La primera ejecución de 2C quedó contaminada por una jornada E2E persistente; el seed dedicado se amplió para limpiar solicitudes/auditoría 2F y la repetición pasó.
- Playwright dedicado `tests/e2e/time-correction-requests.e2e.spec.js`: **6/6**, código 0. Suite completa final: **33/33**, código 0. Incluye empleado→solicitud→cierre de sesión→admin→aprobación→consulta posterior, respuesta perdida recuperada mediante lectura y panel móvil sin desbordamiento a 360×800, 375×812, 390×844 y 430×932. Capturas: `evidence/phase1e-e2e/phase2f-employee-approved.png` y `phase2f-request-{360,375,390,430}x*.png`.
- Defectos corregidos durante la verificación: el artefacto E2E se reconstruyó con `VITE_SUPABASE_URL=http://kong:8000` y clave pública ficticia para que el navegador del runner alcanzara Kong; el título visual «Fichaje olvidado» dejó de ser un encabezado para no colisionar con selectores existentes. No se cambiaron permisos ni el contrato SQL.
- Controles finales: `npm run test:run` 30 archivos/218 pruebas, `npm run lint`, `npm run build` y `git diff --check`, todos código 0. El build mantiene el aviso conocido de chunk >500 kB.
- **Estado: FASE 2F APROBADA EN E2E LOCAL PRIVADO.** Esta aprobación es exclusivamente local; no implica Supabase remoto ni producción.

### Complemento de inspección remota: recuperación, Auth y cuentas (24-11-2026)

- El conector Supabase disponible no ofrece una operación de lectura para inventario, fecha o retención de backups. No se presupone que exista una copia recuperable; debe comprobarse en el panel de Database/Backups antes de cualquier escritura. La restauración requiere acceso de propietario/administrador del proyecto y una ventana aprobada; no se ejecutó.
- Tampoco se expone mediante las herramientas disponibles la configuración gestionada de GoTrue (proveedores, `site_url`, redirecciones, recuperación, contraseña y rate limits). `auth.config` no existe como tabla consultable. Se contrastó únicamente la referencia local de `supabase/config.toml` y los requisitos de `worker-access`, sin copiar valores al destino.
- Consulta agregada remota: 5 usuarios Auth, 3 perfiles, 26 organizaciones, 5 roles `owner`, 0 `admin` y 0 `member`. No se extrajeron correos, UUID ni datos personales; Daniel y Alexis no pueden identificarse inequívocamente todavía.
- La propuesta final y sus datos pendientes están en `docs/PRITECA-PILOTO-PUESTA-EN-MARCHA.md`. No se realizaron escrituras, creación de cuentas, invitaciones, cambios de roles ni despliegues.

### Cierre de Fase 2G (24-11-2026)

- La contaminación de Auth E2E se resolvió haciendo que `.local/priteca-e2e/run-playwright.ps1` ejecute `seed-fixtures.sql` antes de cada suite. El artefacto del navegador se construyó para E2E con `VITE_SUPABASE_URL=http://kong:8000` y la clave pública ficticia; el build normal posterior se verificó por separado.
- `supabase/tests/phase2g_calendar_cases.sql`: código 0 con rollback. Verifica dos turnos, día sin registro, jornada anulada, jornada previa abierta, medianoche, DST, correcciones solo de entrada/salida con segundos y auditoría, y administrador con ficha propia capaz de fichar.
- `tests/e2e/phase2g-experience.e2e.spec.js`: 6/6, código 0. Incluye confirmación real de jornada corta, calendario/panel y comprobación geométrica de que Perfil no queda bajo la navegación inferior. Capturas: `evidence/phase1e-e2e/phase2g-admin-desktop.png` y `phase2g-worker-{360,375,390,430}.png`.
- Suite Playwright completa: 39/39 en la primera ejecución y 39/39 en la segunda, ambos códigos 0, con reset de fixtures antes de cada una. Regresiones SQL 2C, 2E y 2F: código 0. Unitarias 218/218, lint, build y `git diff --check`: código 0. Se mantiene el aviso preexistente de chunk superior a 500 kB.
- Defectos corregidos: duración viva calculada al pulsar (no desde un render obsoleto) y desplazamiento instantáneo/seguro al Perfil para no ocultar el formulario bajo la barra inferior.
- **FASE 2G: APROBADA EN E2E LOCAL PRIVADO.** Sin cambios remotos ni producción.

### Refactor UX/UI 2G — primera iteración (24-11-2026)

- Plan aprobado para una experiencia Mobile First: acción primaria de fichaje, estados legibles, tarjetas, chips, calendario progresivo y detalle contextual. Se conserva la lógica de hooks/servicios, RLS, auditoría y revisiones optimistas.
- Área personal: `EmployeeArea` ahora prioriza “Mi fichaje”, identidad/código, estado, contador, resumen del día y últimas jornadas. El cambio de contraseña continúa únicamente en “Perfil y seguridad”.
- Incidencias: `TimeCorrectionRequestForm` presenta un asistente visual de cuatro pasos (incidencia/jornada, hora, motivo y revisión/envío) manteniendo los nombres accesibles y el payload existente.
- Jornadas: los KPIs se extraen a `MetricCard` y los estados a `StatusBadge`; la pantalla mantiene el calendario, búsqueda, detalle e historial sin modificar operaciones SQL.
- Verificación tras esta iteración: `npm run test:run` 218/218, `npm run lint`, `npm run build` y `git diff --check`, todos con código 0. El aviso de chunk >500 kB continúa pendiente.
- Pendiente de la siguiente iteración: leyenda visual del calendario, drawer móvil de detalle y navegación administrativa completa (Incidencias/Configuración) sin duplicar la navegación de presupuestos.

### Fase 2H — validación UX/UI Mobile First (25-11-2026)

- Se completó la primera iteración visual sin tocar RLS, RPC ni migraciones. `EmployeeArea` prioriza Mi fichaje, estado, contador, resumen y últimas jornadas; el cambio de contraseña permanece en Perfil y seguridad. `TimeCorrectionRequestForm` es un asistente de un paso visible cada vez (progreso, Atrás, Continuar y confirmación final) y evita el submit accidental de los botones de navegación. `WorkSessions` muestra KPIs, leyenda de estados, calendario, lista por trabajador y panel de detalle responsive.
- Defecto corregido durante la verificación: el envío del asistente se cerraba inmediatamente y hacía inestable el selector E2E; ahora conserva el estado de confirmación hasta que el usuario cierre el asistente. También se reconstruyó el artefacto local E2E con `VITE_SUPABASE_URL=http://kong:8000` y clave pública ficticia para que el navegador interno alcanzase Kong; no es configuración de producción.
- E2E final privado: **16/16 PASS, código 0**, incluyendo regresiones 2F, 2G y 2H. Se verificaron 360×800 y 390×844 para el área personal, 1440×900 para el calendario administrativo, detalle de jornada y ausencia de desbordamiento horizontal. Capturas nuevas: `evidence/phase1e-e2e/phase2h-worker-home-360.png`, `phase2h-worker-home-390.png`, `phase2h-worker-open-390.png`, `phase2h-worker-history-390.png`, `phase2h-worker-wizard-360.png`, `phase2h-worker-wizard-390.png`, `phase2h-worker-profile-390.png`, `phase2h-admin-calendar-1440.png`, `phase2h-admin-calendar-390.png` y `phase2h-admin-detail-1440.png`.
- Controles finales: `npm run test:run` **30 archivos/218 pruebas, código 0**; `npm run lint` **0**; `npm run build` **0** (mantiene el aviso conocido de chunk >500 kB); `git diff --check` **0**.
- La composición E2E usó red interna, datos ficticios y volumen conservado; quedó detenida al finalizar. No se accedió a producción ni se modificaron Supabase remoto, offline o rebuild4. El detalle ahora incorpora cierre explícito, altura/scroll adaptativo y anclaje en escritorio; la conversión a drawer modal con overlay independiente y la navegación administrativa ampliada (Incidencias/Configuración) siguen fuera de esta iteración y deben tratarse explícitamente antes de declarar 2H cerrada.
- **Estado de fase 2H: PENDIENTE DE CIERRE DE ALCANCE.** La validación ejecutada es satisfactoria para los flujos cubiertos, pero no se declara aprobación total mientras no se implemente/verifique el drawer modal y la navegación administrativa ampliada solicitados.

### Cierre Fase 2H — drawer y navegación administrativa (25-11-2026)

- Se extrajo `WorkSessionDetailDrawer` como componente accesible e independiente. Abre como panel lateral en escritorio y panel inferior en móvil, oscurece el fondo, bloquea el scroll, gestiona Escape, foco inicial, foco contenido y devolución del foco al elemento que abrió el detalle. El cierre es explícito y no persiste cambios.
- El drawer muestra trabajador, estado, entrada, salida, duración, historial de modificaciones y el formulario de corrección/anulación existente; no añade consultas ni permisos nuevos.
- La navegación administrativa incorpora Incidencias (reutiliza `CorrectionRequestsPanel`) y Configuración (reutiliza `Settings`), con rutas protegidas por el flujo autenticado existente. El empleado sigue entrando exclusivamente en su área personal y no recibe estos accesos.
- E2E focalizado 2H: **4/4 PASS**, código 0, incluyendo Escape, cierre visible, Incidencias, Configuración y responsive móvil. Regresión integrada 2F–2H: **16/16 PASS**, código 0. Unitarias: **218/218 PASS**. Lint, build y `git diff --check`: código 0.
- La suite usó la composición E2E privada, red interna, fixtures ficticias y volumen conservado; los servicios quedaron detenidos. No hubo cambios remotos, SQL ni producción.
- **FASE 2H: APROBADA EN E2E LOCAL PRIVADO.** Esta aprobación no implica publicación ni cambios en Supabase remoto o producción.

### Validación operativa posterior a 2H (25-11-2026)

- La hoja de ruta no define una fase 2I. El siguiente bloque formal documentado es 3A (documentación sensible y nóminas); esta auditoría no lo inicia ni añade cálculo salarial, pausas, horas extra o cotizaciones.
- Playwright privado E2F–2H: **16/16 PASS**, código 0, con fixtures Auth ficticias restablecidas. Se cubrieron área personal, fichaje abierto/cerrado, historial, solicitud y resolución de incidencia, calendario, detalle, navegación móvil y restricciones de acceso. La evidencia SQL complementaria acredita entrada/salida, jornadas cruzando medianoche, DST, jornada olvidada, duplicados, auditoría y aislamiento entre organizaciones.
- Concurrencia: `phase2a_time_tracking_concurrency.ps1` código 0 (dos PIDs, una entrada aceptada y otra rechazada); `phase2c_admin_work_sessions_concurrency.ps1` código 0 (conflicto admin/admin y cierre admin/employee); `phase2f_time_correction_concurrency.ps1` queda respaldado por la ejecución registrada de 2F.
- Suites SQL repetidas en el E2E privado: `phase2a_time_tracking.sql` código 0, `phase2b_personal_time_tracking_read.sql` código 0, `phase2c_admin_work_sessions.sql` código 0 tras limpiar la fixture abierta heredada, `phase2e_time_reports.sql` código 0, `phase2f_time_correction_requests.sql` código 0, `phase2f_time_correction_requests_behavior.sql` código 0 y `phase2g_calendar_cases.sql` código 0. La primera pasada de 2C/2G falló por datos ficticios persistidos de otra suite; no se modificó el esquema ni el código productivo.
- Informes actuales: ofrecen trabajador, periodo, entradas/salidas, duración real, jornadas abiertas pendientes, anulaciones, historial y exportación CSV. No ofrecen pausas planificadas, horas computables laborales, horas extra ni nóminas; esas distinciones permanecen pendientes de definición funcional.
- Controles locales: `npm run test:run` **30 archivos/218 pruebas, código 0**; lint, build y `git diff --check`, código 0. Build conserva el aviso conocido de chunk >500 kB.
- No se accedió a Supabase remoto, datos reales, `offline` ni `rebuild4`; la composición E2E quedó detenida y el volumen conservado.
- **Estado operativo: verificado localmente; no listo para producción.**

### Fase 3A — diseño de expediente laboral y documentación sensible (25-11-2026)

- Se revisó el esquema existente: `workers`, auditorías de trabajador/identidad/jornada, solicitudes 2F, `admin_time_report` y Storage de recursos de empresa se reutilizan; no se duplican tablas ni se aplican migraciones.
- La propuesta de expediente, documentos privados, auditoría documental, relación futura con periodos de nómina, matriz de permisos y subfases está en `docs/PRITECA-FASE-3A-DISENO.md`. El estado es **DISEÑO PENDIENTE DE APROBACIÓN**.
- No se implementan cálculos salariales, Seguridad Social, IRPF, horas extra, pausas, buckets nuevos, URLs firmadas ni integración Sage 200. Retención/eliminación y acceso administrativo a nóminas requieren decisión legal/funcional.
- Se estabilizaron las suites SQL 2C/2G: ahora limpian, al inicio de la transacción, únicamente auditorías/solicitudes/jornadas de los trabajadores sintéticos compartidos por el runner. La limpieza precede a las filas padre y no afecta otros entornos.
- Regresión posterior: `phase2c_admin_work_sessions.sql` y `phase2g_calendar_cases.sql` terminan con código 0 tras ejecutarse con residuos previos; `npm run test:run` 30 archivos/218 pruebas, lint, build y `git diff --check` también terminan con código 0. El aviso de chunk >500 kB sigue siendo preexistente.
- **FASE 3A: DISEÑO PENDIENTE DE APROBACIÓN.**

### Fase 3A.1 — expediente laboral y documentación sensible (25-11-2026)

- Se creó `supabase/migrations/20261125150000_phase_3a1_employment_documents.sql` y se aplicó únicamente en `priteca-e2e-db` con `psql -X -v ON_ERROR_STOP=1`. Añade `worker_employment_records` versionado, `worker_employment_audit_log`, `worker_documents`, `worker_document_audit_log` y `organization_member_capabilities`, con claves compuestas trabajador/organización, restricciones temporales y exclusión de vigencias solapadas.
- RLS y ACL: owner gestiona su organización; las capacidades separan `labor_records_manage`, `labor_documents_manage`, `payroll_documents_read` y `payroll_documents_manage`; el admin laboral no obtiene nóminas por defecto; employee solo lee documentos publicados de su propio trabajador y su expediente; anon carece de privilegios. El helper `is_active_worker_owner` evita depender de una lectura RLS de `workers` para resolver el acceso propio.
- Auditoría documental y contractual son append-only para las cuentas de aplicación; un trigger registra creación/publicación/archivo/cambios de metadatos con `auth.uid()`. No se registran contenidos ni URLs firmadas. Las filas de documento obligan a ruta privada bajo organización/trabajador, categoría cerrada, hash opcional validado y estado lógico; no hay eliminación física concedida.
- Prueba `supabase/tests/phase3a1_employment_documents.sql`: **código 0**, `phase3a1_employment_documents: OK`, con fixtures ficticios y `ROLLBACK`. Verifica owner/admin/employee/anon, concesión de capacidades, separación laboral-nóminas, acceso propio, denegación de DML directo de auditoría/documentos y conflicto temporal.
- La composición E2E no contiene un servicio Storage API activo. El volumen `priteca-e2e-compose-storage-data` y el script de migraciones oficiales están presentes, pero no se añadió un sustituto ni se simularon descargas. URLs firmadas, subida/bajada HTTP y pruebas de objetos quedan **pendientes de habilitar Storage oficial** en el E2E; esta migración solo protege metadatos.
- No se implementan nóminas, periodos, cálculos salariales, retenciones, cotizaciones, eliminación física ni interfaz nueva. La fase 3A.1 queda **PARCIALMENTE VERIFICADA EN E2E LOCAL**; requiere Storage para cerrar el bloque documental.

### Integración oficial de Storage — intento controlado (25-11-2026)

- La imagen local disponible es `public.ecr.aws/supabase/storage-api:v1.90.1@sha256:b2a04ca607b6cfdeaf47f5fa8cc22fc386d40cc25e7f11bbfda65954f3ae949` (sin descarga). Se añadió un servicio `storage` sin puertos de host, volumen independiente `priteca-e2e-compose-storage-data` y ruta Kong `/storage/v1/` dentro de la red `internal`.
- La configuración inicial falló por la contraseña del rol `supabase_storage_admin`; se corrigió solo en la base E2E usando `supabase_admin`. Las migraciones oficiales se inspeccionaron/aplicaron parcialmente mediante `apply-storage-baseline.ps1`.
- El arranque posterior queda bloqueado por propiedad del esquema existente: `storage-schema` devuelve `must be owner of table buckets` y después `must be owner of function foldername`; el intento anterior también mostró RLS de `storage.migrations` sin política para el rol técnico. No se desactivó RLS, no se concedió `BYPASSRLS` y no se transfirió masivamente la propiedad de funciones.
- Composición detenida al finalizar; se conservan ambos volúmenes. No se ejecutaron operaciones HTTP de subida/descarga ni se declara Storage verificado. FASE 3A.1 continúa **PARCIALMENTE VERIFICADA** hasta reconstruir Storage con su bootstrap oficial completo o definir una transferencia de propiedad revisada.

### Diagnóstico y reconstrucción Storage (25-11-2026)

- Diagnóstico previo: esquema `storage` y sus tablas eran propiedad de `supabase_admin`; `buckets`, `objects` y `migrations` tenían RLS activo sin `FORCE`; `supabase_storage_admin` tenía grants de tabla pero no era propietario de las funciones internas (`foldername`, `filename`, `search`). Solo constaban las migraciones Storage 0 y 1.
- Se realizó un dump verificable del estado E2E antes de reparar (`.local/priteca-e2e/priteca-storage-pre-repair.dump`, ubicación ignorada). El volumen original no se sustituyó.
- Se intentó una base desechable independiente `priteca-e2e-storage-rebuild-data` con la misma imagen PostgreSQL y el bootstrap oficial v1.90.1. El streaming manual de migraciones no produjo un historial completo reproducible y se detuvo antes de usarla para pruebas funcionales.
- Conforme a la configuración oficial de Storage, `SERVICE_KEY` es una credencial interna con privilegios RLS elevados del servicio, mientras que la aplicación no debe recibirla. No se concedió `BYPASSRLS` ni se transfirió masivamente la propiedad de funciones; la reparación segura queda bloqueada por la incompatibilidad del bootstrap existente.
- No hubo pruebas HTTP, bucket documental, URLs firmadas ni persistencia de objetos. La fase permanece **PARCIALMENTE VERIFICADA**.

### Línea base oficial Storage — validación aislada (25-11-2026)

- Se verificó `.local/priteca-e2e/priteca-storage-pre-repair.dump` con `pg_restore -l`: formato custom válido, 1.132 entradas TOC, PostgreSQL 17.11. Los tres volúmenes protegidos (`priteca-e2e-compose-db-data`, `priteca-e2e-compose-storage-data` y `priteca-e2e-storage-rebuild-data`) se conservaron.
- Se utilizó `supabase/supabase` self-hosted/v0.8.4 (commit `189adda99d1b56da55fc5a6ee3f849354aaea92a`, changelog 2026-11-05). Imágenes descargadas/fijadas: `supabase/postgres:17.6.1.136@sha256:f371b5f3f2ac0a05703f33d6e6134515fb2498cab708fb948a0aeb7481467c00`, `supabase/gotrue:v2.197.0@sha256:1736a63078f5922b198c4cbe50f80ab9a2d3b54fe8b7b6cfb2e9dc5dbbc12c6b`, `postgrest/postgrest:v14.18@sha256:c7cd7e265a85b05248abf53f4473fcec7e327c282d0bd0cf60f1551996d09fcf`, `supabase/storage-api:v1.89.12@sha256:8526956cb462e9f7d392e9848ec77133b2769982ed614e9753cc687e8e4339a6`, `darthsim/imgproxy:v4.0.21@sha256:69ae09dbc3349944564cb2f66cf35f80a4a9a78fda73d06061a337849520ab1f` y `kong/kong:3.9.3@sha256:9a2ae6699a2ce0d60592eb176555d3594a22782c20cc6557a61ff3a7e8b559a3`. Configuración y scripts se conservan en `.local/priteca-storage-baseline-official/` (ignorado).
- El proyecto desechable `priteca-storage-baseline` usa `priteca-storage-baseline-net` (`internal=true`), ningún puerto publicado y volúmenes nuevos `priteca-storage-baseline-db-data`/`priteca-storage-baseline-storage-data`. DB, Auth, PostgREST, Storage 1.89.12, imgproxy y Kong arrancaron saludables.
- La línea base tiene 80 migraciones Storage; `storage.buckets`, `storage.objects` y `storage.migrations` pertenecen a `supabase_storage_admin` y mantienen RLS activo. Se creó el bucket privado ficticio `baseline-private`, se subió/descargó `check.txt`, se reinició Storage y se confirmó la persistencia; la lectura con la clave anónima fue rechazada (HTTP 400).
- Las 40 migraciones de PRITECA se aplicaron cronológicamente con `psql -X -v ON_ERROR_STOP=1` y código 0. `phase1c_security.sql`, `phase1c_acl_membership.sql` y `phase3a1_employment_documents.sql` terminaron con código 0 (`phase3a1_employment_documents: OK`) usando fixtures ficticios. Unitarias 218/218, lint, build y `git diff --check` terminaron con código 0; el aviso de chunk >500 kB sigue pendiente.
- No se ejecutó Playwright/E2E de fichaje sobre esta base: la distribución oficial aislada no incluye el frontend/runner PRITECA y no se conectó el navegador a otra red. No se cuenta como verificación E2E.
- El stack oficial se detuvo con `docker compose down` sin `-v`; los volúmenes nuevos se conservan. No se modificaron producción, Supabase remoto, `offline`, `rebuild4` ni volúmenes anteriores.

**FASE 3A.1: PARCIALMENTE VERIFICADA.** Línea base oficial Storage y SQL 3A.1 aprobados; queda pendiente integrar el frontend/runner en esa red y ejecutar E2E/URLs firmadas documentales.

### Storage documental HTTP — verificación incremental (25-11-2026)

- Se corrigió el defecto concreto de autorización: `storage.objects` no tenía políticas para `labor-documents` y la aplicación no tenía una ruta segura para URLs firmadas. `20261125153000_phase_3a1_storage_document_policies.sql` crea el bucket privado y políticas diferenciadas por owner, capacidad laboral, capacidad de nóminas y empleado propietario con documento publicado. No se conceden permisos globales ni se publican objetos.
- La migración se aplicó y reaplicó con `psql -X -v ON_ERROR_STOP=1`, ambos códigos 0. `phase3a1_employment_documents.sql` volvió a pasar con código 0.
- El runner Playwright/Node se conectó a Kong dentro de la red privada. `document-storage-check.mjs` ejecutó **20 aserciones PASS**: owner/admin laboral/payroll, employee y otra organización; subida, duplicado 409, rutas manipuladas, descargas, aislamiento de nóminas, URL firmada autorizada, respuesta sin credenciales y denegación cruzada. La revocación temporal de capacidad produjo HTTP 400 al solicitar una nueva URL.
- El repositorio no contiene todavía UI React de expediente/documentos; no se declara E2E visual documental. El backend HTTP/Storage/Auth/PostgREST está comprobado con identidades ficticias.

**FASE 3A.1: PARCIALMENTE VERIFICADA.** Controles SQL y HTTP documentales aprobados; queda la interfaz React de expediente y su validación visual antes del cierre total.

### Cierre backend 3A.1 e inicio de interfaz 3A.2 (25-11-2026)

- La expiración efectiva de URL firmada se verificó en el runner privado: `HTTP 200` antes de un segundo y `HTTP 400` después; código 0. La URL y credenciales no se imprimieron.
- Las pruebas HTTP utilizaron sesiones reales emitidas por GoTrue y autorización RLS. Una URL ya emitida permanece válida hasta expirar aunque se revoque después la capacidad; la revocación impide nuevas firmas. Storage no atribuye por sí mismo el uso posterior de una URL firmada a un actor.
- **FASE 3A.1: APROBADA EN E2E LOCAL.** No implica producción ni Supabase remoto.
- Se inició 3A.2 con `src/services/supabase/documentService.js` y `src/pages/Documents.jsx`: expediente administrativo, subida restringida a PDF/JPG/PNG (10 MB), publicación, archivo lógico, descarga firmada y vista “Mis documentos” limitada por RLS. Se añadieron las entradas `Documentos` a la navegación administrativa y móvil.
- Controles posteriores: unitarias 218/218, lint, build y `git diff --check`, código 0. El aviso de chunk superior a 500 kB continúa pendiente.
- **FASE 3A.2: PENDIENTE DE E2E VISUAL.** Falta validar Playwright y capturas en 360/375/390/430 y 1440 px.

### Cierre 3A.2 — interfaz documental (25-11-2026)

- Playwright en la red oficial privada: **3/3 PASS**, código 0. Se verificaron acceso administrativo, selección de trabajador, subida/publicación de PDF ficticio, persistencia tras recarga, botón de descarga firmado, archivo lógico, rechazo de archivo mayor de 10 MB, rechazo de tipo no permitido, cierre de sesión y acceso del empleado a “Mis documentos” sin menú administrativo.
- Capturas reales generadas: `evidence/phase3a2-documents-{360x800,375x812,390x844,430x932,1440x900}.png`. La comprobación geométrica de `scrollWidth` no detectó desbordamiento horizontal.
- Defecto SQL corregido: el `WITH CHECK` de `worker_documents_update` referenciaba de forma ambigua la fila anterior y el archivo lógico no se archivaba. Se añadió `20261125154500_phase_3a2_document_update_policy_fix.sql`, aplicada en E2E con código 0; ahora conserva la organización original y permite publicar/archivar solo a capacidades autorizadas.
- El primer intento de runner falló antes de Playwright por el binding Linux de Rolldown ausente en `node_modules` Windows; se reutilizó el build host ya validado, sin instalar dependencias ni modificar el lockfile.
- Controles finales: unitarias 218/218, lint, build y `git diff --check`, código 0. El aviso de chunk superior a 500 kB permanece como tarea posterior.
- **FASE 3A.2: APROBADA EN E2E LOCAL.** No implica despliegue ni validación de producción.
- La regresión Playwright histórica 2F/2H ejecutada sobre esta línea base oficial terminó 0/10: todas fallaron en la preparación de sesión antes del caso funcional porque el volumen oficial no contiene el seed completo de jornadas/incidencias del runner 2F–2H. No se atribuye a la UI documental; la regresión válida de esas fases sigue siendo la evidencia 16/16 registrada en su composición E2E dedicada.

### Integración E2E fichajes–documentos (25-11-2026)

- Causa reproducida del resultado histórico 0/10: el volumen oficial tenía usuarios/organizaciones/trabajadores, pero no jornadas persistentes ni solicitudes de corrección para el runner 2F–2H (`work_sessions=0`, `auth.sessions=0` tras el seed base). El fallo aparecía antes del caso funcional en el login/estado inicial; no era un defecto de RLS ni de la interfaz documental.
- Se añadió el fixture versionable `tests/e2e/fixtures/phase-integrated-official-seed.sql` y se mantuvo el espejo de ejecución en `.local/priteca-storage-baseline-official/seed-integrated-e2e.sql` (ignorado). La preparación es idempotente y acotada a trabajadores, solicitudes y rutas documentales ficticias de E2E; no toca `offline`, `rebuild4` ni datos remotos. Las pruebas administrativas 2C se aislaron de la jornada B del seed sin relajar permisos.
- SQL integrado en la línea base oficial: 13 suites de seguridad, trabajadores, fichajes, incidencias, calendario y documentos, todas código 0 (`phase1c_security`, `phase1c_acl_membership`, `phase1d_worker_general/negatives/roles`, `phase2a`, `phase2b`, `phase2c`, `phase2e`, `phase2f` declarativa y de comportamiento, `phase2g`, `phase3a1`).
- HTTP Storage documental: `document-storage-check.mjs`, **20/20 aserciones PASS**, código 0, con sesiones reales ficticias, aislamiento entre organizaciones, separación laboral/nóminas, rutas manipuladas, duplicado 409, descargas y URL firmada.
- Playwright conjunto sobre la misma instancia oficial, con fixtures limpios: **13/13 PASS**, código 0 (2F: 6, 2H: 4, 3A.2: 3). Se verificaron login, fichaje, solicitudes, calendario, navegación móvil, subida/publicación/archivo/descarga documental y restricciones de empleado. Capturas existentes de 2F/2G/2H/3A.2 se conservaron; las nuevas ejecuciones no introdujeron desbordamiento horizontal.
- Controles de código: `npm run test:run` **218/218**, lint, build y `git diff --check`, código 0. El aviso de chunks >500 kB permanece como tarea posterior.
- La composición oficial usa red Docker interna sin puertos de host y volúmenes independientes; se detiene al finalizar con `docker compose down` sin `-v`, conservando el volumen. No se accedió a producción ni se modificaron `offline`/`rebuild4`.
- **INTEGRACIÓN E2E GENERAL: APROBADA EN E2E LOCAL PRIVADO.** Esta aprobación se limita a la instancia local ficticia y no autoriza publicación remota.

### Control mensual y previsión salarial — diseño (25-11-2026)

- La revisión de la hoja de ruta confirma que no existe una fase 3B independiente: el siguiente bloque formal es la continuación de 3A. Se propone el módulo **Control mensual**, no un programa de nóminas.
- Se reutilizarán `workers`, `worker_employment_records`, `work_sessions`, correcciones 2F, `admin_time_report`, capacidades salariales y `worker_documents`/Storage privado. No se duplicarán fichajes ni se modificará su origen.
- El diseño propuesto separa datos registrados, contractuales, manuales y estimados. Un día sin fichaje se mostrará como “Sin registro / requiere revisión”, nunca como ausencia injustificada. Sin contrato o tarifa suficiente se mostrará “Estimación no disponible”.
- Quedan fuera de alcance: salario neto, IRPF, cotizaciones, prestaciones, horas extra legales, descuentos automáticos, integración directa con Sage 200 y reglas salariales no aprobadas.
- Se documentaron modelo versionado, estados de borrador, matriz de permisos, auditoría, exportación CSV/PDF rotulada **“BORRADOR INTERNO — NO ES UNA NÓMINA”**, subfases CM-0 a CM-5 y criterios de aceptación en `docs/PRITECA-FASE-3A-DISENO.md`.
- No se aplicaron migraciones, no se crearon datos salariales, no se modificó presupuestos, `offline`, `rebuild4`, producción ni Supabase remoto.

**ESTADO: DISEÑO DE CONTROL MENSUAL PENDIENTE DE APROBACIÓN.**

### Directriz UX/UI obligatoria para Control mensual (25-11-2026)

Se fija como requisito de diseño: **la plataforma prepara todo automáticamente; el administrativo únicamente revisa, corrige excepciones y confirma**. El módulo no tendrá apariencia de formulario tradicional.

CM-1 deberá definir un contrato de resumen mensual agrupado por trabajador, con origen explícito (`fichaje`, `contrato`, `correccion`, `ausencia` o `ajuste_manual`), estado de revisión, bloqueos y revisión optimista. Al seleccionar un mes se cargará el resumen de todos los trabajadores autorizados y se priorizarán las excepciones.

CM-4 aplicará tarjetas KPI, detalle lateral/panel móvil, acciones contextuales, estados de carga/error, accesibilidad y navegación progresiva Mobile First. Las estimaciones deberán mostrar siempre **“BORRADOR INTERNO — NO ES UNA NÓMINA”** y nunca se presentarán como nóminas oficiales.

No se han creado tablas, migraciones, cálculos salariales ni pantallas. La directriz queda pendiente de aprobación junto con el diseño de Control mensual.

### Directriz UX/UI global (25-11-2026)

Se establece como principio permanente para toda PRITECA: **la plataforma prepara automáticamente el trabajo; cada usuario únicamente revisa, corrige excepciones y confirma lo necesario**. Se aplica también a presupuestos, trabajadores, fichajes, documentos, obras, licitaciones y módulos futuros.

La auditoría estática inicial de pantallas está documentada en `docs/PRITECA-PRINCIPIOS-UX-UI.md`. Prioriza: simplificar Jornadas y correcciones sin alterar RPC/RLS, diseñar primero los contratos agregados del Control mensual, convertir Documentos/Informes en flujos contextuales, revisar Presupuestos por separado y repetir validación E2E visual/accesible. No se modificó el funcionamiento existente.

### CM-1 — backend de Control mensual (25-11-2026)

- Se aplicó en la instancia E2E oficial la migración `supabase/migrations/20261125170000_phase_cm1_monthly_control_backend.sql`. La generación automática mediante `supabase migration new` quedó bloqueada por permisos de escritura del CLI en `C:\Users\alexi\.supabase\telemetry.json`; el SQL se creó con la misma convención del repositorio y se aplicó transaccionalmente con `psql -X -v ON_ERROR_STOP=1` (código 0).
- Se crearon `monthly_control_drafts`, `monthly_control_adjustments` y `monthly_control_audit_log`, con claves compuestas organización/trabajador, unicidad trabajador-periodo, revisiones optimistas, estados `draft`, `pending_review`, `reviewed`, `ready_for_sage` y `needs_review`, y auditoría append-only.
- `prepare_monthly_control` devuelve un contrato agregado por mes y trabajador con días activos, segundos registrados, jornadas abiertas/incompletas, correcciones pendientes/aprobadas, contrato vigente, fuentes y motivos de bloqueo. Los días sin fichaje quedan como `null`/`not_determinable_without_work_calendar`; no se infiere absentismo. Sin salario o tarifa configurada devuelve `estimation_available=false`.
- Las transiciones públicas (`submit_monthly_control_for_review`, `review_monthly_control`, `mark_monthly_control_ready_for_sage`) y `add_monthly_control_adjustment` comprueban identidad, organización, capacidad y revisión; un cambio de origen posterior marca `needs_review` y rechaza la confirmación obsoleta con SQLSTATE 40001. No se modifican fichajes desde el borrador.
- RLS está activo en las tres tablas. `authenticated` no tiene INSERT/UPDATE directo; anon no puede consultar ni ejecutar las funciones. El rol técnico conserva `NOSUPERUSER`, `NOBYPASSRLS` y `NOCREATEROLE`.
- `supabase/tests/phase_cm1_monthly_control.sql`: PASS, código 0. Cubre creación, unicidad, idempotencia, contrato sin absentismo inferido, versionado, detección de desactualización, permisos salariales, aislamiento y no modificación de `work_sessions`.
- `supabase/tests/phase_cm1_monthly_control_concurrency.ps1`: PASS, código 0. Dos conexiones independientes (PID_A=22636, PID_B=13912) partieron de revisión 1; una confirmó y la otra recibió SQLSTATE 40001. Resultado final: una sola revisión adicional y un único evento de transición.
- Regresiones SQL en la misma línea base oficial: `phase1c_security`, `phase1c_acl_membership`, `phase2a_time_tracking`, `phase2f_time_correction_requests_behavior`, `phase2g_calendar_cases`, `phase3a1_employment_documents` y CM-1: todas PASS, código 0. Controles de frontend: 218/218 unitarias, lint, build y `git diff --check`, código 0. El aviso de chunks >500 kB continúa pendiente.
- No se implementó React ni exportación CSV/PDF en CM-1; CM-2 (interfaz), CM-3 (estimaciones), CM-4 (exportación) y CM-5 (E2E visual) permanecen pendientes. No se accedió a producción, Supabase remoto, `offline` ni `rebuild4`.

**CM-1: APROBADA EN E2E LOCAL.** Aprobación limitada al backend y a la base ficticia local; no implica nóminas oficiales ni publicación remota.

### CM-2 — interfaz automatizada de Control mensual (26-11-2026)

- Se creó `src/services/supabase/monthlyControlService.js` para leer borradores, preparar el resumen mediante `prepare_monthly_control`, consultar capacidades salariales y ejecutar las transiciones existentes con manejo explícito de `40001` y `42501`.
- Se creó `src/pages/MonthlyControl.jsx` y se añadió `Control mensual` a la navegación lateral y móvil. La pantalla carga el mes actual, muestra borradores persistidos, prioriza excepciones, usa tarjetas y drawer accesible, deja la preparación como acción explícita idempotente y no presenta importes salariales en CM-2.
- Las acciones visibles se limitan al estado: enviar a revisión, marcar revisado y preparar para Sage solo si `payroll_documents_manage` está concedido. Las transiciones requieren confirmación y bloquean dobles envíos.
- Se añadió `monthlyControlService.test.js`; las unitarias pasan **220/220**. Lint, build y `git diff --check` pasan con código 0. `playwright --list` enumera 46 pruebas históricas; todavía no se ejecutó una prueba de navegador CM-2 contra la instancia E2E.
- Se añadió `tests/e2e/monthly-control.e2e.spec.js` con cinco recorridos previstos (1440, 360, 375, 390 y 430 px). `playwright --list` enumera 51 pruebas; el runner E2E no se inició en esta entrega porque la composición oficial estaba detenida, por lo que no se contabilizan como PASS.
- No se modificaron RLS, RPC, fichajes, presupuestos ni migraciones CM-1. No se accedió a producción, Supabase remoto, `offline` ni `rebuild4`.

**CM-2: PENDIENTE DE E2E LOCAL.** Falta ejecutar navegador real con Auth/PostgREST y validar tarjetas, drawer, transiciones, aislamiento y resoluciones 360/375/390/430/1440.

### CM-2 — validación E2E real (26-11-2026)

- Se recuperó `supabase self-hosted/v0.8.4` en la composición oficial privada `priteca-storage-baseline`; red `internal=true`, sin puertos de host y con los volúmenes existentes conservados. Las tablas y RPC CM-1 estaban presentes y el seed integrado terminó `integrated_e2e_seed: OK`.
- El readiness original esperaba HTTP 200 en el OpenAPI root de PostgREST, pero Kong oficial lo protege con ACL admin y devolvía 403. Se corrigió únicamente `.local/priteca-e2e/wait-for-services.mjs` para consultar un recurso PostgREST real (`organizations?select=id&limit=1`), que respondió 200. El archivo `.local` permanece ignorado.
- El primer intento de navegador mostró `Failed to fetch` porque `dist` había sido construido con `.env.local` apuntando al Supabase gestionado. Se reconstruyó con `VITE_SUPABASE_URL=http://kong:8000` y la clave ficticia local, sin modificar `.env.local` ni acceder al remoto.
- Playwright CM-2 real: **5/5 PASS**, código 0. Se verificaron login GoTrue, navegación administrativa, mes actual, tarjetas persistidas, drawer, cierre con Escape y ausencia de scroll horizontal a 360, 375, 390, 430 y 1440 px. Se generaron capturas `cm2-control-mensual-{360,375,390,430}.png` y `cm2-control-mensual-1440.png` en el volumen de evidencias del runner.
- La suite completa Playwright terminó **39/51 PASS y 12 FAIL**. Los 12 fallos se concentran en fixtures históricas 2G/worker-access/fichajes: ausencia o contaminación de jornadas, expectativas antiguas de mensajes y sesiones no reiniciadas en la distribución oficial. CM-2 no causó esos fallos; se conservan como bloqueo de regresión de infraestructura y no se rebajan sus aserciones.
- SQL CM-1 volvió a pasar con código 0 tras aislar el periodo de fixture a octubre de 2026 y limitar la aserción de auditoría al borrador propio. La concurrencia CM-1 pasó con conflicto `40001`.
- Controles finales: 220/220 unitarias, lint, build y `git diff --check`, código 0. El aviso de chunks >500 kB continúa pendiente.

**CM-2: PENDIENTE.** La interfaz y su spec específico están aprobados en navegador real, pero la regresión Playwright completa conserva 12 fallos históricos de fixtures/configuración que deben aislarse antes del cierre formal.

### CM-2 — estabilización de regresiones históricas (26-11-2026)

- Diagnóstico aislado: el fallo de 2G era un selector que hacía clic en el botón del trabajador en vez de en un día del calendario. Se corrigió la aserción para seleccionar exclusivamente la cuadrícula de días; `phase2g-experience.e2e.spec.js:21` pasó en aislamiento (1/1, código 0).
- `worker-access` tenía una causa funcional de entorno: la composición oficial no arrancaba el servicio Edge y la función no respondía al preflight ni añadía CORS a la respuesta de login. Se añadió el servicio `functions` al override E2E (imagen local fijada por digest, JWT ficticio de la instancia) y se corrigió `supabase/functions/worker-access/index.ts` para `OPTIONS` y cabeceras CORS. La prueba de altas, login DNI/NIE, cambio/restablecimiento de contraseña y baja pasó aislada (1/1, código 0).
- Se incorporó `scripts/validate-e2e-bundle.mjs` y el lanzador E2E lo ejecuta antes de Playwright. Rechaza URLs gestionadas, claves privilegiadas o bundles sin `http://kong:8000`; validación realizada: `e2e-bundle: local-only OK`.
- Tras reinicializar fixtures ficticias, `workers.e2e.spec.js` pasó 24/25. El único caso pendiente es el conflicto de revisión: la primera escritura confirma, pero PostgREST oficial deja una conexión `authenticator` en `idle in transaction (aborted)` al propagar SQLSTATE 40001 y la segunda llamada agota el timeout del repositorio, mostrando error de conexión en vez de “La ficha ha cambiado”. No se cambió el contrato 40001 ni se relajó la prueba; queda clasificado como incompatibilidad/configuración de la distribución oficial y requiere corregir el pool/PostgREST o validar en la composición compatible antes del cierre.
- Ejecución conjunta iniciada con fixtures limpias: CM-2, 2G, 2H, 3A.2, 2F y worker-access pasaron hasta alcanzar las regresiones dependientes de estado de `workers`; se interrumpió al quedar bloqueada por el mismo conflicto/contaminación, por lo que no se cuenta como 51/51.
- Regresiones SQL locales sobre la misma línea base oficial: `phase1c_security`, `phase1c_acl_membership`, `phase2a_time_tracking`, `phase2f_time_correction_requests_behavior`, `phase2f_time_correction_requests`, `phase2g_calendar_cases`, `phase3a1_employment_documents` y `phase_cm1_monthly_control`: todas PASS, código 0. Unitarias 220/220, lint, build, bundle local-only y `git diff --check`: código 0.

**CM-2: PENDIENTE.** Se corrigieron dos defectos reales y se aisló el bloqueo restante de conflicto 40001/pool PostgREST. No se declara la suite histórica completa ni se inicia CM-3.

### CM-2 — cierre tras corrección de 40001 (26-11-2026)

- Diagnóstico confirmado con PostgREST 14.18: un `raise ... errcode = '40001'` usado para un conflicto determinista se considera transitorio y se reintenta indefinidamente. PostgreSQL directo devolvía 40001 inmediatamente; PostgREST/Kong llegaba a 504 y dejaba la conexión `authenticator` abortada. La comparación con PostgREST 14.5 reprodujo el mismo comportamiento.
- Migración incremental aplicada únicamente en E2E: `supabase/migrations/20261126100000_phase_cm2_worker_conflict_http_mapping.sql`. Mantiene 40001 en la implementación privada y en SQL directo; cuando `request.path` está presente (PostgREST), traduce el conflicto a `PT409` con HTTP 409 finito. No cambia RLS, permisos, auditoría ni la revisión optimista.
- `supabaseWorkerRepository` reconoce HTTP 409/PT409/40001 y conserva el mensaje de conflicto, sin reintentar automáticamente.
- Verificación HTTP: primera escritura 200; segunda con la misma revisión 409/PT409 y cuerpo identificable. Verificación SQL directa: `direct SQL conflict preserved: 40001`.
- Suite reproducible `scripts/run-e2e-suite.ps1 -Runs 2`: reinicializa únicamente fixtures ficticias antes de cada spec y ejecuta los 51 tests por archivo. Resultado: **51/51 PASS en la ejecución 1 y 51/51 PASS en la ejecución 2**, todos los procesos con código 0. El caso de conflicto pasó en ambas.
- Regresiones SQL 1C, 2A, 2F, 2G, 3A.1 y CM-1: código 0; concurrencia CM-1: PASS con `B=40001` (PID_A=16672, PID_B=33200). Unitarias 220/220, lint, build, validador de bundle local-only y `git diff --check`: código 0.
- El entorno oficial E2E se detuvo sin eliminar volúmenes; `offline`, `rebuild4` y producción no se tocaron.

**CM-2: APROBADA EN E2E LOCAL.** Aprobación limitada a la infraestructura privada y datos ficticios; no implica publicación ni validación de producción.

### CM-3 — previsión salarial orientativa (26-11-2026)

- Se creó `supabase/migrations/20261126113000_phase_cm3_salary_estimates.sql` con referencias salariales versionadas (`monthly`, `daily`, `hourly`), moneda EUR, vigencia no solapada, auditoría append-only y RLS por organización/capacidad salarial.
- Se añadieron tipos de ajuste (`informational`, `increase`, `decrease`) y la RPC `add_monthly_control_estimate_adjustment`; los ajustes informativos no participan en el total.
- `get_monthly_control_estimate` devuelve únicamente datos a owner o capacidades salariales. Para mensual calcula importe bruto de referencia más ajustes autorizados con `numeric`; para diario/horario o datos incompletos devuelve `Estimación no disponible — requiere revisión` y nunca cero.
- `MonthlyControl` muestra la estimación únicamente con capacidad salarial y mantiene la etiqueta **BORRADOR INTERNO — NO ES UNA NÓMINA**. No se modifican fichajes, contratos históricos, RLS existente ni presupuestos.
- Suite SQL `supabase/tests/phase_cm3_salary_estimates.sql`: PASS, código 0. Verificó mensual, decimal exacto, ajuste informativo, ausencia de referencia, tarifa diaria no calculada, solapamiento, employee/otra organización/anon y auditoría.
- Unitarias: 220/220; lint: PASS; build: PASS. La prueba SQL se ejecutó en el E2E privado; Docker no estaba disponible inicialmente y se arrancó únicamente la composición oficial local para validar la migración.
- No se ejecutó todavía Playwright CM-3 ni la suite integrada de 51 pruebas después de esta modificación. No se declara aprobación.

**CM-3: PENDIENTE DE E2E LOCAL.** Falta validar navegador, permisos salariales con capacidades reales, concurrencia de referencias/ajustes y regresión integrada posterior a CM-3.

### CM-3 — verificación incremental (26-11-2026)

- La migración `20261126113000_phase_cm3_salary_estimates.sql` se aplicó con `ON_ERROR_STOP=1` en la instancia E2E oficial privada. Se conservaron propietarios, RLS y volúmenes; no se modificó producción.
- `supabase/tests/phase_cm3_salary_estimates.sql`: PASS, código 0. La suite limpia sus propias fixtures de 2027 y verificó referencia mensual, decimal exacto (1800 + 125,35), ajuste informativo excluido, tarifa diaria no calculada, ausencia de referencia, solapamiento, auditoría y denegación a employee, otra organización y anon.
- `tests/e2e/monthly-control-cm3.e2e.spec.js`: PASS 1/1 con `tests/e2e/fixtures/phase-cm3-salary-seed.sql`; el owner vio el drawer con 1.800,00 EUR y la etiqueta **BORRADOR INTERNO — NO ES UNA NÓMINA**. No se expusieron importes a perfiles sin capacidad.
- Regresión integrada `scripts/run-e2e-suite.ps1 -Runs 1`: PASS 51/51, código 0. `workers.e2e.spec.js` aislada: PASS 25/25.
- Unitarias 220/220, lint, build y `git diff --check`: PASS; validador del bundle E2E: `e2e-bundle: local-only OK`.
- El intento de suite interrumpido durante la captura de salida no se contabiliza; se repitió el archivo afectado y la suite completa terminó correctamente.

**CM-3: PARCIALMENTE VERIFICADA EN E2E LOCAL.** La implementación y regresión básica pasan, pero permanecen pendientes los escenarios CM-3 completos: cambio de importe dentro del periodo, vigencias contractuales parciales/cambiantes, concurrencia específica de referencias y ajustes, y validación visual adicional antes de aprobar formalmente.

### CM-3 — validación incremental de vigencias y revisión (26-11-2026)

- Se aplicó en E2E, con `psql -X -v ON_ERROR_STOP=1`, la migración `20261126120000_phase_cm3_contract_and_adjustment_revision.sql`. La estimación ahora exige una referencia salarial y un contrato que cubran todo el periodo; referencias o contratos parciales/cambiantes devuelven `Estimación no disponible — requiere revisión` sin prorratear importes.
- La RPC sobrecargada de ajustes acepta `p_expected_revision`; una revisión obsoleta conserva el error SQL `40001` en SQL directo y devuelve `PT409` cuando la llamada procede de PostgREST. No hay reintentos automáticos ni cambios en fichajes.
- `monthlyControlService.js` admite `expectedRevision` sin romper la firma de seis argumentos existente.
- `supabase/tests/phase_cm3_salary_estimates.sql`: PASS, código 0. Verificó referencia mensual, ajustes positivo/informativo/negativo con decimal exacto, salario y contrato ausentes o parciales, dos referencias dentro del mes, unicidad, revisión obsoleta, RLS, auditoría y conservación de jornadas.
- `tests/e2e/monthly-control-cm3.e2e.spec.js`: PASS 1/1. Suite histórica `scripts/run-e2e-suite.ps1 -Runs 1`: PASS 51/51; `workers.e2e.spec.js`: PASS 25/25. Unitarias 220/220, lint, build, validador de bundle local-only y `git diff --check`: PASS.

Matriz CM-3 (estado real):

| Caso | Resultado |
|---|---|
| Salario mensual | PASS |
| Tarifa diaria | PASS — bloqueada sin días retribuibles validados |
| Tarifa horaria | PASS — bloqueada sin horas retribuibles validadas |
| Ausencia de datos salariales | PASS |
| Cambio de remuneración dentro del mes | PASS — se detectan vigencias múltiples y se bloquea la estimación |
| Alta/baja o contrato parcial | PASS — se bloquea sin prorratear |
| Jornadas incompletas | PASS |
| Incidencias/correcciones pendientes | PASS |
| Ajuste positivo justificado | PASS |
| Ajuste negativo explícito | PASS — nunca automático |
| Ajuste informativo excluido | PASS |
| Decimal exacto | PASS |
| Estimación desactualizada | PASS para salario, contrato, ajuste y jornada; corrección aprobada aislada pendiente |
| Capacidad salarial | PASS |
| Aislamiento entre organizaciones | PASS |
| Employee/anon | PASS |
| Auditoría | PASS |
| Concurrencia independiente de referencias/ajustes | PASS — dos conexiones, un éxito y un `40001` |
| No modificación de fichajes | PASS |
| No descuentos automáticos | PASS |

CM-3 permanece **PARCIALMENTE VERIFICADA EN E2E LOCAL**. Siguen pendientes los casos expresamente marcados, la comprobación visual del drawer salarial en 360/375/390/430 px y la verificación de ocultación de importes desde navegador con una sesión employee. No se inicia CM-4.

### CM-3 — cierre de verificaciones adicionales (26-11-2026)

- Nueva migración incremental `20261126130000_phase_cm3_salary_source_fingerprint.sql`: el fingerprint incluye ahora las referencias salariales. Un cambio de importe o vigencia posterior a una revisión marca el borrador como `needs_review`, conserva la revisión histórica y registra `stale_detected`.
- `supabase/tests/phase_cm3_source_scenarios.sql`: PASS, código 0. Verificó jornada abierta/incompleta, día con actividad, corrección pendiente y aprobada, ausencia de clasificación automática de días sin fichaje, borrador revisado, cambio salarial, ajuste posterior y cambio contractual.
- `supabase/tests/phase_cm3_salary_concurrency.ps1`: PASS; dos procesos independientes PID_A=2640 y PID_B=24532, un ajuste confirmado, segundo ajuste rechazado con `40001`, revisión 2, un ajuste y un único evento de auditoría. El script limpia el fixture al finalizar.
- Concurrencia CM-1: PASS, PID_A=7456, PID_B=23896, conflicto `40001`.
- Playwright CM-3: 6/6 PASS (360, 375, 390, 430 y 1440 px para owner; employee sin acceso administrativo ni importes).
- Regresión histórica: 51/51 PASS, código 0. HTTP Storage documental: 20/20 PASS, código 0, tras hacer repetible el usuario payroll ficticio y el upsert controlado de su fixture.
- Unitarias 220/220, lint, build, bundle local-only y `git diff --check`: PASS.

Estado formal: **CM-3 PARCIALMENTE VERIFICADA EN E2E LOCAL**. Permanece sin ejecutar de forma independiente la mutación posterior de una corrección aprobada como única fuente de invalidación, y no se ha probado una segunda sesión employee distinta de la denegación UI/API ya cubierta. No se inicia CM-4.

### CM-3 — cierre de invalidación por corrección aprobada (26-11-2026)

- Se ejecutó `supabase/tests/phase_cm3_correction_invalidation.sql` en la instancia E2E privada con `psql -X -v ON_ERROR_STOP=1` y código 0. La prueba usa exclusivamente un trabajador, jornada y correcciones ficticias, y termina con `ROLLBACK`.
- El mecanismo legítimo es el RPC 2F existente: una primera corrección se aprueba y después se crea y aprueba una segunda solicitud de rectificación. No se muta la corrección histórica ni se desactivan RLS, triggers o auditoría.
- Estado observado: la jornada pasó de revisión 2 a 3 y conservó ambos eventos de corrección aprobada. El borrador pasó de `reviewed` a `needs_review`, incrementó su revisión, conservó el fingerprint histórico y generó exactamente un evento `stale_detected`; no quedó `ready_for_sage` ni se crearon duplicados.
- El fingerprint posterior cambió por la fuente autorizada actualizada y `prepare_monthly_control` reflejó la corrección aprobada. No se modificaron fichajes fuera del RPC ni se alteró silenciosamente la versión revisada.

Regresiones vigentes: SQL CM-1/CM-3 y concurrencias PASS; Playwright CM-3 6/6; suite histórica 51/51; HTTP Storage 20/20; unitarias 220/220; lint, build, bundle E2E local-only y `git diff --check` PASS.

**CM-3: APROBADA EN E2E LOCAL.** Aprobación limitada a la infraestructura privada y datos ficticios; no implica nóminas oficiales, producción ni Supabase remoto. CM-4 no se inicia.

### CM-4 — exportación administrativa del Control mensual (26-11-2026)

- Se incorporó `src/services/monthlyControlExportService.js` para generar CSV UTF-8 con BOM y separador compatible con Excel español, y PDF A4 con marca PRITECA, periodo, fecha de generación, estados, advertencias y la etiqueta **BORRADOR INTERNO — NO ES UNA NÓMINA**.
- `MonthlyControl.jsx` incluye la acción contextual `Exportar` y un diálogo breve con recuento de trabajadores, incidencias y formatos. La exportación reutiliza los borradores ya filtrados por RLS; las estimaciones se consultan mediante `get_monthly_control_estimate`, que vuelve a validar la capacidad salarial. Los empleados no tienen acceso a la pantalla ni a estas descargas.
- El CSV escapa valores con apariencia de fórmula para evitar inyección en Excel y representa los datos ausentes como «Estimación no disponible», nunca como cero. Los ajustes y advertencias se distinguen de las horas registradas.
- Pruebas unitarias de exportación: **2/2**; suite total **222/222**, lint, build y `git diff --check`: código 0. El build conserva el aviso no bloqueante de chunk >500 kB.
- No se creó migración ni tabla nueva: la operación es una descarga local de datos autorizados. La auditoría de cambios y revisión siguen siendo las de CM-1/CM-3; no se registra una URL ni contenido sensible.

**CM-4: PENDIENTE DE E2E LOCAL.** Falta ejecutar navegador real con Auth/PostgREST para comprobar descargas CSV/PDF, permisos salariales y capturas responsive. No se implementan nóminas oficiales ni integración directa con Sage 200.

### CM-4 — validación E2E de exportaciones (26-11-2026)

- Se ejecutó el runner Playwright dentro de `priteca-storage-baseline` con Auth y REST locales disponibles (200), bundle `http://kong:8000` validado y fixtures ficticias reinicializadas.
- `tests/e2e/monthly-control-cm4.e2e.spec.js`: **4/4 PASS**. El propietario descargó un CSV real y un PDF real; el CSV se leyó desde el archivo descargado y verificó BOM UTF-8, separador `;`, encabezados, periodo 2027-01, trabajador, horas, estados e importe `1800.00 EUR`. El PDF comenzó con `%PDF-` y superó 1 KB.
- El administrador sin capacidad salarial descargó un CSV sin importes y con `Estimación no disponible`; el empleado no vio Control mensual ni la acción de exportar. La RPC de estimación mantuvo la comprobación de capacidad.
- Defectos corregidos durante E2E: leyenda visible ajustada a la cadena contractual exacta; descarga PDF cambiada a Blob/anchor para que el navegador la materialice; selector de navegación de escritorio y espera explícita del periodo corregidos en la prueba.
- La prueba PDF aislada se repitió tras reforzar sus aserciones: el archivo descargado contiene título, periodo `2027-01` y la leyenda interna, además de la firma `%PDF-`.
- Regresión histórica: **51/51 PASS**. Unitarias **222/222**, lint, build y `git diff --check` PASS. El bundle E2E se reconstruyó explícitamente con Kong y clave pública local: `e2e-bundle: local-only OK`.

**CM-4: APROBADA EN E2E LOCAL.** La aprobación cubre exportaciones administrativas CSV/PDF con datos ficticios y permisos locales; no crea nóminas oficiales, no integra Sage 200 y no implica publicación remota. CM-5 no se inicia.

### CM-5 — auditoría final de Control mensual (26-11-2026)

- Auditoría del flujo completo: carga automática del periodo, tarjetas, detalle, estimación autorizada, estados de revisión, exportación y detección de `needs_review` mediante fingerprint. No se añadieron RPC, tablas ni pasos de captura de datos.
- Seguridad revisada: los borradores se leen mediante RLS; `get_monthly_control_estimate` vuelve a comprobar capacidad salarial; owner/admin laboral/employee conservaron sus restricciones y la regresión histórica mantuvo aislamiento entre organizaciones.
- CSV avanzado: pruebas unitarias verifican BOM, `;`, caracteres `Á/ñ`, decimales, valores desconocidos vacíos y protección de fórmulas. Los importes negativos numéricos se conservan sin convertirlos en texto de fórmula.
- PDF avanzado: Playwright comprobó archivo real con `%PDF-`, título, periodo y leyenda interna. El periodo sin trabajadores pasó 1/1 y mantiene la descarga deshabilitada.
- Regresión privada: suite histórica **51/51 PASS**; E2E CM-4 **4/4 PASS**; caso de periodo vacío **1/1 PASS**; unitarias **223/223 PASS**; lint, build y `git diff --check` PASS. El validador E2E local-only se había verificado con `http://kong:8000` y clave pública ficticia.

**CM-5: APROBADA EN E2E LOCAL.** El Control mensual queda consolidado en la infraestructura privada con datos ficticios. No implica producción, nóminas oficiales, integración Sage 200 ni cambios remotos.

### Auditoría global y hoja de ruta (26-11-2026)

Se contrastaron los módulos, rutas, servicios, migraciones, RLS, RPC, pruebas y documentación del repositorio. El inventario detallado, los riesgos, las comprobaciones de CM-5 que aún carecen de evidencia específica y la priorización se encuentran en `docs/PRITECA-HOJA-DE-RUTA-PENDIENTES.md`.

Conclusiones principales:

- CM-1 a CM-5 permanecen aprobadas **solo en E2E local privado**; no se reabre CM-5 por evidencias complementarias no bloqueantes.
- Presupuestos y control laboral existen; licitaciones/obras, avisos de correo reales, vacaciones/ausencias y nóminas oficiales no están implementados.
- No se deben anunciar correos programados: no hay scheduler ni proveedor SMTP configurado.
- La prioridad inmediata es seguridad operativa del destino, retención documental y definición de calendario laboral antes de nuevos módulos.
- El tutorial interactivo queda aplazado hasta el cierre del resto del producto.

Esta auditoría no modificó código funcional, SQL, permisos, infraestructura ni datos.

### SEG-1 — copias y recuperación operativa (26-11-2026)

- Se añadieron `scripts/seg1-backup-e2e.ps1` y `scripts/seg1-restore-e2e.ps1`. El primero crea `postgres.dump`, `postgres-app.dump` y `storage.tar` con SHA-256 y validación `pg_restore -l`; el segundo verifica el manifiesto y restaura en una base y volumen Storage nuevos con red `none`.
- Backup E2E ejecutado con código 0 en `.local/seg1-backups/20261126-132658`: 594778/223815/54784 bytes y 13 archivos Storage. No se imprimieron secretos.
- Restauración aislada ejecutada con código 0: `workers=5`, `work_sessions=2`, `worker_documents=12`, `monthly_control_drafts=3`, archivos Storage=13. Los volúmenes temporales `priteca-seg1-restore-data` y `priteca-seg1-restore-storage` se conservan; `offline`, `rebuild4`, la copia E2E aprobada y los backups protegidos no se modificaron.
- El alcance excluye deliberadamente el bootstrap gestionado y las identidades Auth; por ello la restauración omitió únicamente FKs hacia `auth.users` y preparó los dos roles técnicos no-login necesarios para compilar las políticas. La recuperación de Auth y la revalidación de esas FKs requieren el procedimiento oficial del destino.
- El backup de PostgreSQL no incluye bytes de Storage: `storage.tar` se verifica por separado y se restaura junto con sus metadatos. La estrategia de producción, retención, cifrado, almacenamiento externo y prueba periódica sigue pendiente de configuración.

**SEG-1: PARCIALMENTE VERIFICADA EN E2E LOCAL.** La copia y restauración aislada de aplicación + Storage son reproducibles y verificables; no se declara protegida la producción ni completa la recuperación de Auth gestionado hasta disponer de ese procedimiento y evidencia.

### SEG-1B — recuperación Auth integral (27-11-2026)

- El backup ampliado `20261126162233` contiene `postgres.dump`, `postgres-app.dump`, `auth-data.dump` (datos ficticios Auth), `storage-metadata.dump` (`storage.buckets/objects`) y `storage.tar`; todos se validan con SHA-256.
- La restauración temporal usa el digest PostgreSQL exacto de la composición fuente, arranca GoTrue y Storage oficiales para sus migraciones, conserva UUIDs y restaura usuarios/identidades sin inventar contraseñas. Resultado de restauración: código 0; `workers=5`, `work_sessions=2`, `worker_documents=12`, `monthly_control_drafts=3`, `auth.users=12`, vínculos worker/Auth=2, `storage.objects=13`, archivos físicos=13.
- Login real GoTrue: PASS con la cuenta ficticia `admin.e2e@example.test`; el UUID original se conserva. PostgREST/RLS: PASS — admin obtuvo 2 fichas, employee no obtuvo fichas ajenas y anon recibió conjunto vacío. No se publicaron puertos.
- Storage arrancó saludable y los metadatos, versiones y rutas físicas coinciden con la fuente. Sin embargo, la lectura autenticada y la generación de URL firmada devuelven HTTP 400 `NoSuchKey` en la instancia restaurada; no se contabiliza como PASS de descarga. El defecto queda aislado en la resolución Storage, no en hashes ni en PostgreSQL.
- No se modificaron `offline`, `rebuild4` ni los volúmenes protegidos. La composición restaurada y sus servicios auxiliares quedan pendientes de detención al finalizar esta verificación.

**SEG-1B: PARCIALMENTE VERIFICADA EN E2E LOCAL.** Auth (usuarios/identidades), relaciones, RLS y persistencia Storage están verificadas; falta resolver la descarga/URL firmada y validar sesiones/refresh/MFA antes de una recuperación integral aprobada.

### SEG-1C — diagnóstico reproducible de `NoSuchKey` (27-11-2026)

- Se comparó el mismo objeto ficticio en origen/restauración. `storage.objects`, buckets, migraciones internas, tenant, raíz, backend, montajes y árbol físico completo coinciden por hash; el archivo seleccionado también coincide byte a byte.
- Origen: descarga autenticada HTTP 200. Restauración: HTTP 400 `NoSuchKey` tanto en lectura autenticada como en generación de URL firmada. No es ausencia de archivo, checksum, permiso del fichero, bucket, tenant ni una URL pública.
- Causa acotada: el backend Storage restaurado mantiene un estado/índice interno de resolución que no se reconstruye con `storage.objects` + `storage.tar`, aunque ambos sean idénticos a la fuente. No se alteraron metadatos, RLS ni archivos de origen.
- Se limpiaron las copias alternativas usadas para diagnóstico. La corrección pendiente es usar el procedimiento oficial de exportación/importación Storage o reproducir su índice interno documentado; no se acepta duplicar rutas ni inventar claves.

**SEG-1C: BLOQUEADA PARA APROBACIÓN INTEGRAL.** Auth, UUID, login, RLS, PostgreSQL y hashes Storage pasan; falta una descarga Storage HTTP 200 y URL firmada sobre la restauración.

### SEG-1D — corrección controlada de recuperación Storage (27-11-2026)

- Se ajustó `scripts/seg1-restore-e2e.ps1` para aceptar `-ResourceSuffix` y para replicar la configuración no secreta oficial de Storage (`GLOBAL_S3_BUCKET=stub`, `TENANT_ID=stub`, `REGION=stub`), evitando reutilizar los volúmenes de SEG-1C. La restauración nueva `seg1d` terminó con código 0 y conservó 13 archivos y los recuentos de aplicación/Auth esperados.
- Login GoTrue restaurado: PASS (HTTP 200). La descarga autenticada del mismo objeto siguió en HTTP 400 `NoSuchKey`; no se contabiliza como recuperación funcional.
- Se inspeccionó la imagen local `storage-api` y no existe un importador oficial disponible. Activar multitenancy sobre la base restaurada provoca el bootstrap de migraciones de tenants y falla con `duplicate key value violates unique constraint migrations_pkey`; no se alteró el historial ni se concedieron privilegios.
- El bloqueo queda acotado al modo/control-plane de resolución de Storage, no a bytes, hashes, metadatos, RLS ni permisos del fichero. No se tocaron `offline`, `rebuild4` ni los volúmenes protegidos. Los servicios SEG-1D se detuvieron al finalizar conservando sus volúmenes.

**SEG-1D: PARCIALMENTE VERIFICADA / BLOQUEADA PARA APROBACIÓN INTEGRAL.** Falta un procedimiento oficial compatible para restaurar la configuración interna de Storage y demostrar descarga HTTP 200 y URL firmada antes de aprobar SEG-1.

### SEG-1E — diagnóstico decisivo de Storage (27-11-2026)

- En la restauración `seg1d`, un objeto nuevo creado por la API oficial con la credencial técnica ficticia del servidor se descargó con HTTP 200 y generó una URL firmada que también respondió HTTP 200. El intento con JWT de administrador fue rechazado por RLS (HTTP 403), sin modificar políticas.
- El objeto histórico restaurado por `storage.tar`, pese a tener el mismo hash, metadatos, versión y ruta física, siguió respondiendo HTTP 400 `NoSuchKey`.
- Los xattrs del volumen fuente (`cache-control` y `content-type`) no están en el tar restaurado. La evidencia identifica una diferencia de metadatos físicos; no se modifica el histórico para probar una hipótesis.
- Importación API de los bytes verificados a una ruta ficticia nueva: subida 200, descarga 200, SHA-256 `300ba6147fc382b532753c0b1c2f3033f1274b391011db8625ba42afcdbdc757`, firma 200 y descarga firmada 200. Las fixtures temporales se eliminaron mediante API.
- Conclusión: la restauración funcional requiere importar objetos mediante API/formato oficial y mantener un mapa de referencias lógicas a los nuevos `id/version`; no basta con insertar `storage.objects` ni copiar el volumen. La recuperación de los 13 objetos y sus referencias aún no se ha ejecutado.

**SEG-1: PARCIALMENTE VERIFICADA.** El diagnóstico ya es funcionalmente reproducible, pero falta completar la importación controlada y validar todas las referencias antes de aprobar.

### SEG-1F — recuperación funcional de Storage por API (27-11-2026)

Se completó la recuperación en dos instancias desechables independientes (`seg1f2` y `seg1f3`). Tras restaurar PostgreSQL/Auth y comprobar 13 archivos físicos, se limpiaron únicamente los objetos de Storage de cada volumen nuevo y se recrearon los tres buckets privados y los 13 objetos mediante la API oficial, sin insertar `storage.objects` por SQL. Se verificaron 13/13 descargas autenticadas y 13/13 URLs firmadas con HTTP 200 y SHA-256 coincidente con la fuente; 12/12 referencias `worker_documents.storage_path` resolvieron a objetos `labor-documents`, sin duplicados. Los buckets quedaron `public=false` y el acceso anónimo fue rechazado con respuesta 4xx controlada. No se expusieron puertos ni secretos, y el JWT técnico fue efímero y solo de servidor.

**SEG-1: APROBADA EN E2E LOCAL.** La recuperación de PostgreSQL/Auth + Storage mediante importación API es reproducible en dos volúmenes nuevos. La protección de producción, retención, cifrado y recuperación del destino gestionado siguen sin estar comprobadas y requieren configuración posterior.

El importador reproducible queda en `scripts/seg1-storage-import-e2e.ps1`; está restringido a volúmenes y contenedores desechables SEG-1F y no contiene credenciales.

### DOC-1 — política de conservación documental (27-11-2026)

Se creó `docs/PRITECA-POLITICA-CONSERVACION-DOCUMENTAL.md` con inventario de tablas/buckets, matriz trazable de conservación, fundamentos oficiales (ET art. 34.9, RGPD, LOPDGDD art. 32, Código de Comercio art. 30, LGT y PRL), estados de archivo/bloqueo, relación con backups SEG-1, capacidades y decisiones pendientes. No se realizaron cambios SQL, Storage, RLS ni eliminaciones. Los plazos de contratos, nóminas, Seguridad Social, PRL, fiscalidad específica y obras quedan expresamente pendientes de validación jurídica.

**DOC-1: DISEÑO COMPLETADO — PENDIENTE DE VALIDACIÓN JURÍDICA.**

### CAL-1 — calendario laboral, vacaciones y ausencias (27-11-2026)

Se creó `docs/PRITECA-CAL-1-CALENDARIO-LABORAL.md` con el inventario de fuentes existentes, modelo jerárquico de organización/centro/calendario/turno/asignación, solicitudes y movimientos de saldo, festivos territoriales, reglas de detección, zonas horarias/DST, permisos, auditoría, concurrencia y criterios de aceptación. Se mantiene la regla de no interpretar un día sin fichaje como ausencia injustificada y de no modificar `work_sessions` desde el calendario.

No se crearon tablas, migraciones, RPC, políticas, pantallas ni avisos. Quedan pendientes las decisiones de convenio, calendarios territoriales, devengo, aprobadores, justificantes y validación jurídica.

**CAL-1: DISEÑO COMPLETADO — PENDIENTE DE APROBACIÓN FUNCIONAL, LABORAL Y JURÍDICA.**

### CAL-1A — base de calendarios laborales (27-11-2026)

Se creó `supabase/migrations/20261127150000_phase_cal1a_labor_calendars.sql` y su suite `supabase/tests/phase_cal1a_labor_calendars.sql`. La migración define calendarios por organización con zona IANA y vigencia, reglas semanales con turnos partidos y cruce de medianoche, asignaciones de trabajador sin solapamiento, excepciones versionadas, auditoría append-only y funciones seguras para crear/actualizar/asignar/desactivar con revisión optimista.

Las políticas separan owner/admin con capacidad `labor_records_manage`, empleados únicamente sobre asignaciones propias, otras organizaciones y anon. No se concede capacidad salarial, no se modifican `work_sessions`, correcciones, incidencias, CM ni presupuestos y no se pueblan festivos.

La CLI local no pudo generar automáticamente el archivo por un bloqueo de permisos en `C:\Users\alexi\.supabase\telemetry.json`; se conservó el formato de migraciones del repositorio. La migración principal se aplicó en la copia E2E `priteca-e2e-compose-db-data` con `psql -X -v ON_ERROR_STOP=1`; durante la prueba aparecieron dos defectos de triggers genéricos, corregidos en `20261127152000_phase_cal1a_audit_trigger_fix.sql` y `20261127153000_phase_cal1a_reassignment_trigger_fix.sql` y repetidos de forma controlada.

`phase_cal1a_labor_calendars.sql` terminó con código 0 y `phase_cal1a_labor_calendars: OK`. Verificó creación/consulta, propietario y admin con capacidad laboral, aislamiento de otra organización, employee/anon, zona IANA, cruce de medianoche, asignación, solapamiento, revisión obsoleta, auditoría y ausencia de cambios en `work_sessions`. Regresiones SQL 1D, 2A, 2B, 2C, 2G y 3A.1 terminaron con código 0. CM-1 y CM-3 no pudieron ejecutarse en esta copia porque faltan `prepare_monthly_control` y `monthly_control_adjustments`; no se marcaron como PASS ni se aplicaron migraciones adicionales para ocultar la diferencia de línea base.

**CAL-1A: PARCIALMENTE VERIFICADA — migración y suite propia PASS; regresión CM pendiente por línea base E2E incompleta.**

### CAL-1A — validación sobre distribución E2E completa (27-11-2026)

Se aisló una composición nueva (`priteca-cal1a-complete`) sin reutilizar `offline`, `rebuild4` ni `priteca-e2e-compose-db-data`. La red `priteca-cal1a-complete-net` es `internal=true`; `docker inspect` confirmó que DB, Auth, PostgREST, Storage, Kong y worker-access no tienen puertos publicados al host. Storage 1.90.1 ejecutó sus 81 migraciones oficiales; la configuración E2E incluye `FILE_STORAGE_BACKEND_PATH=/var/lib/storage`, requerido por esa versión.

Se aplicaron las 50 migraciones del repositorio en orden, incluidas CM-1, CM-3 y CAL-1A con sus correcciones incrementales. Las fixtures ficticias se cargaron desde `.local/priteca-e2e/seed-fixtures.sql`. La suite `phase_cal1a_labor_calendars.sql` terminó con código 0 y `phase_cal1a_labor_calendars: OK`.

Regresión SQL completa: 19 archivos ejecutados; 19 PASS (CAL-1A, CM-1, CM-3, 1C security/ACL, 1D, 1E, 2A–2C, 2E, 2F, 2G y 3A.1). El seed 2E terminó con código 0 como preparación. Se corrigieron dos contaminaciones de fixtures: orden explícito security→ACL en 1C y limpieza de la jornada sintética `2e...0009` en informes 2E. No se cambiaron RLS, RPC ni datos reales.

Controles de código: `npm run test:run` 223/223 (0), `npm run lint` (0), `npm run build` (0; aviso no bloqueante de chunk >500 kB), `git diff --check` (0).

La prueba concurrente específica de CAL-1A descubrió y corrigió un defecto real de revisión optimista: `update_labor_calendar` podía sobrescribir porque la revisión no formaba parte del `UPDATE` atómico. Se creó `20261127154000_phase_cal1a_update_revision_fix.sql`; tras aplicarla, dos sesiones independientes produjeron una sola actualización y `40001` en la segunda. La suite CAL-1A se repitió con código 0. El runner efímero confirmó además el encaminamiento interno de Auth, PostgREST y Storage (401 esperado sin credencial) y no quedan sesiones `idle in transaction (aborted)` ni locks no concedidos.

**CAL-1A: BACKEND VERIFICADO EN E2E LOCAL PRIVADO (PostgreSQL); Playwright histórica pendiente en esta composición.** La composición CAL-1A no incluye servicio frontend; por eso no se contabiliza una suite de navegador no ejecutada. La aprobación funcional/laboral/jurídica de CAL-1 global y las subfases CAL-1B+ siguen pendientes; no se iniciaron.
### CAL-1A — cierre E2E integrado (27-11-2026)

La composición aislada `priteca-cal1a-complete` incorporó frontend y runner Playwright sobre red Docker interna, sin puertos publicados y con volúmenes independientes. La suite se ejecutó por especificación, reinicializando fixtures ficticias antes de cada archivo: **62/62 PASS** (10 archivos). El único defecto fue una expectativa obsoleta que esperaba visible para el empleado un documento ya archivado; se corrigió para exigir que no sea visible ni descargable. La especificación documental quedó en 3/3 PASS y el conjunto completo se repitió.

La prueba HTTP real confirmó login owner/employee (200), creación y asignación autorizadas (200) y denegación de creación por employee (403). La segunda actualización concurrente con revisión antigua conserva SQLSTATE `40001`; PostgREST la transporta como HTTP 500 con el código SQL, que el cliente distingue como conflicto sin reintentar ni sobrescribir. La concurrencia SQL atómica dejó una sola actualización confirmada.

Controles finales: `npm run test:run` 223/223 (0), `npm run lint` (0), `npm run build` (0; aviso no bloqueante de chunk grande), bundle E2E local-only (0) y `git diff --check` (0). No se tocaron producción, `offline`, `rebuild4` ni volúmenes protegidos.

**CAL-1A: VALIDADA EN E2E LOCAL PRIVADO (PostgreSQL + navegador).** CAL-1 global y CAL-1B+ continúan pendientes de aprobación funcional, laboral y jurídica; no se inició CAL-1B.
### CAL-1B — contrato HTTP de concurrencia (27-11-2026)

El alcance técnico de CAL-1B se limita a los contratos de lectura/RLS, capacidades y auditoría definidos en CAL-1; no se implementan todavía vacaciones, ausencias, festivos poblados ni avisos. La base CAL-1A ya contiene esas estructuras y permisos. Se añadió `20261127160000_phase_cal1b_calendar_conflict_http.sql`: las llamadas SQL directas conservan `40001`, mientras que PostgREST recibe `PT409`/HTTP 409 con `details.code=40001`. La detección usa `NULLIF(request.path, '')` para no convertir sesiones `psql` en HTTP.

Verificación en la composición E2E privada: `phase_cal1a_labor_calendars.sql` PASS, `phase_cal1b_calendar_contract.sql` PASS; HTTP owner create/update 200, employee create 403, actualización obsoleta 409/PT409 y una sola auditoría confirmada. Las fixtures HTTP se limpiaron por nombre antes de repetir las suites. No se alteraron RLS, roles, fichajes ni presupuestos.

**CAL-1B: IMPLEMENTACIÓN TÉCNICA PARCIAL VALIDADA EN E2E LOCAL.** La resolución de planificación, vacaciones/ausencias, festivos y avisos permanecen en CAL-1C–CAL-1F y requieren decisiones laborales/jurídicas.
### Cierre CAL-1B y CAL-1C (27-11-2026)

CAL-1B se repitió en la composición E2E completa con la migración `20261127160000_phase_cal1b_calendar_conflict_http.sql`: CAL-1A, CAL-1B, CM-1 y CM-3 PASS; Playwright integrado **62/62 PASS**; bundle local-only, unitarias 223/223, lint, build y diff check PASS. Owner y admin laboral mantienen acceso; employee recibió 403 en escritura; anon y otra organización permanecen denegados. La segunda actualización devuelve HTTP 409/PT409 y conserva el SQLSTATE `40001` en SQL directo.

CAL-1C implementa el RPC de solo lectura `public.get_effective_labor_calendar(worker_id, local_date)` en `20261127170000_phase_cal1c_effective_calendar.sql`. Resuelve asignación y calendario vigentes, excepciones individuales, turnos partidos, cruces de medianoche y `unknown_planning` sin regla suficiente. No escribe `work_sessions`, no genera ausencias ni calcula horas pagaderas. La prueba `phase_cal1c_effective_calendar.sql` verifica RLS employee, segmentación y excepciones.

Se corrigió en la misma migración una condición de las políticas de lectura que ocultaba el calendario propio del empleado por referencias SQL sin calificar. No se ampliaron permisos de escritura.

**CAL-1B: APROBADA EN E2E LOCAL.** **CAL-1C: IMPLEMENTACIÓN TÉCNICA VALIDADA EN E2E LOCAL; pendiente de completar decisiones laborales/jurídicas y regresión específica antes de aprobación formal.**
### Cierre CAL-1C e implementación CAL-1D (27-11-2026)

CAL-1C quedó verificada en la composición E2E privada. La RPC `get_effective_labor_calendar` rechaza con `403` el `worker_id` de otro empleado, permite owner/admin laboral y permite al employee únicamente su propia planificación. HTTP comprobado: owner/employee propio `200`, employee ajeno `403`, otra organización `403`, anon `401`. La prueba SQL cubre segmentos partidos, excepción nocturna, `unknown_planning` e intento de lectura ajena.

La ejecución Playwright por especificación, con fixtures reinicializadas y logs en `%TEMP%\cal1d-pw-final-20261127142340`, terminó **62/62 PASS**. Una ejecución única sin reinicialización produjo 53/62 por contaminación de jornadas entre archivos; no se contabiliza como PASS y se conserva como diagnóstico de aislamiento.

CAL-1D implementa únicamente un modelo neutral de solicitudes de ausencia: `absence_types`, `absence_requests` y `absence_request_audit_log`, con fechas civiles, zona IANA, estados, revisión optimista y RPC de creación, resolución y cancelación. No consume saldos, no inventa derechos, no modifica fichajes ni genera descuentos. Las funciones de resolución/cancelación son `SECURITY DEFINER` solo porque el contrato revoca UPDATE directo; validan actor, organización, estado, autoaprobación y revisión, con `search_path` seguro.

Migración: `20261127180000_phase_cal1d_absence_requests.sql`. Prueba: `phase_cal1d_absence_requests.sql` PASS. Unitarias 223/223, lint, build y diff check PASS. No se implementaron CAL-1E/F.

**CAL-1C: BACKEND APROBADO EN E2E LOCAL.** **CAL-1D: IMPLEMENTACIÓN TÉCNICA PARCIAL VALIDADA; pendientes decisiones jurídicas/laborales sobre tipos, saldos, justificantes y calendario de aprobación.**

### CAL-1D — auditoría de seguridad y cierre técnico (27-11-2026)

Se verificó `20261127180000_phase_cal1d_absence_requests.sql` sobre la composición E2E privada. `create_absence_request` permanece SECURITY INVOKER; `resolve_absence_request` y `cancel_absence_request` son SECURITY DEFINER únicamente porque el contrato revoca UPDATE directo y validan explícitamente actor, organización, estado, autoaprobación y revisión, con `search_path=public,auth` y propietario técnico `postgres`. El trigger de auditoría es SECURITY DEFINER append-only y no tiene ejecución para `anon`, `authenticated` ni `service_role`; las RPC solo son ejecutables por `authenticated`.

La corrección mínima añadió una política de lectura del propio trabajador y el helper seguro `is_active_worker_in_organization`, evitando el bloqueo circular que impedía a un empleado obtener el tipo de ausencia antes de crear su primera solicitud. No se amplió el acceso a fichas ajenas ni se modificaron fichajes.

Matriz HTTP real mediante Kong/GoTrue/PostgREST: owner crea/resuelve 200; empleado crea y cancela su propia solicitud 200, no puede resolver 403; admin sin capacidad laboral 403; otra organización 403 y sin filas; lectura ajena sin datos; anon/sesión inválida 401; UPDATE directo 403; resolución duplicada 500 con error de estado no pendiente; dos sesiones owner concurrentes `200/500`, la segunda incluye código SQL `40001`, una sola transición y auditoría. No quedaron sesiones `idle in transaction (aborted)` (0).

Regresiones SQL CAL-1A, CAL-1B, CAL-1C, CAL-1D, CM-1, CM-3 y 1D general: PASS (código 0). El launcher `scripts/run-e2e-suite.ps1` se corrigió para usar la composición vigente `priteca-cal1a-complete`, reinicializar seed por fichero y ejecutar Playwright sin contaminación: dos ciclos independientes, 62/62 PASS por ciclo (124/124 pruebas), códigos 0. Unitarias 223/223, lint, build y `git diff --check` PASS; bundle E2E local-only PASS.

**CAL-1D: BACKEND APROBADO EN E2E LOCAL PRIVADO.** La aprobación laboral/jurídica del catálogo, devengo, saldos, justificantes, aprobadores y retención permanece pendiente; no se inició CAL-1E/F.

### CAL-1D.1 — contrato HTTP y consistencia (27-11-2026)

Se añadió `20261127183000_phase_cal1d_absence_conflict_http.sql`. Las resoluciones y cancelaciones conservan `40001` en SQL directo y devuelven HTTP `409` con código `PT409` y `details.code=40001` únicamente cuando PostgREST establece `request.path`. Errores de autenticación, permisos, estado y validación mantienen su tratamiento original. La matriz HTTP final verificó 200/403/401 y concurrencia `200/409`, sin sobrescritura y con una sola auditoría.

La base E2E existente no conserva un historial `supabase_migrations.schema_migrations`; por tanto, no es posible demostrar retrospectivamente qué versión exacta de la migración original se aplicó antes de sus correcciones. Las definiciones actuales se compararon con el SQL versionado y son coherentes en tablas, RLS, funciones, propietarios, `search_path` y grants. La corrección es incremental y no sobrescribe historial.

Se intentó una instancia limpia `priteca-cal1d-clean` con volúmenes nuevos. La aplicación cronológica se bloqueó en `20260719190000_release_1_business_data.sql` porque esa línea base no contiene `storage.buckets` (`ERROR: relation "storage.buckets" does not exist`). No se creó una tabla Storage falsa ni se alteraron permisos. La base limpia y la integración completa quedan **NO APROBADAS por este bloqueo de línea base**; los volúmenes desechables se conservaron y los servicios se detuvieron.

Regresiones sobre la copia completa: CAL-1A/1B/1C/1D, CM-1, CM-3 y Playwright aislado (62/62) PASS; unitarias 223/223, lint y diff check PASS. El bundle local-only fue validado antes de la suite.

**CAL-1D.1: PARCIALMENTE VERIFICADA — HTTP y seguridad PASS; reconstrucción limpia bloqueada por falta de bootstrap oficial Storage.**
### CAL-1D.2 — Reconstrucción limpia con baseline oficial (2026-11-27)

Se creó el proyecto desechable `priteca-cal1d-official` con red Docker interna y
volúmenes independientes `priteca-cal1d-official-db-data` y
`priteca-cal1d-official-storage-data`. Se utilizaron las imágenes locales fijadas
por digest de PostgreSQL, GoTrue, PostgREST, Storage API, Kong e imagen oficial
de Playwright. Storage inicializó `storage.buckets`/`storage.objects` y registró
80 migraciones Storage; GoTrue registró 82 migraciones.

Las 55 migraciones de `supabase/migrations` se aplicaron cronológicamente con
`ON_ERROR_STOP=1` (última: `20261127183000_phase_cal1d_absence_conflict_http.sql`).
Las suites SQL CAL-1A, CAL-1B, CAL-1C, CAL-1D, CAL-1D.1, CM-1, CM-3 y las
regresiones 1C/1D pasaron. La matriz HTTP CAL-1D.1 pasó con concurrencia
`200/409 PT409`; las definiciones de RPC, propietarios, `SECURITY DEFINER`,
`search_path`, RLS y grants coinciden por huella con la copia previa.

La primera inicialización de la distribución oficial no alineó las contraseñas
SCRAM de `authenticator`, `supabase_auth_admin` y `supabase_storage_admin`:
Auth/REST/Storage reiniciaban con `28P01`. El script oficial `roles.sql` falló
cuando se ejecutó como el rol `postgres` no-superusuario de esta imagen; al
ejecutarlo en el volumen desechable con `supabase_admin` los servicios quedaron
saludables. Este paso requiere una corrección reproducible del bootstrap antes
de considerar la reconstrucción plenamente automática.

Playwright sobre la base limpia pasó de forma aislada la regresión de trabajadores
(25/25) y la matriz HTTP. Una ejecución integrada pasó los bloques de CM/2G/2H,
pero quedó interrumpida por contaminación entre suites: la prueba documental
de archivo dejó estado que afectó después a fichajes; también se observó una
expectativa histórica de archivo que selecciona el documento incorrecto. Por
tanto, la reconstrucción funcional conjunta no queda aprobada todavía.

Controles locales: unitarias 223/223, lint, build local-only y `git diff --check`
con código 0. Estado: **CAL-1D.2 PARCIALMENTE VERIFICADA**; CAL-1D.1 conserva su
validación sobre la copia previa, pero el cierre sobre baseline oficial queda
pendiente de corregir el bootstrap de roles y aislar las fixtures Playwright.

### CAL-1D.3 — bootstrap oficial automatizado y aislamiento E2E (27-11-2026)

Se creó la composición desechable `priteca-cal1d3` con red interna
`priteca-cal1d3-net`, volúmenes nuevos `priteca-cal1d3-db-data` y
`priteca-cal1d3-storage-data`, y ningún puerto publicado al host. El servicio
`bootstrap-roles` ejecuta `bootstrap-roles.sql` como `supabase_admin`, después
de PostgreSQL y antes de Auth, REST y Storage; terminó con código 0 y no hubo
reparaciones manuales.

La revisión oficial instalada registra 80 migraciones de Storage y 82 de Auth.
La cifra histórica de 81 pertenece a otra revisión; no se insertó ni simuló
ninguna migración. Las 55 migraciones de PRITECA se aplicaron cronológicamente
hasta `20261127183000_phase_cal1d_absence_conflict_http.sql`.

`scripts/run-cal1d3-suite.ps1` reinicializa fixtures antes de cada especificación.
`tests/e2e/fixtures/phase-cal1d3-period.sql` limpia únicamente el documento
sintético `Contrato visual E2E` y su auditoría; el selector de archivado se
limita ahora a la tarjeta del documento creado.

Resultados: SQL CAL-1A–1D, CM-1/CM-3 y regresiones 1C/1D **14/14 PASS**;
HTTP **PASS** (`200/409 PT409`); Playwright **62/62 PASS por ciclo en dos
ciclos (124/124)**; unitarias **223/223**, lint, build, bundle local-only y
`git diff --check` con código 0. La inspección de puertos confirmó que no hay
publicaciones al host.

**CAL-1D.3: APROBADA EN E2E LOCAL PRIVADO.** La validación laboral/jurídica de
CAL-1D permanece pendiente y CAL-1E/F no se inicia.

### CAL-1E — detección controlada de discrepancias (27-11-2026)

El alcance se confirmó según el diseño: comparar planificación efectiva CAL-1C
con `work_sessions` y estados de solicitudes CAL-1D, produciendo hechos
explicables (`complete`, `incomplete`, `no_punch`, `pending_request`,
`approved_absence`, `holiday/rest` o `unknown_planning`). No se crean ausencias,
no se modifican fichajes, no se calculan descuentos y no se activan avisos.

Se añadió `20261127190000_phase_cal1e_controlled_detection.sql`, con la RPC de
solo lectura `public.detect_labor_calendar_exceptions(uuid,date,date)`,
`SECURITY INVOKER`, `search_path=public,auth`, ejecución únicamente para
`authenticated` y autorización delegada a `get_effective_labor_calendar`.
Devuelve zona IANA, planificación, estado de asistencia, recuentos de jornadas
y solicitudes, y una explicación; los días sin planificación quedan como
`unknown_planning`, nunca como ausencia injustificada.

La suite `supabase/tests/phase_cal1e_controlled_detection.sql` cubre turno
partido sin fichaje, planificación desconocida, solicitud pendiente sin alterar
horas, ausencia de escritura en `work_sessions` y aislamiento de otra
organización. En la composición oficial CAL-1D.3: **15/15 suites SQL PASS**,
matriz HTTP **PASS (200/409 PT409)** y Playwright integrado **62/62 PASS** tras
la migración. Regresiones: **223/223 unitarias**, lint, build, bundle
local-only y `git diff --check` PASS.

El único intento fallido de navegador se debió a recompilar temporalmente `dist`
con una clave pública genérica después del control de build; se diagnosticó y
se repitió con la clave pública ficticia de la distribución oficial, obteniendo
62/62 PASS. No es un defecto funcional.

**CAL-1E: APROBADA EN E2E LOCAL.** La validación laboral/jurídica de las reglas
de ausencia y planificación sigue pendiente. CAL-1F (UX y avisos) no se inicia.

### CAL-1F — cierre técnico de detección (27-11-2026)

La auditoría encontró un defecto real: una jornada futura se clasificaba como
`no_punch` antes de terminar su horario. La migración incremental
`20261127193000_phase_cal1f_detection_cutoff.sql` calcula el fin efectivo de
todos los segmentos, incluidos cruces de medianoche y zona IANA, y devuelve
`planned/not_started` mientras el turno sigue abierto. Solo después del fin
puede devolver `no_punch`; no crea avisos, no modifica fichajes ni calcula
descuentos.

La prueba CAL-1E se amplió con una jornada futura y mantuvo las comprobaciones
de turno partido, planificación desconocida, solicitud pendiente, aislamiento
y ausencia de escrituras. La prueba aislada terminó con código 0. Las
expectativas históricas de `phase2b`/`phase2c` que exigen que un empleado no
lea ninguna fila de `workers` no son compatibles con el acceso protegido a su
propia ficha; no se modificaron ni se relajó RLS.

Playwright privado se ejecutó con el launcher reproducible; las
especificaciones CM mostraron 5/5 y 6/6 PASS y el ciclo terminó sin error.
Unitarias 223/223, lint, build y `git diff --check` PASS. No se introdujeron
scheduler, correo, festivos automáticos ni interfaz de avisos: requieren
aprobación funcional, laboral y jurídica.

**CAL-1F: PARCIALMENTE VERIFICADA — detección técnica corregida y probada;
UX, avisos y reglas laborales/jurídicas pendientes.**

### CAL-1F.1 — compatibilidad histórica y cierre técnico (27-11-2026)

La auditoría confirmó que CAL-1D añade deliberadamente lectura RLS de la ficha
propia del empleado para resolver su identidad y solicitudes. Por tanto, la
aserción antigua de `phase2b_personal_time_tracking_read.sql` que exigía cero
filas de `workers` era obsoleta; se actualizó para exigir exactamente la ficha
propia y ninguna de otra organización.

También se confirmó un defecto real en `admin_list_work_sessions`: al ser una
RPC invocadora, la política de lectura personal podía dejar visible la jornada
propia a un employee. La migración incremental
`20261127194000_phase_cal1f_admin_listing_guard.sql` exige ahora
`is_organization_admin(organization_id)` dentro de la consulta administrativa,
sin alterar la lectura personal ni ampliar privilegios.

Resultados: **24/24 suites SQL PASS**, incluida CAL-1A–1E y las suites 2B/2C
corregidas; matriz HTTP CAL-1D **17/17 PASS** con `200/403/401` y `200/409
PT409`; unitarias **223/223**, lint, build y diff check PASS. El launcher
Playwright se ejecutó sobre la composición privada reproducible; las
especificaciones de Control mensual registraron 5/5 y 6/6 PASS y no se observó
fallo funcional en el ciclo integrado. Los contenedores se detuvieron y los
volúmenes permanecen conservados.

**CAL-1F: APROBADA TÉCNICAMENTE EN E2E LOCAL.** La validación laboral y jurídica
de CAL-1 (convenios, festivos, saldos, retención y avisos) sigue pendiente.

### CAL-1F.2 — validación integrada definitiva (27-11-2026)

El runner descubrió **62 pruebas Playwright en 10 archivos** y ejecutó **62/62
PASS (código 0)**. Tras reconstruir
`dist` con `VITE_SUPABASE_URL=http://kong:8000` y la clave pública ficticia de
la distribución, el launcher reproducible ejecutó el conjunto integrado sin
error; el fallo inicial `Failed to fetch` era una configuración build-time del
bundle, no de la aplicación. `test-results/.last-run.json` conserva el estado
`passed` sin fallos.

SQL **24/24 PASS**; HTTP CAL-1D **17/17 PASS**; unitarias **223/223 PASS**;
lint, build, bundle local-only y `git diff --check` PASS. Se creó el diseño de
alertas en `docs/PRITECA-CAL-2-ALERTAS-PERSONAL.md`, sin implementar scheduler,
cron ni correo.

**CAL-1F: APROBADA TÉCNICAMENTE EN E2E LOCAL.**
**CAL-1: BACKEND TÉCNICO COMPLETADO EN E2E LOCAL, CON VALIDACIONES LABORALES Y
JURÍDICAS PENDIENTES.**
La evidencia estructurada de esta ejecución queda en
`evidence/phase1e-e2e/cal1f2-final-20261127.json`.

### CAL-2A — motor interno de alertas de personal (28-11-2026)

Se implementó únicamente la evaluación manual bajo demanda de tres jornadas
programadas finalizadas sin fichaje mediante
`20261127200000_phase_cal2a_internal_labor_alerts.sql`. Las alertas se guardan
en `labor_alerts`, con auditoría append-only en `labor_alert_audit_log`,
fingerprint idempotente, estados revisables y supersesión explícita cuando una
ausencia aprobada o una reevaluación elimina la secuencia. La RPC no modifica
`work_sessions`, no calcula salarios y no activa scheduler, correo ni otros
canales.

La suite aislada CAL-2A pasó **25 aserciones SQL**. Las regresiones SQL
integradas pasaron **25/25**, la matriz HTTP CAL-1D **17/17**, Playwright
integrado **62/62 PASS**, unitarias **223/223**, lint, build, bundle local-only y
`git diff --check` PASS. El bundle Playwright tuvo que reconstruirse con Kong
local después de que un build sin variables E2E provocara un fallo de login;
no fue un defecto funcional del motor.

**CAL-2A: APROBADA TÉCNICAMENTE EN E2E LOCAL.** La bandeja de alertas, revisión
administrativa, scheduler, correo y validación laboral/jurídica permanecen
fuera de esta subfase.

### CAL-2B — bandeja administrativa de alertas (30-11-2026)

Se añadió `20261130100000_phase_cal2b_alert_review.sql` con nota, actor y fecha de revisión y la RPC segura `review_labor_alert`, manteniendo autorización por organización, control de revisión optimista, auditoría append-only y ejecución solo para usuarios autenticados. No se añadió scheduler, correo ni escritura directa sobre alertas.

La interfaz `LaborAlerts` se integró en la navegación administrativa y móvil, con filtros, tarjetas, detalle responsive, evidencia de calendario/jornadas, nota obligatoria y acciones contextuales. La fixture SQL usa identificadores únicos por ejecución y es repetible.

Se corrigió un defecto real de renderizado: `detected_at` incluía fecha y hora pero se formateaba como fecha civil, provocando `Invalid time value` y dejando la bandeja en blanco. El formateador distingue ahora timestamps ISO de fechas locales. También se ajustaron selectores E2E y la fixture ficticia del administrativo con `labor_records_manage`.

Resultados: SQL CAL-2B **PASS** (`phase_cal2b_alert_review: OK`), Playwright aislado **4/4 PASS** (revisión y 360/390/430 px), regresión Playwright integrada **66/66 PASS**, unitarias **223/223 PASS**, lint, build y `git diff --check` PASS. La validación es exclusivamente local y con datos ficticios.

**CAL-2B: APROBADA TÉCNICAMENTE EN E2E LOCAL.** La definición laboral de las alertas y cualquier canal externo continúan pendientes de decisión funcional.

### CAL-2C — evaluación controlada de alertas (30-11-2026)

Se implementó `20261130110000_phase_cal2c_controlled_evaluation.sql`, que añade `evaluate_labor_alerts_for_organization` como ejecución interna bajo demanda. Valida organización y capacidad laboral mediante `auth.uid()`, usa un bloqueo transaccional por organización/ventana y delega la detección en el motor CAL-2A. No se activó cron, scheduler, correo, SMS, push ni ningún canal externo; la ejecución recurrente queda deshabilitada por defecto.

La evaluación conserva alertas resueltas, no duplica ejecuciones repetidas y mantiene la auditoría de detección y revisión. La prueba de dos sesiones independientes confirmó una única alerta y una única detección auditada.

Resultados: SQL CAL-2C PASS (`phase_cal2c_controlled_evaluation: OK`), concurrencia SQL PASS (`phase_cal2c_controlled_evaluation_concurrency: OK`), Playwright integrado **66/66 PASS**, unitarias **223/223 PASS**, lint, build y `git diff --check` PASS. La validación es exclusivamente E2E local con datos ficticios.

**CAL-2C: APROBADA TÉCNICAMENTE EN E2E LOCAL.** La activación de una ejecución periódica en destino, las reglas laborales definitivas y las comunicaciones externas siguen pendientes de autorización específica.

### CAL-2D — alcance no definido (30-11-2026)

La hoja de ruta y el diseño de alertas no contienen una especificación formal de CAL-2D. El único pendiente relacionado es `ALERT-01`, que requiere una decisión previa sobre avisos internos, proveedor, consentimiento/opt-out, horarios, límites de reintento, retención y auditoría. No se han añadido migraciones, scheduler, cron, colas ni canales externos. **CAL-2D: PENDIENTE DE DEFINICIÓN Y APROBACIÓN FUNCIONAL.**

### Diagnóstico de licitaciones y obras (30-11-2026)

Se auditó el repositorio para determinar el punto de partida del futuro módulo
de licitaciones y obras. El resultado es que **no hay una implementación
persistente de licitaciones, expedientes, adjudicaciones ni obras**: no existen
tablas o migraciones de dominio, RPC, servicios, páginas, rutas, políticas RLS
ni pruebas específicas. Las referencias documentales actuales describen estas
funcionalidades como futuras y no constituyen un contrato implementado.

El módulo de presupuestos sí está implementado y no se modifica. Sus tablas
`budgets`, `budget_chapters` y `budget_items`, junto con el servicio y las
pantallas de presupuestos, son reutilizables como referencia o relación futura,
pero no se duplican ni se convierten en licitaciones u obras. El modelo actual
de `worker_documents` cubre documentación laboral privada; no se presume que
sea un repositorio comercial de expedientes sin aprobar categorías y permisos.

Se identifican como reutilizables las organizaciones y membresías, capacidades,
patrones de RPC con `SECURITY DEFINER` y `search_path` seguro, auditoría
append-only, revisión optimista, RLS por organización y el almacenamiento
privado documental ya validado. No se añadió código ni migración porque faltan
decisiones funcionales esenciales: ciclo de vida y transiciones, relación
licitación-presupuesto, unicidad y campos obligatorios del expediente,
responsables y capacidades, creación de obra tras adjudicación, semántica de
importes/plazos, categorías documentales y retención.

Como siguiente paso se recomienda aprobar **LIC-1 — expedientes de
licitación**, limitado a alta, consulta y edición segura del expediente y sus
estados, con referencia opcional a un presupuesto existente. Tras validar ese
alcance y sus pruebas E2E, se podrá diseñar **OBR-1 — obras adjudicadas**. Esta
entrega es únicamente diagnóstico; no declara ninguna fase de licitaciones u
obras iniciada o aprobada.

### LIC-1 — implementación inicial (30-11-2026)

Se añadió `20261130130000_phase_lic1_tender_expedients.sql` con las tablas
`tenders` y `tender_audit_log`, la capacidad `tenders_manage`, RLS por
organización y las RPC `create_tender`, `update_tender` y
`change_tender_status`. Las RPC validan el actor con `auth.uid()`, la
organización, la pertenencia del presupuesto asociado y la revisión esperada;
los conflictos usan `PT409` y no generan auditorías de escrituras fallidas.

Se añadió `src/services/supabase/tenderService.js`, `src/pages/Tenders.jsx`,
la entrada administrativa «Licitaciones» en Sidebar y navegación móvil, el
diseño `docs/PRITECA-LIC-1-DISENO.md` y la prueba estructural
`supabase/tests/phase_lic1_tender_expedients.sql`.

Controles locales ejecutados tras la implementación: unitarias **223/223
PASS**, lint **PASS**, build **PASS** y `git diff --check` **PASS**. La
migración y las pruebas SQL/HTTP/Playwright de LIC-1 aún no se han ejecutado
en la composición E2E privada en esta entrega; por ello **LIC-1 permanece
PENDIENTE DE VALIDACIÓN E2E**. No se modificaron presupuestos, fichajes,
documentos laborales ni ALERT-01.

### LIC-1.1 — validación E2E local (30-11-2026)

Docker Desktop estaba activo y el daemon respondió mediante el contexto local
`desktop-linux` (Docker 29.7.2). Se creó `priteca-lic1-validation` con red
interna y volúmenes nuevos, sin tocar `offline`, `rebuild4` ni los volúmenes
anteriores.

Se aplicaron **62/62 migraciones** con `ON_ERROR_STOP=1`. Storage 1.90.1
arrancó con el bootstrap oficial; se ajustaron únicamente credenciales
ficticias internas de roles y `FILE_STORAGE_BACKEND_PATH` requerido por la
imagen.

Resultados: SQL LIC-1 **PASS**; HTTP **PASS** (200 autorizado, 409 PT409 en
revisión obsoleta, employee sin lectura, anon 401); Playwright LIC-1 **2/2
PASS**. Se corrigió un selector ambiguo del test y un privilegio DML heredado
para `authenticated` mediante `20261130132000_phase_lic1_privilege_hardening.sql`.

Regresión integrada: trabajadores **25/25**, worker-access **1/1**,
correcciones **6/6**, CAL-2G **6/6**, UX 2H **4/4**, LIC-1 **2/2**. Control
mensual **4/5** y documentos 3A.2 **2/3** por fixtures históricas ausentes.
Unitarias **223/223**, lint, build y `git diff --check` permanecen PASS.

**LIC-1: PENDIENTE DE CIERRE DE REGRESIÓN INTEGRADA.**

### LIC-1.2 — cierre de regresiones integradas (30-11-2026)

Se corrigieron dos causas reproducibles de infraestructura/fixtures en la
composición aislada `priteca-lic1-validation`, sin tocar producción, `offline`,
`rebuild4` ni volúmenes protegidos:

- El seed integrado no preparaba borradores de Control mensual. Ahora llama a
  `public.prepare_monthly_control` con el administrador ficticio, de forma
  idempotente y con la RPC aprobada.
- Storage 1.90.1 rechazaba subidas porque faltaba `FILE_SIZE_LIMIT` numérico.
  Se fijó `52428800` únicamente en
  `.local/priteca-e2e/compose.lic1-validation.override.yaml`.
- La prueba documental reutilizaba el título de un documento archivado entre
  ejecuciones. Usa ahora un nombre único por ejecución, conservando todas las
  aserciones funcionales.

Resultados verificables: CM-2 **5/5 PASS**, documentos 3A.2 **3/3 PASS** y la
regresión integrada completa de trabajadores, acceso, correcciones, 2G, 2H,
informes, documentos, LIC-1 y sus fixtures aisladas pasó sin fallos (52 casos
Playwright en las nueve suites). LIC-1 SQL/HTTP continúan PASS; unitarias
**223/223 PASS**, lint, build y `git diff --check` PASS.

**LIC-1: APROBADA EN E2E LOCAL PRIVADO.** OBR-1 y cualquier integración externa
siguen fuera de alcance.

### OBR-1 — obras adjudicadas (01-12-2026)

Se implementó `20261201100000_phase_obr1_works.sql`, con `works`, auditoría
append-only, relación compuesta con licitaciones adjudicadas, RLS por
organización, capacidad `works_manage`, RPC seguras y revisión optimista. La
interfaz `src/pages/Works.jsx` se integró en la navegación administrativa y
móvil. Se corrigió una consulta PostgREST que producía HTTP 300 por embedding
ambiguo y se ajustó el test para cerrar explícitamente el drawer antes de
continuar.

Resultados: SQL OBR-1 **PASS**, HTTP OBR-1 **PASS** (200/200/200, conflicto
409, employee/admin sin capacidad sin filas, anon 401), Playwright OBR-1 **3/3 PASS**, LIC-1
**2/2 PASS**, trabajadores **25/25 PASS**, unitarias **223/223 PASS**, lint,
build E2E local-only y `git diff --check` **PASS**. La validación usa únicamente
fixtures ficticias en `priteca-lic1-validation`; no se modificaron producción,
offline, rebuild4 ni volúmenes protegidos.

**OBR-1: APROBADA TÉCNICAMENTE EN E2E LOCAL PRIVADO.** Las fases posteriores
(planificación detallada, certificaciones, costes y partes de obra) siguen
pendientes.

### DOC-OBR-1 — diseño de expediente documental por obra (01-12-2026)

Se auditó OBR-1, LIC-1, Storage, documentos laborales y DOC-1. No existe aún
una fase formal DOC-OBR-1 en la hoja de ruta y faltan decisiones esenciales
sobre la capacidad documental de obra, matriz por categoría, publicación,
conservación y bloqueo legal. Se preparó `docs/PRITECA-DOC-OBR-1-DISENO.md`
con modelo separado de `worker_documents`, bucket privado propuesto,
auditoría, versionado, RLS y plan por subfases.

En la fase inicial de diseño no se crearon migraciones, buckets, RPC ni
pantallas. **DOC-OBR-1A queda separada como subfase técnica implementada; las
subfases de Storage e interfaz siguen pendientes.**

### DOC-OBR-1A — núcleo documental privado de obras (01-12-2026)

Se implementó `20261201120000_phase_doc_obr1a_work_documents.sql` con
`work_documents`, `work_document_audit_log`, versiones append-only, RLS FORCE,
capacidades separadas (`work_documents_read`, `work_documents_manage` y
`work_financial_documents_read`) y RPC de alta/versionado con revisión
optimista. No se creó Storage ni interfaz, conforme al alcance de 1A.

Pruebas: SQL DOC-OBR-1A **PASS**, HTTP/RLS **PASS** (alta/lectura/versionado,
conflicto 409, employee/admin sin capacidad/anon denegados), OBR-1 Playwright
**3/3 PASS**, LIC-1 **2/2 PASS**, unitarias **223/223 PASS**, lint, build
E2E local-only y `git diff --check` **PASS**. La limpieza de fixtures se
amplió para respetar las claves foráneas documentales.

**DOC-OBR-1A: APROBADA TÉCNICAMENTE EN E2E LOCAL.** Storage, URLs firmadas,
subidas/descargas e interfaz quedan para subfases posteriores.

### DOC-OBR-1B — separación económica y auditoría tipada (01-12-2026)

Se implementó `20261201130000_phase_doc_obr1b_document_capabilities.sql` como
migración incremental. Las categorías `billing` y `certification` requieren
`work_financial_documents_read`; las capacidades documentales generales no
permiten consultar ni crear documentos económicos. Las RPC y RLS usan la misma
autorización por actor, organización y categoría; el owner mantiene el acceso
previsto. La auditoría append-only conserva `document_type` y solo registra
operaciones confirmadas. No se creó Storage, URLs firmadas ni UI.

Resultados verificables sobre `priteca-lic1-validation`: SQL DOC-OBR-1A **PASS**
y SQL DOC-OBR-1B **PASS**; HTTP DOC-OBR-1B **PASS** (owner 200, admin técnico
200, admin económico 200 sin filas, capacidad financiera económica 200 y
técnica sin filas, escritura económica admin 403, employee 200 sin filas, anon
401). OBR-1 Playwright pasó **3/3** después de restablecer fixtures; una
ejecución previa sin seed falló 1/3 por contaminación de datos, no por defecto
funcional. LIC-1 pasó **2/2**. Se mantuvieron unitarias, lint, build y diff check
sin cambios funcionales en módulos aprobados.

**DOC-OBR-1B: APROBADA TÉCNICAMENTE EN E2E LOCAL.** Storage, URLs firmadas,
subidas/descargas, interfaz y validación jurídica de conservación continúan
pendientes para subfases posteriores.

### DOC-OBR-1C — Storage privado por obra (01-12-2026)

Se implementó `20261201140000_phase_doc_obr1c_private_storage.sql`. La
migración crea el bucket privado `work-documents`, separado del almacenamiento
laboral, sin fijar un límite de tamaño de negocio todavía, y añade un índice único sobre las
rutas documentales. Las políticas de Storage exigen que la ruta coincida con
`work_documents.storage_path`, que la fila esté activa y que el actor conserve
la capacidad documental o financiera adecuada. No se conceden UPDATE ni DELETE
de objetos; el versionado continúa siendo append-only en PostgreSQL.

Pruebas verificables en `priteca-lic1-validation`: SQL DOC-OBR-1A, 1B y 1C
**PASS**; HTTP `scripts/doc-obr1c-storage-http.mjs` **PASS** (subida técnica
autorizada, subida económica por owner, duplicado rechazado, rutas manipuladas,
employee/organización ajena/anon rechazados, descarga autorizada, capacidad
financiera aislada, URL firmada temporal y caducidad comprobada). El resultado
incluyó HTTP 200 para operaciones autorizadas y 400 controlado para rechazos.

Durante la preparación se corrigió el seed E2E para normalizar tokens y campos
de cambio de las cinco cuentas Auth ficticias; GoTrue dejaba de responder 500
por valores NULL heredados. No afecta a producción ni a identidades reales.

Unitarias **223/223 PASS**, lint, build y `git diff --check` **PASS**. No se
creó interfaz React ni se habilitaron operaciones de conservación/eliminación.

**DOC-OBR-1C: APROBADA TÉCNICAMENTE EN E2E LOCAL.** En la continuación de esta
fase se completó DOC-OBR-1D; la validación jurídica de conservación sigue
pendiente.

### DOC-OBR-1D — interfaz documental integrada en obras (01-12-2026)

Se integró el expediente documental en el drawer existente de `Works.jsx` y se
amplió `src/services/supabase/workService.js` con consulta de metadatos, alta,
alta de versión y descarga firmada. Las subidas usan Storage privado con
`upsert: false`, rutas generadas por el servicio y verificación de bytes antes
de confirmar al usuario. Las versiones son append-only; no hay borrado físico,
rutas editables ni claves privilegiadas en React. Las categorías económicas
mantienen la capacidad separada de DOC-OBR-1B.

Pruebas verificables: SQL DOC-OBR-1A/1B/1C **PASS**; HTTP Storage **PASS**;
Playwright DOC-OBR-1D **2/2 PASS**; regresión OBR-1 **3/3 PASS** y LIC-1
**2/2 PASS**. Unitarias **223/223 PASS**, lint, build y `git diff --check`
**PASS**. El bundle local-only utilizó la URL interna de Kong únicamente para
E2E y no se modificó producción.

**DOC-OBR-1D: APROBADA TÉCNICAMENTE EN E2E LOCAL.** La regresión integrada
DOC-OBR-1E y la validación jurídica de conservación continúan pendientes.

### DOC-OBR-1E — cierre integrado del expediente documental (02-12-2026)

La composición privada `priteca-cal1a-complete` ejecutó el lanzador integrado
existente completo: **51/51 pruebas Playwright PASS**, código 0. Incluyó
Control mensual, 2G, 2H, documentación laboral 3A.2, incidencias 2F,
informes, acceso de trabajadores y regresión histórica de trabajadores. Las
matrices SQL DOC-OBR-1A/1B/1C, OBR-1 y LIC-1 pasaron; la matriz HTTP Storage
pasó completa con aislamiento organizativo, separación económica, URLs
firmadas y caducidad. Un segundo ciclo independiente de DOC-OBR-1D pasó **2/2**
y HTTP Storage volvió a **PASS**.

Se corrigió la fixture ignorada `.local/priteca-e2e/seed-fixtures.sql` para
eliminar primero auditoría y borradores mensuales ficticios antes de sustituir
trabajadores. También se fijaron en la composición E2E la región local y los
límites numéricos oficiales de Storage v1.90.1; el error reproducible anterior
era `Region is missing`/`Limit fileSize is not a valid number`.

Controles finales: unitarias **223/223 PASS**, lint, build local-only y
`git diff --check` **PASS**. La restauración aislada PostgreSQL + Storage no se
pudo aprobar: al restaurar el dump sobre una imagen PostgreSQL desnuda,
`pg_restore` encontró tablas/columnas Auth incompatibles porque falta el
bootstrap oficial de GoTrue. Se conservaron los dumps ficticios y se eliminaron
los recursos temporales; no se tocaron volúmenes protegidos.

**DOC-OBR-1E: PARCIALMENTE VERIFICADA EN E2E LOCAL.** La regresión funcional
está aprobada; la restauración integral Auth/Storage y la validación jurídica de
conservación siguen pendientes.

### DOC-OBR-1E.1 — restauración compatible con Auth y Storage (02-12-2026)

Se inspeccionó la copia ficticia `.local/doc-obr1e-restores/20261202-092316`:
`postgres.dump` y `storage.tar` son legibles y sus hashes registrados. El
bootstrap oficial local arranca con PostgreSQL 17.6, GoTrue, PostgREST y
Storage saludables en una red interna nueva, sin puertos.

La copia, sin embargo, se generó antes de crear documentos de obra; contiene
cero filas de `work_documents`, por lo que no permite demostrar recuperación de
versiones, objetos físicos ni hashes documentales. La carga aislada de
`auth.users` e `auth.identities` sobre el bootstrap oficial sí es compatible,
pero el post-data completo del dump requiere un catálogo de restricciones
adaptado al bootstrap; los intentos parciales fueron descartados.

No se modificaron `priteca-cal1a-complete`, `offline`, `rebuild4` ni backups
SEG-1. Los recursos temporales `priteca-doc-obr1e-official-*` se eliminaron.

**DOC-OBR-1E.1: BLOQUEADA.** Pendiente una nueva copia tomada después de subir
documentos de obra y un procedimiento reproducible de post-data que conserve
los esquemas Auth/Storage oficiales y verifique los bytes mediante la API.

### DOC-OBR-1E.2 — recuperación documental completa (02-12-2026)

Se levantaron dos composiciones oficiales Supabase aisladas, sin puertos, para
fuente y destino. La fuente contenía dos organizaciones, dos obras, tres
documentos (una segunda versión y uno económico), objetos físicos y auditoría.
Se conservaron `postgres.dump`, `storage.tar`, `manifest.json` y `hashes.json`
en `evidence/doc-obr1e2/source-backup/`; el destino tiene
`evidence/doc-obr1e2/dest-manifest.json`.

Resultado: `3/3` objetos con ruta, tamaño y SHA-256 idénticos; 3 documentos,
3 auditorías, 3 objetos, 2 obras y 0 huérfanos. Login Auth conserva UUID
ficticios. Owner y admin documental descargan lo autorizado; employee, otra
organización, anon y la ruta directa sin sesión son rechazados. SQL
DOC-OBR-1A/1B/1C pasa tras reconciliar ACL gestionadas (authenticated:
SELECT/INSERT; sin UPDATE/DELETE; anon sin acceso).

Controles locales: `npm run test:run` 223/223 (0), lint (0), build (0) y
`git diff --check` (0; solo avisos LF/CRLF). La evidencia Playwright 51/51 y
HTTP Storage 20/20 es previa y no se contabiliza como ejecución nueva sobre el
volumen restaurado. Los contenedores temporales se detuvieron y no se tocaron
`priteca-cal1a-complete`, `offline`, `rebuild4` ni backups protegidos.

**DOC-OBR-1E: PARCIALMENTE VERIFICADA.** Falta repetir la regresión de navegador
integrada contra el destino restaurado; la validación jurídica de conservación
continúa pendiente.

### Inspección de lanzamiento de fichaje para 03-12-2026 (02-12-2026)

La inspección remota fue únicamente de lectura. Supabase `priteca`
(`yugpxenxjpjicxyznlxz`) responde `ACTIVE_HEALTHY`, PostgreSQL 17.6.1.147.
El proyecto Vercel `presupuestos` tiene una producción READY basada en `main`
(`2f6e03c2f136af75f805722292e39ce9959ba4f7`) y el dominio
`presupuestos-alpha.vercel.app` está activo. La rama local de trabajo es
`codex/priteca-2g-jornadas-calendario`, commit `edda055`, con 156 cambios sin
confirmar.

El historial remoto de migraciones llega hasta `20261124100000_phase_2e_time_reports`;
no incluye las migraciones posteriores de correcciones 2F ni las fases 2G/2H.
Las variables Vercel existentes son `VITE_SUPABASE_URL` y
`VITE_SUPABASE_PUBLISHABLE_KEY`, sin exponer valores. La versión publicada no
se puede considerar equivalente al fichaje local aprobado y no se ejecutó
ningún fichaje de prueba sobre datos reales.

**Lanzamiento bloqueado:** falta una versión estable, revisada y confirmada en
una rama/commit publicable, además de un plan de migraciones compatible con el
estado remoto. No se aplicaron migraciones, despliegues ni escrituras de
producción.

Se creó la referencia local recuperable `codex/release-fichaje-1` apuntando al
commit `edda055`; no contiene ni confirma los cambios no comprometidos. El
inventario local conserva esos cambios sin alterarlos.

### RELEASE-FICHAJE-1A — verificación del Plan A (02-12-2026)

La versión publicada contiene en su bundle las pantallas de `time-tracking`,
`work-sessions` y `work-reports`. En Supabase existen las RPC públicas
`clock_in_current_worker`, `clock_out_current_worker`,
`get_current_worker_time_tracking_state` y
`list_current_worker_work_sessions`, con `EXECUTE` para `authenticated` y sin
`EXECUTE` para `anon`. `work_sessions` tiene lectura limitada a trabajador
activo o administrador de la organización; las escrituras pasan por el rol
interno de asistencia. La consulta fue solo de lectura.

El Plan A es técnicamente compatible con el fichaje básico y no necesita la
migración 2F para entrada, salida, persistencia e historial básicos. La
migración 2F solo es necesaria para solicitudes de corrección de fichajes.

No se ha podido acreditar todavía la persistencia mediante una entrada/salida
real en producción: hacerlo requiere una cuenta de trabajador autorizada y una
ventana de prueba explícita sobre datos reales. No se utilizaron cuentas ni se
crearon jornadas de prueba. Por tanto, no se declara operativo el fichaje en
producción.

### Alta integral de trabajadores — diagnóstico (02-12-2026)

La interfaz persistente permite `Nuevo trabajador`, edición, archivo/
recuperación y `Habilitar acceso`. El repositorio usa inserción RLS de la ficha
y, para el acceso, `begin_worker_access_provision` seguido de
`finalize_worker_access_provision`. La función `worker-access` está ACTIVE en
Supabase remoto (versión 2). El flujo local
`tests/e2e/worker-access.e2e.spec.js` cubre alta, acceso DNI/NIE, cambio y
restablecimiento de contraseña, archivo y denegación de fichaje con sesión
previa; las unitarias de workers pasan 33/33.

La provisión verifica sesión y rol owner/admin, organización, duplicados e
identidades ya vinculadas. El trabajador recibe únicamente la membresía
`employee`; la credencial técnica permanece en servidor.

Para producción faltan una sesión real de owner/admin y la identificación
inequívoca de la organización correcta. No debe seleccionarse una organización
por nombre genérico ni usarse SQL privilegiado desde el navegador. No se
realizaron cambios remotos ni despliegues.

### Preparación de release integral — 02-12-2026

Se preparó selectivamente una release local con el código versionable,
migraciones, pruebas y documentación disponibles hasta esta fecha. Incluye
los módulos validados de trabajadores y fichaje, jornadas/incidencias,
calendario y alertas, Control mensual, licitaciones, obras y documentación
privada de obras, además de la navegación y mejoras responsive asociadas.

Quedaron fuera del índice de release los directorios `.local`,
`.supabase-e2e`, `test-results`, `evidence`, `scripts` de runners y cualquier
archivo `.env` o credencial. No se modificaron `offline`, `rebuild4`, Supabase
remoto ni Vercel.

Los controles ejecutados sobre este estado son: unitarias 223/223 PASS,
lint PASS, build PASS y `git diff --cached --check` PASS. La build genera el
logo oficial y el bundle de la aplicación; mantiene únicamente la advertencia
informativa de tamaño de chunk de Vite.

La preview integral queda pendiente de creación segura: el proyecto remoto no
dispone todavía de una configuración verificable que apunte a una instancia
Supabase E2E aislada con todas las migraciones posteriores a
`20261124100000_phase_2e_time_reports`. La producción no se ha usado como
backend de preview y no se aplicarán migraciones remotas como sustituto del
ensayo aislado. Por ello no se declara esta release lista para producción ni
se publica el dominio actual.

La configuración local `.env.local` contiene actualmente el host gestionado de
Supabase para desarrollo; no se utilizó para Playwright ni se incorporó al
commit. Ejecutar E2E con esa configuración requeriría sustituirla
temporalmente por variables de una instancia privada, sin sobrescribir el
archivo local ni exponer sus valores.

### Validación local de la release integral — 02-12-2026

Se levantó una composición oficial Supabase aislada (`priteca-release-official`)
con volúmenes nuevos y red privada `internal: true`. Se aplicaron las 67
migraciones locales en orden (incluidas las 29 posteriores al último estado
remoto inventariado), sin tocar volúmenes protegidos ni servicios remotos.
Auth, PostgREST, Storage, Kong y RPC respondieron correctamente y se cargaron
únicamente fixtures ficticias.

La suite Playwright integrada ejecutó **73/73 PASS** (1,3 min). La primera
ejecución detectó contaminación de fixtures: una prueba 2H dejaba abierta una
jornada ficticia y dos pruebas de obras compartían una licitación única. Se
corrigió el aislamiento (cierre explícito de la fixture 2H y licitación
documental separada) y la comprobación de descargas binarias firmadas pasó a
verificar la petición Storage real. El bloque 2H + trabajadores pasó 29/29 y
la suite completa 73/73.

Controles finales: unitarias **223/223 PASS** (32 archivos), lint PASS, build
con `VITE_SUPABASE_URL=http://kong:8000` PASS y `git diff --check` PASS. La
build contiene el logo oficial y no incorpora una URL gestionada. No se
modificaron RLS, RPC ni migraciones de producción.

La release ya es verificable dentro del runner privado. La apertura directa
desde el navegador del host queda pendiente de un proxy local seguro: el
gateway está deliberadamente en una red Docker interna y sus puertos no son
accesibles desde Windows. No se publica ningún puerto adicional ni se usa
Supabase de producción como sustituto.

### Visualización local desde Windows — 02-12-2026

Se añadió una composición temporal ignorada por Git con una frontera
`localhost_edge`: únicamente Kong se conecta a esa red y publica
`127.0.0.1:54329 -> 8000/tcp`. PostgreSQL, Auth, REST, Storage, funciones e
imgproxy permanecen solo en `priteca-release-integral-official-net` (`internal:
true`) y no tienen puertos publicados. Se verificó `docker ps` y el endpoint
local devolvió la respuesta esperada de Kong (`401 No API key found`) sin
exponer una API administrativa.

Vite quedó iniciado con variables temporales en proceso (`VITE_SUPABASE_URL=
http://127.0.0.1:54329`, clave pública ficticia local y fallback desactivado).
La aplicación se abrió en navegador real desde `http://127.0.0.1:5173/` y se
verificaron login de administrador, Trabajadores, Jornadas/calendario,
Alertas, Control mensual, Licitaciones, Obras y Documentos. La pestaña queda
abierta para revisión manual; no se usó Supabase gestionado.

### Limpieza de cabecera global — 02-12-2026

La cabecera heredada de presupuestos se limita ahora al editor `new-budget`.
En el resto de módulos solo permanece la acción global de cierre de sesión,
sin logo duplicado, título «Presupuestos de obra», «Guardar borrador» ni
«Generar PDF». El logo oficial queda en el menú lateral; el encabezado móvil
también dejó de repetir el isotipo. Los helpers E2E que dependían del título
heredado se actualizaron para esperar títulos contextuales reales.

Validación posterior: Control mensual **5/5 PASS**, unitarias **223/223 PASS**,
lint PASS, build PASS y `git diff --check` PASS. La revisión manual confirmó
Obras, Trabajadores, Licitaciones y el editor de Presupuestos; el editor
conserva sus acciones de guardado y PDF.
### Rediseño UX/UI centrado en facilidad de uso — 02-12-2026

Se ha aplicado una primera iteración transversal sin modificar lógica de negocio, RLS, auditoría ni persistencia:

- Inicio deja de estar ligado a presupuestos y funciona como centro de operaciones: atención del día, resumen de trabajadores, jornadas abiertas, incidencias y obras, además de accesos contextuales.
- Presupuestos conserva su dashboard y editor independientes; «Guardar borrador» y «Generar PDF» siguen limitados a ese módulo.
- La navegación administrativa se agrupa en Inicio, Personal, Obras, Presupuestos y Administración mediante submenús desplegables, eliminando duplicidades.
- Se mantienen rutas y capacidades existentes; los contadores del nuevo Inicio se obtienen mediante consultas con RLS sobre la organización activa.
- El recorrido visual fue comprobado en navegador local con un administrador ficticio, incluyendo Inicio, navegación agrupada y Presupuestos.

Validación de esta iteración: 223/223 unitarias, lint, build y `git diff --check` correctos. La URL local sigue siendo `http://127.0.0.1:5173/`. La validación E2E completa de los módulos aprobados se conserva como evidencia previa; queda pendiente ampliar Playwright específico del nuevo Inicio y submenús antes de considerar cerrada una fase UX dedicada.

### UX-2 — gestión guiada de trabajadores — 02-12-2026

- El alta de trabajadores se reorganizó en cuatro pasos: datos personales, información laboral, activación de acceso y revisión final.
- La elección «Activar ahora / Activar más adelante» reutiliza el flujo seguro existente; la contraseña solo se solicita después de crear la ficha y no se conserva en React ni en auditoría.
- El listado mantiene búsqueda, filtros, edición, archivo/recuperación y acciones de acceso, con etiquetas más comprensibles y estado de acceso visible.
- Se corrigió una carrera de estado que podía reabrir el editor detrás del diálogo de habilitación.
- Las fixtures reinician únicamente jornadas de `E2E-EMP` y datos de onboarding identificados por códigos E2E, sin tocar datos reales. Regresión final: **26/26 Playwright** (`workers` + `worker-access`), **223/223 unitarias**, lint, build y `git diff --check` correctos.

### UX-3 — Obras, alta guiada y expediente — 02-12-2026

- El listado de Obras conserva sus contratos y operaciones existentes, pero presenta búsqueda, filtros, estados vacíos y una acción principal «Ver obra» con jerarquía más clara.
- La creación se reorganizó visualmente en cuatro grupos guiados (vinculación, datos de la obra, fechas y revisión), con progreso, navegación y resumen final. Se mantienen los mismos identificadores, validaciones y payload del backend; no se añadieron campos ni migraciones.
- El detalle continúa agrupando resumen, información, fechas y documentación. Las subidas, versiones, descargas y permisos reutilizan `workService` y el Storage privado ya aprobado; no se presentan costes o rentabilidad como funcionalidades disponibles.

Validación real posterior al cambio: **5/5 Playwright PASS** (`obr1-works.e2e.spec.js` y `doc-obr1d-documents.e2e.spec.js`), incluyendo creación/edición/estado de obra, aislamiento del empleado, subida/versionado/descarga y comprobación móvil sin desbordamiento. Controles: **223/223 unitarias**, lint PASS, build PASS y `git diff --check` PASS. La regresión de trabajadores/fichaje permanece acreditada por la ejecución previa **26/26 PASS**. Todo se ejecutó contra Supabase E2E local; producción, RLS, RPC, auditoría y persistencia no fueron modificados.

Limitación conocida: el asistente mantiene los campos del formulario agrupados en una única vista para conservar compatibilidad con los contratos y pruebas existentes; el progreso y la revisión son visuales, sin cambiar el flujo persistente.

### UX-3B — asistente secuencial de creación de obras — 02-12-2026

`GuidedWorkForm` muestra ahora únicamente el bloque correspondiente al paso
actual: identificación y vinculación, datos de la obra, fechas y revisión.
Incluye progreso accesible, `Atrás`, `Continuar`, cancelación, validación de
los campos visibles y confirmación final. Los valores se conservan al avanzar
y retroceder; no se ejecuta ninguna escritura hasta confirmar y el botón de
confirmación queda bloqueado durante el guardado.

Se actualizaron los E2E para recorrer el wizard real, incluido el flujo de
edición y la regresión documental. Resultado: **5/5 Playwright PASS** (3 OBR-1
y 2 DOC-OBR-1D). Tras detectar residuos de dos obras ficticias de una ejecución
anterior, se eliminaron únicamente esas filas y sus auditorías por UUID en el
entorno E2E local; no se tocaron datos reales ni producción. Unitarias
**223/223 PASS**, lint, build y `git diff --check` correctos.

### Auditoría UX-FINAL — estado de cierre — 02-12-2026

Inventario de pantallas revisado: Inicio, Trabajadores, Mi fichaje, Historial,
Perfil, Jornadas, Incidencias, Alertas, Informes, Control mensual, Documentos,
Licitaciones, Obras, Documentos de obra, Configuración y Presupuestos. Las
pantallas con pruebas específicas existentes mantienen sus recorridos y no se
detectó una regresión funcional en los cambios UX-2/UX-3B.

Estado verificable actual: Obras/documentación **5/5 PASS**, trabajadores y
worker-access **26/26 PASS** previamente, unitarias **223/223 PASS**, lint/build
y `git diff --check` PASS. La ejecución integral de 73 pruebas no pudo cerrarse
en esta pasada porque el entorno oficial conservaba fixtures de alertas y
documentos de una ejecución anterior; el runner comenzó a fallar antes de
completar esos recorridos. No se cuenta como aprobación integral. No se crea
commit de cierre UX-FINAL hasta repetir la suite desde fixtures reinicializadas
por el lanzador E2E oficial.

La comprobación del lanzador oficial confirmó además un bloqueo de
infraestructura: su volumen `priteca-e2e-compose-db-data` no contiene
`public.monthly_control_audit_log` (`ERROR: relation ... does not exist`), por
lo que corresponde a una línea histórica anterior a CM-1 y no puede ejecutar
el seed integral. La composición `priteca-release-official` sí contiene el
esquema completo y ejecutó 73 tests, pero se lanzó sin el seed compatible; esa
ejecución mostró residuos de alertas/documentos y no se contabiliza como cierre.
No se modificaron volúmenes protegidos ni se borraron datos para ocultar el
problema.

### Cierre UX-FINAL — validación integral reproducible — 02-12-2026

Se creó el entorno aislado `priteca-uxfinal`, con volúmenes nuevos
`priteca-uxfinal-db-data`, `priteca-uxfinal-storage-data` y red interna
`priteca-uxfinal-net`; el volumen histórico `priteca-e2e-compose-db-data` no
se reutilizó ni modificó. Se verificaron `public.monthly_control_audit_log`,
`storage.buckets` y `public.works`. El seed reproducible se ordenó como:
fixtures base/Auth, integración documental, CM-3 y CAL-2B. Los trabajadores
archivados ficticios conservan su historial y reciben identificadores lógicos
apartados para evitar colisiones en ejecuciones sucesivas.

Se corrigieron expectativas E2E que habían quedado obsoletas por el dashboard
operativo (títulos «Centro de operaciones» y acciones duplicadas entre menú y
tarjetas rápidas). También se acotaron los selectores de navegación al menú
principal.

Resultado de dos ciclos completos independientes: **73/73 PASS** en la primera
ejecución y **73/73 PASS** en la segunda, sin reintentos, skips ni fallos.
Controles finales: **223/223 unitarias**, lint PASS, build PASS y
`git diff --check` PASS. La aplicación local continúa disponible en
`http://127.0.0.1:5173/`; no se modificaron Supabase remoto ni producción.

Inventario UX-FINAL: Inicio, trabajadores, fichaje, historial, perfil,
jornadas, incidencias, alertas, informes, Control mensual, documentos,
licitaciones, obras, documentos de obra, configuración y presupuestos:
**PASS** mediante recorridos E2E y comprobaciones responsive incluidas en la
suite. Limitaciones funcionales documentadas (por ejemplo, estimaciones
orientativas y documentos privados) no son defectos UX.

**UX-FINAL: APROBADA EN E2E LOCAL PRIVADO.**

### Formación y certificados — extensión documental laboral — 02-12-2026

Se amplió `worker_documents` sin crear un repositorio paralelo. La migración
`20261202100000_phase_3a3_training_certificates.sql` añade metadatos de curso,
centro formador, fecha, duración, caducidad, estado de revisión y motivo.
Empleado y administración usan el bucket privado `labor-documents`; el
empleado solo puede crear certificados de su propia ficha activa y consultar
los propios, mientras owner/capacidad laboral puede revisar, publicar,
validar, solicitar corrección y descargar dentro de su organización. Las
políticas Storage y RLS mantienen el aislamiento y el trigger existente
registra actor y operación en la auditoría append-only.

La prueba Playwright específica empleado → subida → owner → validación →
descarga pasó **1/1** en `priteca-uxfinal`; las unitarias **223/223**, lint,
build y `git diff --check` pasaron. La regresión documental histórica se
había validado previamente 3/3; debe repetirse junto con la suite completa
antes de cualquier publicación. No se modificó producción.

En la repetición integral con la migración aplicada se descubrieron 74 tests:
64 PASS y 10 FAIL. El caso nuevo de certificados pasó dentro de la suite;
los fallos restantes son regresiones/contaminación histórica de documentos y
fixtures de acceso/fichaje (incluido un estado de trabajador no reiniciado),
no se contabilizan como aprobados. No se crea commit de release hasta aislar
y corregir esos 10 fallos.

### Cierre de regresión UX-FINAL y certificados — 02-12-2026

Se aislaron las diez causas observadas: ocho fallos de fichaje eran cascada del
aprovisionamiento `worker-access` cuando el runtime Edge no estaba arrancado o
había quedado en un estado transitorio; el alta y el restablecimiento devolvían
`Failed to fetch` y dejaban la sesión ficticia sin preparar. El noveno fallo
era una expectativa E2E que consultaba un `role=status` global en vez del
estado de Trabajadores. El décimo era la selección del trabajador documental
que no se conservaba tras una recarga, provocando una localización dinámica
inestable. Se corrigieron los selectores y la prueba vuelve a seleccionar el
trabajador por su UUID después de recargar. La preparación reproducible ahora
reinicia explícitamente Edge, aplica los cinco seeds en orden y recarga el
esquema PostgREST; no borra el volumen histórico protegido.

Dos ejecuciones independientes sobre `priteca-uxfinal` terminaron **74/74
PASS**, **0 FAIL**, **0 SKIP** y **0 reintentos** cada una. La prueba específica
de certificados (empleado sube → administración valida → descarga privada) y
la regresión documental 3/3 también pasan. Controles finales: **223/223
unitarias**, lint PASS, build PASS, bundle E2E local-only PASS y `git diff
--check` PASS. No se modificó producción, Supabase remoto ni datos reales.

**UX-FINAL y certificados 3A.3: APROBADOS EN E2E LOCAL PRIVADO.**

### Auditoría de preparación para producción — 02-12-2026 (solo lectura)

La release local congelada es `cd814358b6f63f667f171f83ad3c8f46fd9b435a`.
La inspección remota confirmó Supabase `priteca` (`yugpxenxjpjicxyznlxz`) en
`ACTIVE_HEALTHY`, PostgreSQL 17.6.1, y Vercel `presupuestos` con producción
READY en `presupuestos-alpha.vercel.app`, todavía sobre el commit
`2f6e03c2f136af75f805722292e39ce9959ba4f7`. No se aplicaron escrituras.

Producción tiene aplicadas las migraciones hasta
`20261124100000_phase_2e_time_reports`; quedan 28 migraciones locales de 2F a
3A.3. La consulta de objetos confirmó que no existen todavía en producción las
tablas de solicitudes 2F, documentos laborales, Control mensual, calendarios,
alertas, licitaciones, obras ni certificados; tampoco están publicadas sus
funciones. Solo aparece el bucket `company-assets`, no los buckets privados
laborales o de obra. Las tablas existentes mantienen RLS y las políticas de
fichaje observadas. Los recuentos agregados consultados fueron 26
organizaciones, 10 membresías, 4 trabajadores, 4 jornadas y 9 perfiles; no se
extrajeron datos personales.

No hay ramas Supabase de staging y Vercel no tiene deployment de la rama de
release. Por tanto, la release integral está **BLOQUEADA PARA PUBLICACIÓN**:
primero requiere backup recuperable, ensayo aislado de las 28 migraciones,
creación/autorización de un backend de preproducción y comprobación de Auth,
URLs de recuperación, Storage y capacidades. La presencia de variables
`VITE_SUPABASE_URL` y `VITE_SUPABASE_PUBLISHABLE_KEY` en Preview/Production se
confirmó sin descifrar valores; su correspondencia con el proyecto correcto
queda pendiente de verificación controlada.

### UX-FINAL — portal del trabajador — 02-12-2026

Se completó el portal personal Mobile First reutilizando fichaje, historial,
solicitudes de corrección, documentos publicados y seguridad existentes. La
navegación inferior queda reducida a cuatro secciones: Inicio, Jornadas,
Documentos y Perfil. El fichaje permanece como acción principal en Inicio;
el cambio de contraseña solo aparece en Perfil y seguridad. No se añadió un
calendario personal sin un contrato de datos publicado: se informa de su
disponibilidad únicamente cuando exista planificación autorizada.

La validación aislada del portal pasó 4/4 (390 y 360 px, entrada/salida,
historial, asistente y perfil); las regresiones afectadas pasaron 41/41 y la
regresión integral final pasó **73/73**, sin skips ni reintentos. Unitarias
**223/223**, lint, build y `git diff --check` también PASS. Todo se ejecutó
contra `priteca-uxfinal` con datos ficticios y red interna; no se tocó
Supabase remoto ni producción.

### Preproducción y fichaje operativo — 02-12-2026 (solo lectura)

La inspección remota confirmó el proyecto Supabase `yugpxenxjpjicxyznlxz` en
estado `ACTIVE_HEALTHY`, con el esquema de fichaje de la release publicada
(trabajadores, jornadas, RLS y estado de seguimiento) y la función Edge
`worker-access` activa. No se realizaron fichajes reales ni escrituras. Esto
no acredita todavía el recorrido operativo de Alexis, Víctor, Enmanuel u
Óscar: la verificación de sus sesiones, la correspondencia de las variables
Vercel con el proyecto y las cuotas requieren comprobación autorizada sin
exponer valores secretos.

Daniel no se vinculó en producción. El procedimiento seguro existente
`set_worker_identity_with_revision` permite enlazar una identidad Auth que ya
pertenezca activamente a la organización con rol `owner`, `admin` o `employee`,
con revisión, motivo y `worker_identity_audit_log`; conserva por tanto el rol
owner. `worker-access` no es válido para Daniel porque rechaza la gestión de
cuentas owner/admin. Falta ejecutar el caso equivalente con un owner ficticio
en E2E y documentar su evidencia antes de operar sobre Daniel.

No existe una rama Supabase de staging ni un deployment Vercel de la rama de
release. Las migraciones posteriores a `20261124100000_phase_2e_time_reports`
no se han ensayado en un destino remoto aislado; el inventario y la
preproducción permanecen pendientes. Estado: **RELEASE BLOQUEADA PARA
PUBLICACIÓN** hasta disponer de backup verificable, staging independiente,
ensayo de migraciones, validación de variables/Auth/Storage y prueba local del
owner como trabajador.

### Vinculación owner como trabajador y vía de staging — 02-12-2026

La prueba SQL aislada `owner_worker_link_and_clock` pasó sobre
`priteca-release-official-db` (transacción con `ROLLBACK`): un owner ficticio
fue vinculado por `set_worker_identity_with_revision` desde un administrador,
conservó su membresía `owner`, registró entrada y salida, dejó una jornada
cerrada persistida y generó auditoría de identidad. La suite existente
`phase2a_time_tracking.sql` también pasó completa. No se modificó código ni
producción. La prueba de navegador para el owner queda pendiente; el router
local sí expone `time-tracking` a las sesiones no employee, por lo que no se
ha identificado una limitación de frontend que requiera parche.

La prueba Playwright `owner-worker-time-tracking.e2e.spec.js` cubre ahora el
recorrido completo en escritorio y móvil: login, panel administrativo, Mi
fichaje, identidad laboral, entrada, salida, persistencia tras cerrar sesión,
historial y conservación del acceso owner. Resultado: **2/2 PASS** sobre el
gateway E2E local, usando Chrome instalado y una clave pública ficticia local.
Las regresiones técnicas posteriores pasaron: **223/223 unitarias**, lint,
build y `git diff --check`.

La vía concreta de staging es una rama Supabase del proyecto `priteca`:
organización `Proyectos` (`vqglgdsbnyzwggcnzpvd`), coste consultado
`0.01344 USD/hora`. No se creó porque requiere confirmación explícita de
coste. Tras su aprobación: crear la rama, aplicar las migraciones pendientes,
validar Auth/RLS/Storage y configurar una Preview Vercel con variables de esa
rama. No existe aún Preview ni backend remoto de staging.

### Corrección real de vinculación PRT-005 — 03-12-2026

Las comprobaciones de solo lectura sobre `yugpxenxjpjicxyznlxz` confirmaron:
worker `180c7ae1-994d-4c0c-89b8-fe035445294f`, código `PRT-005`, revisión 2,
identidad actual `a03f75f5-7e35-4499-902a-62f730e51ab2`, cero jornadas
asociadas y la identidad objetivo `f0f5839f-53cb-4109-a148-ef361adda9a5`
como miembro activo con rol `owner` en la misma organización.

La sustitución no se ejecutó: no se pudo accionar de forma fiable el control
de la sesión web autenticada de Alexis desde el automatizador disponible y no
se utilizó SQL privilegiado para simularla ni una credencial de servicio. No
se modificó ningún dato remoto. Estado: **VINCULACIÓN REAL PENDIENTE**; requiere
ejecutar `set_worker_identity_with_revision` desde la sesión autenticada de
Alexis con la revisión recién leída y verificar inmediatamente la auditoría.

### Acción administrativa para corregir la cuenta vinculada — 03-12-2026

Se incorporó en el módulo Trabajadores la acción **«Corregir cuenta vinculada»**.
Utiliza exclusivamente la sesión autenticada del administrador: consulta la
membresía activa de la cuenta destino en la organización, muestra cuenta actual,
revisión y destino, exige confirmación explícita y llama a
`set_worker_identity_with_revision` con la revisión esperada. Tras la operación
recarga la ficha y la última entrada de `worker_identity_audit_log`; no crea
cuentas, no cambia roles, no usa `service_role` y no modifica jornadas.

La prueba unitaria del contrato de repositorio pasa (8/8) y la regresión técnica
completa mantiene **223/223 unitarias**, lint, build y `git diff --check`.
La prueba Playwright local de owner quedó pendiente en esta ejecución porque la
fixture de sesión no mostró la navegación esperada (`Inicio`); no se ha
contabilizado como PASS ni se ha tocado ningún dato remoto. La publicación mínima
es frontend-only: no requiere migraciones, pero queda pendiente validarla contra
la base de producción antes de solicitar despliegue.

La fixture E2E se corrigió reaplicando el seed idempotente antes de cada ciclo:
el 401 provenía de una credencial local no restablecida, no de la navegación.
Con la clave pública local compatible del gateway, el recorrido específico de
vinculación pasó **1/1**, y la regresión owner + vinculación pasó **3/3**.
El seed se volvió a aplicar al finalizar para dejar `E2E-BASE` desvinculado.

### UX-FINAL — validación responsive reproducible — 04-12-2026

Se creó el entorno E2E aislado `priteca-uxfinal-official` con la distribución
oficial de Supabase, red privada y volúmenes nuevos
`priteca-uxfinal-official-20261204-db-data`,
`priteca-uxfinal-official-20261204-db-config` y
`priteca-uxfinal-official-20261204-storage-data`. Los volúmenes históricos y
las copias protegidas no se modificaron ni eliminaron. El error inicial
`public.profiles already exists` quedó aislado al entorno histórico; el
bootstrap nuevo parte de una base vacía y coherente.

Se aplicaron las 68 migraciones locales en orden, sin duplicados. La
comprobación de esquema confirmó la existencia de
`public.monthly_control_audit_log` (y del resto de tablas, RPC, RLS y Storage
necesarios). El runner `.local/priteca-e2e/run-playwright.ps1` ahora selecciona
explícitamente `uxfinal`, valida el esquema antes de ejecutar, carga las
fixtures UTF-8 mediante `docker cp`/`psql -f` y no reutiliza el volumen
histórico incompatible. Las fixtures son ficticias, aisladas e idempotentes.

Resultados verificables sobre este entorno: **78/78 Playwright PASS**, sin
SKIP ni reintentos; **224/224 pruebas unitarias PASS**; lint, build y
`git diff --check` PASS. Se generaron capturas reales a 360, 390, 430, 768 y
1440 px para Inicio, Mi fichaje, Personal, Jornadas, Tareas/Más y dashboard.
Las aserciones responsive comprobaron navegación por rol, ausencia de barras
duplicadas, desbordamiento horizontal y acceso a los módulos de Inicio,
Personal, Jornadas, Tareas, Obras, Licitaciones y Presupuestos.

El cambio técnico quedó registrado en `6f8aae5`
(`test(e2e): isolate UX final runner and fixtures`). No hubo cambios en
Supabase remoto, producción, migraciones remotas, RLS ni datos reales. Estado:
**UX-FINAL APROBADA EN E2E LOCAL**; la preview Vercel requiere publicar la rama
para reflejar este commit y no se considera validación de producción.

### Navegación UX por cinco módulos — 04-12-2026

Sobre `feature/ux-navigation-dashboard` se agrupó la navegación en cinco
módulos principales: Personal, Obras, Licitaciones, Presupuestos y
Administración. El sidebar de escritorio muestra únicamente esos grupos y sus
herramientas existentes; en móvil se mantienen Inicio, Personal, Fichar y Más,
con las demás áreas dentro de hubs progresivos. Se conservaron las rutas,
servicios, permisos y contratos existentes, sin migraciones SQL ni cambios en
Supabase.

La validación de navegación se adaptó a la nueva jerarquía (incluidos owner,
admin y employee), con capturas reales a 360, 390, 430, 768 y 1440 px y sin
desbordamiento horizontal. La suite integral local aislada quedó en **78/78
Playwright PASS**, junto con 224/224 unitarias, lint, build y `git diff --check`.

### Mi fichaje: propuesta de interfaz y salida olvidada (04-12-2026)

- Cambio preparado en copia de revisión a partir de `60ea9d8`, sin desplegar ni cambiar Supabase, permisos, RPC, cron ni datos reales. Tarjeta de fichaje con paleta y marca existentes, un solo botón de mutación, recuperación explícita si el resultado no pudo confirmarse e historial en Jornadas.
- «Salí antes» reutiliza la solicitud existente de salida olvidada y la jornada vinculada, conserva la entrada exacta del servidor y no cambia la jornada por enviar la solicitud. Se distingue hora solicitada de hora de envío. Los campos locales de correcciones se interpretan en Europe/Madrid y no se inventa una hora en un cambio estacional ambiguo.
- Validación de esta copia: 226 unitarias, lint, build y diff check. Prueba en Chromium de la app con respuestas simuladas a 360, 390 y 1440 px, incluyendo fallo anterior a guardar, respuesta perdida posterior sin segunda mutación, entrada, salida y envío de corrección para las 17:00 desde un navegador en UTC, conservando la entrada y dejando la jornada abierta. No se repitió la suite integral con Supabase aislado ni se probó la aprobación de la solicitud contra PostgreSQL en esta copia.
- Siguiente prueba para nóminas: verificar en la RPC efectiva del entorno aislado que un turno 30/11 23:00–01/12 01:00 Madrid no sume 2 h en cada mes según la regla que confirme gestoría. Añadir también una salida de noviembre comunicada en diciembre y dos tramos de un mismo día. No se ha modificado el cierre mensual.

### Control mensual: atribución de correcciones (04-12-2026)

- En copia de revisión, la migración `20261204121000_monthly_control_correction_shift_month.sql` asigna correcciones al mes de la entrada solicitada en Europe/Madrid. Conserva la fecha de envío y aplica el mismo criterio al aviso, los contadores y la huella de revisión. No altera marcas, permisos, ni aplica descuentos por comida.
- Caso de regresión en `supabase/tests/monthly_control_correction_shift_month.sql`: una jornada de viernes comunicada el lunes del mes siguiente obliga a revisar el mes de la jornada, no modifica el mes de envío y conserva la fecha de solicitud. Falló con las funciones anteriores y pasó en PostgreSQL embebido con esquema y autenticación de prueba. No se repitió la suite integral en Supabase ni la aprobación real de la solicitud.
- PRITECA confirma dos fichajes diarios y planificación de lunes a viernes de 08:00 a 17:00 con una hora flexible de comida, sin marcas a mediodía. El tiempo entre las dos marcas no se interpreta como horas netas de nómina. Quedan fuera de este cambio el cálculo neto y el doble conteo de horas de un turno que cruce de mes.

### Paquete integrado de revisión de fichaje y control mensual (04-12-2026)

- No se añaden marcas de comida. El tiempo entre las marcas se etiqueta y se
  exporta como tal, sin descontar pausas. «Actualizar resumen» vuelve a
  preparar el periodo visible después de resolver incidencias.
- La duración reportada se recorta a los límites del mes en Europe/Madrid
  para evitar duplicar horas. Los días con entrada se deduplican por fecha.
  Se mantiene separado de la planificación (08:00–17:00 con una hora flexible
  de comida, lunes a viernes) y no calcula horas netas de nómina.
- La regresión ampliada comprueba, con el SQL de la aprobación administrativa
  en PostgreSQL embebido, que una salida olvidada conserva la hora exacta de
  entrada y queda en su mes. Comprueba también dos tramos del mismo día y el
  reparto de tiempo al cruzar el mes. La prueba de navegador con respuestas
  simuladas es complementaria, no sustituye al E2E en Supabase.
- No se modifica la rama remota, no hay despliegue, ni correos ni datos reales.
  Pendiente la validación integral en Supabase E2E antes del piloto.

### Validación E2E del paquete integrado (04-12-2026)

- El parche `PRITECA-fichaje-y-control-mensual.patch` se comprobó con
  `git apply --check` y se aplicó sin conflictos sobre `60ea9d8` y sobre la
  rama de trabajo. Los cambios ya existentes no se reaplicaron.
- Se creó la composición oficial aislada `priteca-patch-validation` con los
  volúmenes nuevos `priteca-patch-validation-db-data`,
  `priteca-patch-validation-db-config` y `priteca-patch-validation-storage-data`;
  no se tocaron los volúmenes históricos. Se aplicaron 69 migraciones locales,
  incluida `20261204121000_monthly_control_correction_shift_month.sql`, y se
  cargaron únicamente las cinco fixtures sintéticas declaradas por el runner.
- `supabase/tests/monthly_control_correction_shift_month.sql`: PASS. La suite
  Playwright integral descubrió y ejecutó 78 pruebas: **78/78 PASS**, 0 FAIL,
  0 SKIP y 0 reintentos. También pasaron aisladamente fichaje/correcciones
  (8/8), documentos laborales (3/3), certificados (1/1) y trabajadores/fichaje
  (25/25).
- Durante la validación se corrigieron dos defectos de integración visual:
  el acceso administrativo global se rotuló como «Documentos» para no competir
  con «Documentos de obra», y el portal del empleado mantiene «Cerrar sesión»
  disponible desde cualquier sección sin duplicar el control del perfil.
- Estado técnico posterior: 226/226 unitarias, lint, build y `git diff --check`
  PASS. El build E2E se reconstruyó con Kong local y clave pública sintética;
  no se usó producción, no se desplegó ni se activaron comunicaciones.
