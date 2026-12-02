param([int]$Runs = 2)
$ErrorActionPreference = 'Stop'
$env:Path = 'C:\Users\alexi\AppData\Local\Programs\DockerDesktop\resources\bin;' + $env:Path

$compose = @(
  'compose', '--project-name', 'priteca-uxfinal',
  '--env-file', '.local/priteca-storage-baseline-official/docker/.env',
  '-f', '.local/priteca-storage-baseline-official/docker/docker-compose.yml',
  '-f', '.local/priteca-storage-baseline-official/docker/docker-compose.kong.yml',
  '-f', '.local/priteca-storage-baseline-official/docker/compose.baseline.pinned.yaml',
  '-f', '.local/priteca-storage-baseline-official/docker/compose.priteca-e2e.yaml',
  '-f', '.local/priteca-storage-baseline-official/docker/compose.release-integral.override.yaml',
  '-f', '.local/priteca-storage-baseline-official/docker/compose.uxfinal.override.yaml'
)
$seeds = @(
  '.local/priteca-e2e/seed-fixtures.sql',
  '.local/priteca-storage-baseline-official/seed-integrated-e2e.sql',
  'tests/e2e/fixtures/phase-integrated-official-seed.sql',
  'tests/e2e/fixtures/phase-cm3-salary-seed.sql',
  'tests/e2e/fixtures/phase-cal2b-alert-seed.sql'
)

for ($run = 1; $run -le $Runs; $run++) {
  & docker.exe @compose restart functions | Out-Null
  if ($LASTEXITCODE -ne 0) { throw "No se pudo reiniciar Edge en el ciclo $run." }
  foreach ($seedPath in $seeds) {
    Get-Content -Raw -LiteralPath $seedPath | & docker.exe @compose exec -T db psql -X -v ON_ERROR_STOP=1 -U postgres -d postgres | Out-Null
    if ($LASTEXITCODE -ne 0) { throw "Seed fallido: $seedPath (ciclo $run)." }
  }
  & docker.exe @compose exec -T db psql -X -v ON_ERROR_STOP=1 -U postgres -d postgres -c "NOTIFY pgrst, 'reload schema';" | Out-Null
  if ($LASTEXITCODE -ne 0) { throw "No se pudo recargar PostgREST (ciclo $run)." }
  & docker.exe @compose run --rm --no-deps --entrypoint node priteca-e2e /work/.local/priteca-e2e/run-playwright.mjs
  if ($LASTEXITCODE -ne 0) { throw "Playwright falló en el ciclo $run." }
  Write-Host "Ciclo ${run}: Playwright PASS"
}
