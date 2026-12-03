param(
  [Parameter(Mandatory = $true)][string]$SourceVolume,
  [Parameter(Mandatory = $true)][string]$StorageContainer,
  [Parameter(Mandatory = $true)][string]$Network,
  [Parameter(Mandatory = $true)][string]$ApiKey,
  [string]$DbContainer,
  [switch]$PrepareEmptyStorage
)
$ErrorActionPreference = 'Stop'
$image = 'supabase/postgres@sha256:f371b5f3f2ac0a05703f33d6e6134515fb2498cab708fb948a0aeb7481467c00'
if ($SourceVolume -notmatch '^priteca-seg1-restore-storage-[A-Za-z0-9_.-]+$') { throw 'SourceVolume debe ser un volumen SEG-1 desechable explícito.' }
if ($StorageContainer -notmatch '^priteca-seg1f[0-9]+-storage$') { throw 'StorageContainer debe ser un servicio SEG-1F explícito.' }
if ($PrepareEmptyStorage) {
  if ([string]::IsNullOrWhiteSpace($DbContainer) -or $DbContainer -notmatch '^priteca-seg1f[0-9]+-db$') { throw 'DbContainer SEG-1F obligatorio al preparar Storage.' }
  docker exec $DbContainer psql -X -v ON_ERROR_STOP=1 -U postgres -d postgres -c 'TRUNCATE storage.objects, storage.buckets CASCADE;'
  if ($LASTEXITCODE -ne 0) { throw 'No se pudo limpiar Storage en el volumen desechable.' }
  docker run --rm --network none -v "${SourceVolume}:/target" $image sh -c 'find /target -mindepth 1 -maxdepth 1 -exec rm -rf {} +'
  if ($LASTEXITCODE -ne 0) { throw 'No se pudo limpiar el backend de archivos del volumen desechable.' }
}
$shell = @'
#!/bin/sh
set -eu
KEY=${SEG1_KEY:?missing SEG1_KEY}
API=${SEG1_API:?missing SEG1_API}
SRC=/src
for bucket in baseline-private company-assets labor-documents; do
  curl -fsS -X POST "$API/bucket" -H "apikey: $KEY" -H "Authorization: Bearer $KEY" -H 'Content-Type: application/json' --data "{\"id\":\"$bucket\",\"name\":\"$bucket\",\"public\":false}" >/dev/null || true
done
find "$SRC" -type f -print | while IFS= read -r file; do
  rel=${file#"$SRC/"}; bucket=${rel%%/*}; rest=${rel#*/}; name=${rest%/*}
  curl -fsS -X POST "$API/object/$bucket/$name" -H "apikey: $KEY" -H "Authorization: Bearer $KEY" -H 'x-upsert: false' --data-binary "@$file" >/dev/null
  echo "IMPORTED $bucket/$name"
done
echo SEG1F_IMPORT_OK
'@
$temp = Join-Path ([IO.Path]::GetTempPath()) ('priteca-seg1f-import-' + [guid]::NewGuid().ToString() + '.sh')
Set-Content -LiteralPath $temp -Value $shell -Encoding ASCII
try {
  docker run --rm --network $Network -e "SEG1_KEY=$ApiKey" -e "SEG1_API=http://$StorageContainer`:5000" -v "${SourceVolume}:/src:ro" -v "${temp}:/tmp/import.sh:ro" $image sh /tmp/import.sh
  if ($LASTEXITCODE -ne 0) { throw 'La importación API de Storage terminó con error.' }
} finally { Remove-Item -LiteralPath $temp -Force -ErrorAction SilentlyContinue }
