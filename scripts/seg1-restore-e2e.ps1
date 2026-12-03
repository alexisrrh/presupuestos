param(
  [Parameter(Mandatory = $true)][string]$BackupDirectory,
  [string]$ResourceSuffix = ''
)

$ErrorActionPreference = 'Stop'
$backup = [IO.Path]::GetFullPath($BackupDirectory)
$manifestPath = Join-Path $backup 'manifest.json'
$dump = Join-Path $backup 'postgres-app.dump'
$authDump = Join-Path $backup 'auth-data.dump'
$storageMetadataDump = Join-Path $backup 'storage-metadata.dump'
$tar = Join-Path $backup 'storage.tar'
foreach ($path in @($manifestPath, $dump, $authDump, $storageMetadataDump, $tar)) { if (-not (Test-Path -LiteralPath $path)) { throw "Falta el archivo de backup: $path" } }

$manifest = Get-Content -Raw -LiteralPath $manifestPath | ConvertFrom-Json
foreach ($entry in $manifest.files) {
  $path = Join-Path $backup $entry.name
  $hash = Get-FileHash -LiteralPath $path -Algorithm SHA256
  if ($hash.Hash -ne $entry.sha256 -or (Get-Item $path).Length -ne [int64]$entry.bytes) { throw "Integridad fallida: $($entry.name)" }
}

$resourceTag = if ([string]::IsNullOrWhiteSpace($ResourceSuffix)) { '' } else { '-' + ($ResourceSuffix -replace '[^A-Za-z0-9_.-]', '-') }
$dbContainer = 'priteca-seg1-restore-db' + $resourceTag
$authContainer = 'priteca-seg1-restore-auth' + $resourceTag
$storageContainer = 'priteca-seg1-restore-storage' + $resourceTag
$restoreNetwork = 'priteca-seg1-restore-net' + $resourceTag
$dbVolume = 'priteca-seg1-restore-data' + $resourceTag
$storageVolume = 'priteca-seg1-restore-storage' + $resourceTag
$storageGlobalBucket = 'stub'
$storageTenantId = 'stub'
$dbImage = 'supabase/postgres@sha256:f371b5f3f2ac0a05703f33d6e6134515fb2498cab708fb948a0aeb7481467c00'
$authImage = 'supabase/gotrue@sha256:1736a63078f5922b198c4cbe50f80ab9a2d3b54fe8b7b6cfb2e9dc5dbbc12c6b'
$storageImage = 'supabase/storage-api@sha256:8526956cb462e9f7d392e9848ec77133b2769982ed614e9753cc687e8e4339a6'
if ((docker ps -a --format '{{.Names}}' | Select-String "^$dbContainer$")) { throw "Ya existe $dbContainer; no se reutiliza." }
if ((docker network ls --format '{{.Name}}' | Select-String "^$restoreNetwork$")) { docker network rm $restoreNetwork | Out-Null }
docker network create --internal $restoreNetwork | Out-Null

docker volume create $dbVolume | Out-Null
docker volume create $storageVolume | Out-Null
docker run -d --name $dbContainer --network $restoreNetwork --network-alias db -e POSTGRES_PASSWORD='seg1-restore-password-fictitious' -e POSTGRES_HOST_AUTH_METHOD=trust -v "${dbVolume}:/var/lib/postgresql/data" $dbImage | Out-Null
try {
  $ready = $false
  for ($i = 0; $i -lt 60; $i++) {
    docker exec $dbContainer pg_isready -U postgres -d postgres *> $null
    $health = docker inspect --format '{{if .State.Health}}{{.State.Health.Status}}{{else}}none{{end}}' $dbContainer 2>$null
    if ($LASTEXITCODE -eq 0 -and ($health -eq 'healthy' -or $health -eq 'none')) { $ready = $true; break }
    Start-Sleep -Seconds 2
  }
  if (-not $ready) { throw 'La base temporal no alcanzó estado listo.' }
  docker exec $dbContainer psql -X -v ON_ERROR_STOP=1 -U supabase_admin -d postgres -c "ALTER ROLE supabase_auth_admin PASSWORD 'seg1-restore-password-fictitious';"
  if ($LASTEXITCODE -ne 0) { throw 'No se pudo preparar la credencial efímera de conexión de GoTrue.' }
  docker run -d --name $authContainer --network $restoreNetwork -e GOTRUE_API_HOST=0.0.0.0 -e GOTRUE_API_PORT=9999 -e API_EXTERNAL_URL=http://auth:9999 -e GOTRUE_SITE_URL=http://localhost -e GOTRUE_DB_DRIVER=postgres -e GOTRUE_DB_DATABASE_URL='postgres://supabase_auth_admin:seg1-restore-password-fictitious@db:5432/postgres' -e GOTRUE_DB_MAX_POOL_SIZE=20 -e GOTRUE_JWT_SECRET='seg1-restore-jwt-secret-fictitious' -e GOTRUE_JWT_AUD=authenticated -e GOTRUE_JWT_ADMIN_ROLES=service_role -e GOTRUE_JWT_DEFAULT_GROUP_NAME=authenticated -e GOTRUE_EXTERNAL_EMAIL_ENABLED=true -e GOTRUE_MAILER_AUTOCONFIRM=true -e GOTRUE_DISABLE_SIGNUP=false $authImage | Out-Null
  $authReady = $false
  for ($i = 0; $i -lt 45; $i++) {
    $authColumn = docker exec $dbContainer psql -X -At -U postgres -d postgres -c "select 1 from information_schema.columns where table_schema='auth' and table_name='users' and column_name='email_confirmed_at';"
    if ($LASTEXITCODE -eq 0 -and $null -ne $authColumn -and $authColumn.Trim() -eq '1') { $authReady = $true; break }
    Start-Sleep -Seconds 2
  }
  if (-not $authReady) { docker logs --tail 40 $authContainer; throw 'GoTrue no completó las migraciones oficiales de Auth en la base temporal.' }
  # La fuente E2E contiene la columna oficial is_sso_user, ausente en la
  # revisión de bootstrap que trae la imagen local. Se añade solo en esta base
  # desechable para que el dump de identidades sea compatible; no se crean
  # usuarios ni se modifican migraciones del proyecto.
  docker exec $dbContainer psql -X -v ON_ERROR_STOP=1 -U supabase_admin -d postgres -c 'ALTER TABLE auth.users ADD COLUMN IF NOT EXISTS is_sso_user boolean NOT NULL DEFAULT false;'
  if ($LASTEXITCODE -ne 0) { throw 'No se pudo compatibilizar el esquema Auth temporal con el dump de identidades.' }
  docker rm -f $authContainer *> $null
  docker cp $dump "${dbContainer}:/tmp/seg1-postgres.dump" | Out-Null
  docker cp $authDump "${dbContainer}:/tmp/seg1-auth-data.dump" | Out-Null
  docker cp $storageMetadataDump "${dbContainer}:/tmp/seg1-storage-metadata.dump" | Out-Null
  docker exec $dbContainer psql -X -v ON_ERROR_STOP=1 -U supabase_admin -d postgres -c "DO `$`$ DECLARE r record; BEGIN FOR r IN SELECT evtname FROM pg_event_trigger WHERE evtenabled <> 'D' LOOP EXECUTE format('ALTER EVENT TRIGGER %I DISABLE', r.evtname); END LOOP; END `$`$;"
  if ($LASTEXITCODE -ne 0) { throw 'No se pudieron desactivar temporalmente los event triggers de la base desechable.' }
  docker exec $dbContainer psql -X -v ON_ERROR_STOP=1 -U postgres -d postgres -c 'CREATE EXTENSION IF NOT EXISTS btree_gist;'
  if ($LASTEXITCODE -ne 0) { throw 'No se pudo habilitar la extensión oficial btree_gist requerida por el esquema.' }
  docker exec $dbContainer psql -X -v ON_ERROR_STOP=1 -U postgres -d postgres -c "DO `$`$ BEGIN IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'priteca_attendance_writer') THEN CREATE ROLE priteca_attendance_writer NOLOGIN; END IF; IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'priteca_worker_writer') THEN CREATE ROLE priteca_worker_writer NOLOGIN; END IF; END `$`$;"
  if ($LASTEXITCODE -ne 0) { throw 'No se pudieron preparar los roles técnicos mínimos del esquema de aplicación.' }
  docker exec $dbContainer psql -X -v ON_ERROR_STOP=1 -U postgres -d postgres -c 'TRUNCATE auth.users CASCADE;'
  if ($LASTEXITCODE -ne 0) { throw 'No se pudo vaciar Auth en la base desechable antes de restaurar sus datos.' }
  $authRestoreList = Join-Path ([IO.Path]::GetTempPath()) ("priteca-seg1-auth-" + [guid]::NewGuid().ToString() + '.list')
  docker exec $dbContainer pg_restore -l /tmp/seg1-auth-data.dump |
    Where-Object { $_ -match 'TABLE DATA auth (users|identities) ' } |
    Set-Content -LiteralPath $authRestoreList -Encoding ASCII
  docker cp $authRestoreList "${dbContainer}:/tmp/seg1-auth.list" | Out-Null
  docker exec $dbContainer pg_restore --exit-on-error --no-owner --no-privileges -L /tmp/seg1-auth.list -U postgres -d postgres /tmp/seg1-auth-data.dump
  Remove-Item -LiteralPath $authRestoreList -Force -ErrorAction SilentlyContinue
  if ($LASTEXITCODE -ne 0) { throw 'La restauración de datos Auth falló.' }
  $restoreList = Join-Path ([IO.Path]::GetTempPath()) ("priteca-seg1-restore-" + [guid]::NewGuid().ToString() + '.list')
  docker exec $dbContainer pg_restore -l /tmp/seg1-postgres.dump |
    Where-Object { $_ -notmatch 'SCHEMA.*public' } |
    Set-Content -LiteralPath $restoreList -Encoding ASCII
  docker cp $restoreList "${dbContainer}:/tmp/seg1-restore.list" | Out-Null
  docker exec $dbContainer pg_restore --exit-on-error --no-owner --no-privileges --no-comments -L /tmp/seg1-restore.list -U postgres -d postgres /tmp/seg1-postgres.dump
  Remove-Item -LiteralPath $restoreList -Force -ErrorAction SilentlyContinue
  if ($LASTEXITCODE -ne 0) { throw 'pg_restore falló en la base temporal.' }
  docker exec $dbContainer psql -X -v ON_ERROR_STOP=1 -U supabase_admin -d postgres -c "DO `$`$ DECLARE r record; BEGIN FOR r IN SELECT evtname FROM pg_event_trigger WHERE evtenabled = 'D' LOOP EXECUTE format('ALTER EVENT TRIGGER %I ENABLE', r.evtname); END LOOP; END `$`$;"
  if ($LASTEXITCODE -ne 0) { throw 'No se pudieron reactivar los event triggers de la base desechable.' }
  docker exec $dbContainer psql -X -v ON_ERROR_STOP=1 -U supabase_admin -d postgres -c "ALTER ROLE supabase_storage_admin PASSWORD 'seg1-restore-password-fictitious';"
  if ($LASTEXITCODE -ne 0) { throw 'No se pudo preparar la credencial efímera de Storage.' }
  docker run -d --name $storageContainer --network $restoreNetwork -e ANON_KEY=seg1-anon-key -e SERVICE_KEY=seg1-service-key -e POSTGREST_URL=http://rest:3000 -e AUTH_JWT_SECRET=seg1-restore-jwt-secret-fictitious -e DATABASE_URL='postgres://supabase_storage_admin:seg1-restore-password-fictitious@db:5432/postgres' -e STORAGE_PUBLIC_URL=http://storage:5000 -e REQUEST_ALLOW_X_FORWARDED_PATH=true -e FILE_SIZE_LIMIT=52428800 -e STORAGE_BACKEND=file -e GLOBAL_S3_BUCKET=$storageGlobalBucket -e FILE_STORAGE_BACKEND_PATH=/var/lib/storage -e TENANT_ID=$storageTenantId -e REGION=$storageTenantId -e STORAGE_FILE_ETAG_ALGORITHM=md5 -v "${storageVolume}:/var/lib/storage" $storageImage | Out-Null
  $storageReady = $false
  for ($i = 0; $i -lt 45; $i++) {
    $storageTable = docker exec $dbContainer psql -X -At -U postgres -d postgres -c "select 1 from information_schema.tables where table_schema='storage' and table_name='objects';"
    if ($LASTEXITCODE -eq 0 -and $null -ne $storageTable -and $storageTable.Trim() -eq '1') { $storageReady = $true; break }
    Start-Sleep -Seconds 2
  }
  if (-not $storageReady) { docker logs --tail 40 $storageContainer; throw 'Storage no completó sus migraciones oficiales en la base temporal.' }
  docker rm -f $storageContainer *> $null
  docker exec $dbContainer psql -X -v ON_ERROR_STOP=1 -U postgres -d postgres -c 'TRUNCATE storage.objects, storage.buckets CASCADE;'
  if ($LASTEXITCODE -ne 0) { throw 'No se pudo preparar Storage en la base desechable.' }
  docker exec $dbContainer pg_restore --exit-on-error --data-only --no-owner --no-privileges -U postgres -d postgres /tmp/seg1-storage-metadata.dump
  if ($LASTEXITCODE -ne 0) { throw 'La restauración de metadatos Storage falló.' }
  $query = "select to_regclass('public.workers'), to_regclass('public.work_sessions'), to_regclass('public.worker_documents'), to_regclass('public.monthly_control_drafts'), (select count(*) from public.workers), (select count(*) from public.work_sessions), (select count(*) from public.worker_documents), (select count(*) from public.monthly_control_drafts), (select count(*) from auth.users), (select count(*) from public.workers w where w.user_id is not null and exists(select 1 from auth.users u where u.id=w.user_id)), (select count(*) from storage.objects);"
  $check = docker exec $dbContainer psql -X -At -U postgres -d postgres -c $query
  if ($LASTEXITCODE -ne 0 -or $check -notmatch 'workers\|work_sessions\|worker_documents\|monthly_control_drafts') { throw 'La comprobación de tablas/relaciones falló.' }
  docker run --rm --network none -v "${storageVolume}:/restore" -v "${backup}:/backup:ro" $dbImage sh -c 'tar -C /restore -xf /backup/storage.tar'
  if ($LASTEXITCODE -ne 0) { throw 'La extracción temporal de Storage falló.' }
  $fileCount = docker run --rm --network none -v "${storageVolume}:/restore" $dbImage sh -c 'find /restore -type f | wc -l'
  if ($LASTEXITCODE -ne 0 -or $fileCount.Trim() -ne ([string]$manifest.storage_file_count)) { throw "El recuento de Storage no coincide: esperado $($manifest.storage_file_count), obtenido $($fileCount.Trim())." }
  Write-Output "SEG1_RESTORE_OK=db:$check storage_files:$($fileCount.Trim())"
}
finally {
  docker rm -f $authContainer *> $null
  docker rm -f $storageContainer *> $null
  docker rm -f $dbContainer *> $null
  docker network rm $restoreNetwork *> $null
  Write-Output "SEG1_RESTORE_VOLUMES=$dbVolume,$storageVolume"
}
