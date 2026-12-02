# SEG-1 — Copias y recuperación operativa

## Alcance

Esta entrega protege y restaura únicamente el entorno E2E local de PRITECA. No demuestra que producción ni Supabase gestionado tengan copias configuradas. El backup separa:

- `postgres.dump`: copia completa de referencia del clúster de la instancia E2E.
- `postgres-app.dump`: esquema `public` y datos de aplicación (trabajadores, fichajes, incidencias, documentos, control mensual, presupuestos y auditoría).
- `storage.tar`: archivos binarios y metadatos físicos de Storage local.

`auth-data.dump` contiene los datos ficticios de `auth.users` e `auth.identities`; no se inventan contraseñas ni UUID. El bootstrap gestionado de Auth/Storage se conserva y se migra con las imágenes oficiales. Las demás tablas operativas Auth (sesiones, refresh tokens, MFA y auditoría) quedan fuera del restore de prueba porque su esquema depende de migraciones del servicio y no deben copiarse a ciegas entre revisiones.

## Scripts reproducibles

Desde la raíz del repositorio, con la composición oficial E2E levantada:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/seg1-backup-e2e.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/seg1-restore-e2e.ps1 -BackupDirectory .local/seg1-backups/<marca-temporal>
```

`seg1-backup-e2e.ps1` usa `pg_dump -Fc` dentro del contenedor y `docker cp` (evita corrupción binaria por redirección PowerShell), crea SHA-256 y valida `pg_restore -l`. Storage se archiva con `tar` desde `/var/lib/storage` y se cuenta el número de archivos.

`seg1-restore-e2e.ps1` valida el manifiesto antes de arrancar, crea contenedor y volúmenes nuevos en una red interna sin puertos, arranca GoTrue y Storage oficiales para aplicar sus migraciones, restaura `auth.users`/`auth.identities`, el esquema de aplicación, `storage.buckets/objects` y el tar binario. Los event triggers se desactivan temporalmente durante `pg_restore` y se reactivan antes de comprobar tablas; la operación ocurre únicamente en la base desechable.

## Evidencia local (26-11-2026)

- Backup: `.local/seg1-backups/20261126-132658` — código 0.
- `postgres.dump`: 594778 bytes, SHA-256 `C57E67E97988044E0838BEEFE2E235C838A6CC287C50BBB90B0F34B639616962`.
- `postgres-app.dump`: 223815 bytes, SHA-256 `857BC9AB3E93882940D9AC5141F63572E5F9C180D042AFD1A821A3E1BB59`.
- `storage.tar`: 54784 bytes, SHA-256 `82FB12D625307B13D3263D0424FDE56945DEACCEE18B513E8830E01A8F9BEF56`.
- Storage archivado/restaurado: 13 archivos.
- Restauración aislada: código 0, contenedor `priteca-seg1-restore-db` efímero y volúmenes nuevos `priteca-seg1-restore-data`/`priteca-seg1-restore-storage` conservados para inspección.
- Comprobación restaurada: `workers=5`, `work_sessions=2`, `worker_documents=12`, `monthly_control_drafts=3`, además de las relaciones de aplicación y auditoría presentes.
- No se copiaron documentos reales ni se imprimieron claves, tokens, contraseñas o URLs firmadas. Las trazas no contienen `service_role`, `JWT_SECRET` ni valores de claves.
- Login GoTrue restaurado: PASS con `admin.e2e@example.test`; el UUID se conserva (`22222222-2222-2222-2222-222222222222`) y dos trabajadores mantienen vínculo con `auth.users`.
- PostgREST/RLS restaurado: PASS; admin obtuvo 2 fichas, employee no obtuvo fichas ajenas y anon recibió conjunto vacío.
- Auth/Storage oficiales arrancaron en la composición restaurada sin puertos publicados. La descarga directa y la generación de URL firmada devolvieron `400 NoSuchKey` pese a que metadato, versión y ruta física coinciden; queda pendiente resolver la resolución de backend Storage antes de declarar recuperación integral.

## Storage y restauración

PostgreSQL no contiene los bytes de Storage. La recuperación requiere restaurar conjuntamente el archivo `storage.tar` y conservar la correspondencia entre `storage.objects` y el volumen binario. En el destino real se debe usar la herramienta oficial de backup de Storage, verificar hashes y revisar permisos antes de abrir descargas.

## Política operativa propuesta

Copias diarias incrementales y una completa semanal; retención mínima 30/12 semanas respectivamente; cifrado gestionado fuera del host; acceso separado para operadores; prueba de restauración mensual en un proyecto desechable; alerta ante fallo o hash inconsistente; rotación documentada y eliminación conforme a la política legal de conservación documental. La frecuencia, retención, cifrado y ubicación externa siguen pendientes de aprobación para producción.

## Procedimiento ante fallo

Detener la publicación y conservar la base existente. No ejecutar `reset` ni borrar volúmenes. Verificar primero el manifiesto y los hashes; restaurar en un proyecto temporal; comparar recuentos, relaciones, auditoría y archivos; y solo después solicitar autorización explícita para una recuperación del destino. Publicar una versión anterior del frontend no revierte migraciones SQL.

## Pendientes de producción

Configurar el proveedor de backups gestionados, retención y cifrado; respaldar también sesiones/refresh/MFA conforme a la versión exacta de GoTrue; resolver la discrepancia `NoSuchKey` en Storage; definir almacenamiento externo y establecer monitorización y responsables. Hasta entonces, la plataforma no debe declararse protegida en producción.

## SEG-1C — diagnóstico de `NoSuchKey` (27-11-2026)

Se comparó el mismo objeto ficticio en origen y restauración:

- Metadatos `bucket_id`, `name`, `version` y `metadata`: hash idéntico.
- Buckets y migraciones internas Storage: hash idéntico.
- Configuración no secreta (`TENANT_ID`, `GLOBAL_S3_BUCKET`, raíz, backend y URL): idéntica.
- Montaje efectivo: `/var/lib/storage` en ambos contenedores.
- Árbol físico completo: 13 archivos y hash idéntico; el archivo seleccionado coincide byte a byte.
- Origen: descarga autenticada HTTP 200.
- Restauración: HTTP 400 `NoSuchKey`, también al solicitar URL firmada.

La evidencia descarta archivo ausente, ruta física distinta, checksum incorrecto, permisos del fichero, bucket, tenant y configuración declarada. El defecto queda acotado a la resolución interna del backend Storage restaurado (estado/índice interno que no queda reproducido por `storage.objects` + tar). No se modificaron metadatos ni se desactivó RLS.

La corrección mínima pendiente es sustituir el tar directo por el procedimiento oficial de exportación/importación de Storage o reproducir el índice interno que la versión `storage-api:v1.89.12` requiere. No se debe inventar una ruta alternativa ni duplicar archivos. Hasta verificar descarga HTTP 200 y URL firmada, SEG-1B/SEG-1C permanece parcial.

## SEG-1D — intento controlado de corrección y bloqueo reproducible (27-11-2026)

Se creó una restauración independiente con el sufijo `seg1d`, sin reutilizar ni borrar `priteca-seg1-restore-data`/`priteca-seg1-restore-storage`. El restaurador quedó parametrizado con `-ResourceSuffix` y replica los valores no secretos oficiales `GLOBAL_S3_BUCKET=stub`, `TENANT_ID=stub` y `REGION=stub`; antes utilizaba `local`/`seg1`, que no correspondían con la distribución fuente. La restauración PostgreSQL/Auth/metadata/binarios terminó con código 0 y los mismos recuentos (`workers=5`, `work_sessions=2`, `worker_documents=12`, `monthly_control_drafts=3`, `auth.users=12`, objetos Storage=13, archivos=13).

La validación HTTP se ejecutó dentro de la red interna con la cuenta ficticia `admin.e2e@example.test`: login GoTrue HTTP 200, pero la descarga autenticada del mismo objeto continuó devolviendo HTTP 400 `NoSuchKey`. La ruta calculada por la imagen local (`TenantLocation`) coincide con el archivo existente bajo `/var/lib/storage/stub/stub/labor-documents/.../<version>`. Activar `MULTI_TENANT=true` no es una reparación válida sobre este backup: el runtime intenta ejecutar su bootstrap de migraciones de tenants y falla con `duplicate key value violates unique constraint "migrations_pkey"`, porque ese control-plane no forma parte del alcance restaurado.

También se inspeccionó la imagen local `storage-api` y su distribución oficial: no contiene una CLI ni un comando de exportación/importación de archivos. Por tanto no se aplicó ninguna reparación de rutas, duplicación de objetos, cambio de bucket, desactivación RLS ni modificación del historial. El bloqueo queda demostrado en la capa de resolución/control-plane de Storage; el tar y los metadatos por sí solos no constituyen una recuperación funcional.

**Resultado SEG-1D:** PARCIALMENTE VERIFICADA / BLOQUEADA PARA APROBACIÓN INTEGRAL. Requisito pendiente: obtener y ejecutar el procedimiento oficial compatible para preservar/restaurar la configuración de Storage (incluido su modo de ubicación/control-plane) antes de volver a validar descarga autenticada y URL firmada.

## SEG-1E — diagnóstico decisivo y recuperación por API (27-11-2026)

En la restauración `seg1d`, con Storage single-tenant estable y sin activar multitenancy experimental:

1. Un archivo nuevo creado mediante la API oficial falló inicialmente con el JWT de administrador por RLS (`403 AccessDenied`), como esperaba la política. La preparación de la fixture se repitió exclusivamente con la credencial técnica del servidor local, sin exponerla ni usarla en React.
2. Ese archivo nuevo se descargó inmediatamente con HTTP 200 y se generó/probó una URL firmada con HTTP 200.
3. El objeto restaurado original, con los mismos metadatos, versión, ruta física y hash, continuó devolviendo HTTP 400 `NoSuchKey`.
4. Los xattrs del volumen fuente incluyen `user.supabase.cache-control` y `user.supabase.content-type`; el `tar` restaurado no los conserva. La imagen tolera xattrs ausentes al leer metadatos, por lo que esto identifica una diferencia real del almacenamiento pero no permite atribuir por sí solo toda la resolución interna.
5. Se importaron por API los bytes verificados del objeto original a una ruta ficticia nueva. Resultado: subida HTTP 200, descarga HTTP 200, SHA-256 `300ba6147fc382b532753c0b1c2f3033f1274b391011db8625ba42afcdbdc757`, URL firmada HTTP 200 y descarga firmada HTTP 200. Los dos objetos temporales se eliminaron después mediante la API.

**Conclusión demostrada:** Storage funciona; el fallo es específico del objeto/volumen restaurado mediante copia cruda. La recuperación compatible debe crear los objetos mediante la API oficial (o importar un formato oficial que reproduzca sus metadatos y estado), conservar un mapa lógico `bucket/name -> nuevo id/version`, y actualizar las referencias de aplicación de forma controlada. No se debe insertar de nuevo `storage.objects` por SQL ni sobrescribir el documento histórico durante la importación.

La recuperación integral de los 13 objetos y la rematriculación de referencias aún no se ejecutó; por ello SEG-1 no se aprueba todavía.

## SEG-1F — recuperación funcional por API oficial (27-11-2026)

Se ejecutó la recuperación sobre dos volúmenes PostgreSQL/Storage nuevos e independientes (`seg1f2` y `seg1f3`), sin reutilizar los volúmenes protegidos ni publicar puertos. La importación no inserta `storage.objects` por SQL: crea los buckets privados y cada objeto mediante la API oficial de Storage, usando exclusivamente un JWT efímero de servidor generado dentro de la ejecución. Las rutas lógicas se conservaron, por lo que las 12 filas de `public.worker_documents.storage_path` no necesitaron ser reescritas.

Resultados por instancia:

- Restauración de esquema/Auth/datos: código 0; `workers=5`, `work_sessions=2`, `worker_documents=12`, `monthly_control_drafts=3`, `auth.users=12`, Storage físico inicial=13.
- Importación API: 13/13 objetos creados, en `baseline-private` y `labor-documents`; no se sobrescribieron objetos existentes.
- Descarga directa autenticada: 13/13 HTTP 200 y SHA-256 idéntico al fichero fuente.
- URL firmada de duración limitada: 13/13 generadas y descargadas HTTP 200, con SHA-256 idéntico.
- Referencias: 12/12 `worker_documents.storage_path` coinciden con un objeto de `labor-documents`; no se crean duplicados.
- Buckets: `baseline-private`, `company-assets` y `labor-documents` permanecen `public=false`.
- Acceso sin autorización: el endpoint no revela el objeto y devuelve rechazo controlado (`NoSuchBucket`/4xx), sin convertirlo en acceso público.

La segunda instancia reprodujo los mismos recuentos, hashes y respuestas. El procedimiento queda limitado al E2E local: el JWT técnico es efímero, no se registra y no se incorpora a React. La API genera nuevos `id/version` internos; se conserva la referencia lógica de aplicación y no se afirma conservación de UUID de Storage, que no es un contrato necesario para `worker_documents`.

El procedimiento queda reproducible en `scripts/seg1-storage-import-e2e.ps1`. Requiere indicar explícitamente el volumen, contenedor Storage, red interna y un JWT efímero de servidor; con `-PrepareEmptyStorage` solo permite limpiar un volumen cuyo nombre cumple la convención `priteca-seg1-restore-storage-*` y un contenedor DB `priteca-seg1f*-db`.

**SEG-1F: APROBADA EN E2E LOCAL.** La recuperación de los 13 archivos, sus referencias lógicas, descargas autenticadas y URLs firmadas es reproducible en dos instancias desechables. Esto no acredita backups ni restauración funcional de producción, que siguen pendientes de configurar y probar en el destino real.
