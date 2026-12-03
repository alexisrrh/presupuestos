param(
  [string]$OutputDirectory = ''
)

$ErrorActionPreference = 'Stop'
$dbContainer = 'priteca-storage-baseline-db'
$storageContainer = 'priteca-storage-baseline-storage'
$timestamp = Get-Date -Format 'yyyyMMdd-HHmmss'
if ([string]::IsNullOrWhiteSpace($OutputDirectory)) {
  $OutputDirectory = Join-Path (Join-Path (Get-Location) '.local/seg1-backups') $timestamp
}
$output = [IO.Path]::GetFullPath($OutputDirectory)
if (Test-Path -LiteralPath $output) { throw "La carpeta de backup ya existe: $output" }
New-Item -ItemType Directory -Path $output -Force | Out-Null

function Assert-Running([string]$name) {
  $state = docker inspect --format '{{.State.Status}}' $name 2>$null
  if ($LASTEXITCODE -ne 0 -or $state -ne 'running') { throw "El contenedor $name no está en ejecución." }
}

Assert-Running $dbContainer
Assert-Running $storageContainer

$dump = Join-Path $output 'postgres.dump'
$appDump = Join-Path $output 'postgres-app.dump'
$authDump = Join-Path $output 'auth-data.dump'
$storageMetadataDump = Join-Path $output 'storage-metadata.dump'
$tar = Join-Path $output 'storage.tar'
$dbTempDump = '/tmp/seg1-postgres.dump'
$dbTempAppDump = '/tmp/seg1-postgres-app.dump'
$dbTempAuthDump = '/tmp/seg1-auth-data.dump'
$dbTempStorageMetadataDump = '/tmp/seg1-storage-metadata.dump'
$storageTempTar = '/tmp/seg1-storage.tar'
docker exec $dbContainer rm -f $dbTempDump $dbTempAppDump $dbTempAuthDump $dbTempStorageMetadataDump | Out-Null
docker exec $dbContainer pg_dump -Fc --no-owner --no-privileges -U postgres -d postgres -f $dbTempDump
if ($LASTEXITCODE -ne 0) { throw 'pg_dump no produjo una copia válida.' }
docker exec $dbContainer pg_dump -Fc --no-owner --no-privileges --schema=public -U postgres -d postgres -f $dbTempAppDump
if ($LASTEXITCODE -ne 0) { throw 'pg_dump de aplicación no produjo una copia válida.' }
docker exec $dbContainer pg_dump -Fc --data-only --no-owner --no-privileges --schema=auth -U postgres -d postgres -f $dbTempAuthDump
if ($LASTEXITCODE -ne 0) { throw 'pg_dump de Auth no produjo una copia válida.' }
docker exec $dbContainer pg_dump -Fc --data-only --no-owner --no-privileges --schema=storage --table=storage.buckets --table=storage.objects -U postgres -d postgres -f $dbTempStorageMetadataDump
if ($LASTEXITCODE -ne 0) { throw 'pg_dump de metadatos Storage no produjo una copia válida.' }
docker cp "${dbContainer}:$dbTempDump" $dump | Out-Null
docker cp "${dbContainer}:$dbTempAppDump" $appDump | Out-Null
docker cp "${dbContainer}:$dbTempAuthDump" $authDump | Out-Null
docker cp "${dbContainer}:$dbTempStorageMetadataDump" $storageMetadataDump | Out-Null
docker exec $dbContainer rm -f $dbTempDump $dbTempAppDump $dbTempAuthDump $dbTempStorageMetadataDump | Out-Null
docker exec $storageContainer rm -f $storageTempTar | Out-Null
docker exec $storageContainer tar -C /var/lib/storage -cf $storageTempTar .
if ($LASTEXITCODE -ne 0) { throw 'La copia de Storage no pudo generarse.' }
docker cp "${storageContainer}:$storageTempTar" $tar | Out-Null
docker exec $storageContainer rm -f $storageTempTar | Out-Null
foreach ($path in @($dump, $appDump, $authDump, $storageMetadataDump, $tar)) { if (-not (Test-Path -LiteralPath $path) -or (Get-Item $path).Length -eq 0) { throw "La copia no produjo un archivo válido: $path" } }
$storageFileCount = (docker exec $storageContainer sh -c 'find /var/lib/storage -type f | wc -l').Trim()
if ($LASTEXITCODE -ne 0 -or $storageFileCount -notmatch '^\d+$') { throw 'No se pudo contar el contenido de Storage.' }

$dbFile = "${dbContainer}:/tmp/seg1-postgres.dump"
docker cp $appDump $dbFile | Out-Null
docker exec $dbContainer pg_restore -l /tmp/seg1-postgres.dump | Out-Null
$restoreListExit = $LASTEXITCODE
docker exec $dbContainer rm -f /tmp/seg1-postgres.dump | Out-Null
if ($restoreListExit -ne 0) { throw 'pg_restore -l rechazó el archivo de backup.' }
$authFile = "${dbContainer}:/tmp/seg1-auth-data.dump"
docker cp $authDump $authFile | Out-Null
docker exec $dbContainer pg_restore -l /tmp/seg1-auth-data.dump | Out-Null
$authListExit = $LASTEXITCODE
docker exec $dbContainer rm -f /tmp/seg1-auth-data.dump | Out-Null
if ($authListExit -ne 0) { throw 'pg_restore -l rechazó el archivo de Auth.' }

$files = @($dump, $appDump, $authDump, $storageMetadataDump, $tar) | ForEach-Object {
  $item = Get-Item -LiteralPath $_
  $hash = Get-FileHash -LiteralPath $_ -Algorithm SHA256
  [ordered]@{ name = $item.Name; bytes = $item.Length; sha256 = $hash.Hash }
}
$manifest = [ordered]@{
  format = 'priteca-seg1-local-backup-v1'
  created_at = (Get-Date).ToUniversalTime().ToString('o')
  source_database_container = $dbContainer
  source_storage_container = $storageContainer
  restore_scope = 'Auth users/identities data plus public application schema, Storage buckets/objects metadata, and separate Storage file archive; managed control-plane schema/bootstrap remains official'
  storage_file_count = [int64]$storageFileCount
  files = $files
}
$manifest | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath (Join-Path $output 'manifest.json') -Encoding UTF8
Write-Output "SEG1_BACKUP_OK=$output"
