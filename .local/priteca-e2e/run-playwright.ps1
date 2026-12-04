param(
  [Parameter(ValueFromRemainingArguments = $true)]
  [string[]]$PlaywrightArgs,
  [ValidateSet('release', 'historical')]
  [string]$Environment = 'release'
)

$ErrorActionPreference = 'Stop'
$projectRoot = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$composeFile = Join-Path $PSScriptRoot 'compose.yaml'
$composeOverride = if ($Environment -eq 'release') { Join-Path $PSScriptRoot 'compose.release.yaml' } else { $null }
$dbContainer = if ($Environment -eq 'release') { 'priteca-release-db' } else { 'priteca-e2e-db' }
$dockerPath = 'C:\Users\alexi\AppData\Local\Programs\DockerDesktop\resources\bin\docker.exe'

if (-not (Test-Path -LiteralPath $dockerPath)) { throw "Docker no encontrado: $dockerPath" }
if (-not (Test-Path -LiteralPath $composeFile)) { throw "Compose no encontrado: $composeFile" }
if ($composeOverride -and -not (Test-Path -LiteralPath $composeOverride)) { throw "Compose release no encontrado: $composeOverride" }

$composeArgs = @('-f', $composeFile)
if ($composeOverride) { $composeArgs += @('-f', $composeOverride) }
$composeArgs += @('--project-directory', $PSScriptRoot)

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
  Get-Content -Raw -LiteralPath $seedFile | & $dockerPath exec -i $dbContainer psql -X -v ON_ERROR_STOP=1 -U postgres -d postgres
  $seedExitCode = $LASTEXITCODE
  if ($seedExitCode -ne 0) { throw "No se pudieron restablecer los fixtures E2E (código $seedExitCode)" }
}

$pritecaDockerArgs = @('compose') + $composeArgs + @('--profile', 'e2e', 'run', '--rm', '--no-deps', '--entrypoint', 'node')
if ($env:E2E_PREVIOUS_DAY -eq '1') { $pritecaDockerArgs += @('-e', 'E2E_PREVIOUS_DAY=1') }
$pritecaDockerArgs += @('e2e', '.local/priteca-e2e/run-playwright.mjs') + $PlaywrightArgs

try {
  & $dockerPath @pritecaDockerArgs
  $pritecaExitCode = $LASTEXITCODE
} catch {
  throw "No se pudo lanzar Docker: $($_.Exception.Message)"
}

exit $pritecaExitCode
