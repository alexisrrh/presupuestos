param(
  [Parameter(ValueFromRemainingArguments = $true)]
  [string[]]$PlaywrightArgs,
  [ValidateSet('release', 'uxfinal', 'historical')]
  [string]$Environment = 'release'
)

$ErrorActionPreference = 'Stop'
$projectRoot = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$composeFile = Join-Path $PSScriptRoot 'compose.yaml'
$composeOverride = $null
$composeExtra = $null
$composeProjectDirectory = $PSScriptRoot
$composeEnvFile = $null
$dbContainer = 'priteca-e2e-db'
$runnerService = 'e2e'
if ($Environment -eq 'release') {
  $composeOverride = Join-Path $PSScriptRoot 'compose.release.yaml'
  $dbContainer = 'priteca-release-db'
} elseif ($Environment -eq 'uxfinal') {
  $officialDocker = Join-Path $PSScriptRoot '..\priteca-storage-baseline-official\docker'
  $composeFile = Join-Path $officialDocker 'docker-compose.yml'
  $composeOverride = Join-Path $officialDocker 'compose.priteca-e2e.yaml'
  $composeExtra = Join-Path $PSScriptRoot 'compose.uxfinal-official.yaml'
  $composeProjectDirectory = $officialDocker
  $composeEnvFile = Join-Path $officialDocker '.env'
  $dbContainer = 'priteca-uxfinal-official-db'
  $runnerService = 'priteca-e2e'
}
$dockerPath = 'C:\Users\alexi\AppData\Local\Programs\DockerDesktop\resources\bin\docker.exe'

if (-not (Test-Path -LiteralPath $dockerPath)) { throw "Docker no encontrado: $dockerPath" }
if (-not (Test-Path -LiteralPath $composeFile)) { throw "Compose no encontrado: $composeFile" }
if ($composeOverride -and -not (Test-Path -LiteralPath $composeOverride)) { throw "Compose release no encontrado: $composeOverride" }
if ($composeExtra -and -not (Test-Path -LiteralPath $composeExtra)) { throw "Compose E2E oficial no encontrado: $composeExtra" }

$composeArgs = @()
if ($composeEnvFile) { $composeArgs += @('--env-file', $composeEnvFile) }
$composeArgs += @('-f', $composeFile)
if ($composeOverride) { $composeArgs += @('-f', $composeOverride) }
if ($composeExtra) { $composeArgs += @('-f', $composeExtra) }
$composeArgs += @('--project-directory', $composeProjectDirectory)

$schemaCheck = & $dockerPath exec $dbContainer psql -X -At -U postgres -d postgres -c "select to_regclass('public.monthly_control_audit_log');" 2>$null
if ($LASTEXITCODE -ne 0) {
  throw "No se puede consultar el esquema E2E '$Environment'. Comprueba que el contenedor $dbContainer esté iniciado."
}
if (($schemaCheck | Select-Object -First 1).Trim() -ne 'monthly_control_audit_log') {
  throw "Esquema E2E incompatible: falta public.monthly_control_audit_log en $dbContainer. No se sembraron fixtures."
}

# Every browser run starts from the same fictitious Auth/database fixtures.
# This is deliberately local-only and never touches offline, rebuild4 or a
# managed Supabase project. Set E2E_SKIP_FIXTURE_RESET=1 only for a focused
# debugging run that explicitly needs to preserve state.
if ($env:E2E_SKIP_FIXTURE_RESET -ne '1') {
  $seedFile = Join-Path $PSScriptRoot 'seed-fixtures.sql'
  if (-not (Test-Path -LiteralPath $seedFile)) { throw "Seed E2E no encontrado: $seedFile" }
  & $dockerPath cp $seedFile "${dbContainer}:/tmp/priteca-seed-fixtures.sql"
  if ($LASTEXITCODE -ne 0) { throw "No se pudo copiar el seed E2E al contenedor" }
  & $dockerPath exec $dbContainer psql -X -v ON_ERROR_STOP=1 -U postgres -d postgres -f /tmp/priteca-seed-fixtures.sql
  $seedExitCode = $LASTEXITCODE
  if ($seedExitCode -ne 0) { throw "No se pudieron restablecer los fixtures E2E (código $seedExitCode)" }
  $alertSeedFile = Join-Path $projectRoot 'tests\e2e\fixtures\phase-cal2b-alert-seed.sql'
  if (Test-Path -LiteralPath $alertSeedFile) {
    & $dockerPath cp $alertSeedFile "${dbContainer}:/tmp/priteca-alert-seed.sql"
    if ($LASTEXITCODE -ne 0) { throw "No se pudo copiar el seed de alertas al contenedor" }
    & $dockerPath exec $dbContainer psql -X -v ON_ERROR_STOP=1 -U postgres -d postgres -f /tmp/priteca-alert-seed.sql
    $alertSeedExitCode = $LASTEXITCODE
    if ($alertSeedExitCode -ne 0) { throw "No se pudieron preparar las alertas E2E (código $alertSeedExitCode)" }
  }
  $additionalSeeds = @(
    (Join-Path $projectRoot 'tests\e2e\fixtures\phase-integrated-official-seed.sql'),
    (Join-Path $projectRoot 'tests\e2e\fixtures\phase-cm3-salary-seed.sql'),
    (Join-Path $projectRoot 'tests\e2e\fixtures\phase-cal1d3-period.sql')
  )
  $seedIndex = 0
  foreach ($additionalSeed in $additionalSeeds) {
    if (-not (Test-Path -LiteralPath $additionalSeed)) { continue }
    $seedIndex++
    $containerSeed = "/tmp/priteca-extra-seed-$seedIndex.sql"
    & $dockerPath cp $additionalSeed "${dbContainer}:$containerSeed"
    if ($LASTEXITCODE -ne 0) { throw "No se pudo copiar un seed adicional al contenedor" }
    & $dockerPath exec $dbContainer psql -X -v ON_ERROR_STOP=1 -U postgres -d postgres -f $containerSeed
    if ($LASTEXITCODE -ne 0) { throw "No se pudo aplicar un seed adicional E2E (código $LASTEXITCODE)" }
  }
}

$pritecaDockerArgs = @('compose') + $composeArgs
if ($Environment -ne 'uxfinal') { $pritecaDockerArgs += @('--profile', 'e2e') }
$pritecaDockerArgs += @('run', '--rm', '--no-deps', '--entrypoint', 'node')
if ($env:E2E_PREVIOUS_DAY -eq '1') { $pritecaDockerArgs += @('-e', 'E2E_PREVIOUS_DAY=1') }
$pritecaDockerArgs += @($runnerService, '/work/.local/priteca-e2e/run-playwright.mjs') + $PlaywrightArgs

try {
  & $dockerPath @pritecaDockerArgs
  $pritecaExitCode = $LASTEXITCODE
} catch {
  throw "No se pudo lanzar Docker: $($_.Exception.Message)"
}

exit $pritecaExitCode
