param([int]$Runs = 2)
$ErrorActionPreference = 'Stop'
$env:Path = 'C:\Users\alexi\AppData\Local\Programs\DockerDesktop\resources\bin;' + $env:Path
$compose = @(
  'compose','--project-name','priteca-cal1a-complete',
  '-f','.local/priteca-e2e/compose.yaml',
  '-f','.local/priteca-e2e/compose.cal1a-complete.yaml'
)
$specs = @(
  'tests/e2e/monthly-control.e2e.spec.js',
  'tests/e2e/phase2g-experience.e2e.spec.js',
  'tests/e2e/phase2h-ux.e2e.spec.js',
  'tests/e2e/phase3a2-documents.e2e.spec.js',
  'tests/e2e/time-correction-requests.e2e.spec.js',
  'tests/e2e/work-reports.e2e.spec.js',
  'tests/e2e/worker-access.e2e.spec.js',
  'tests/e2e/workers.e2e.spec.js'
)
$results = @()
for ($run = 1; $run -le $Runs; $run++) {
  foreach ($spec in $specs) {
    $seed = Get-Content -Raw -LiteralPath '.local/priteca-e2e/seed-fixtures.sql'
    $seed | & docker.exe @compose exec -T db psql -X -v ON_ERROR_STOP=1 -U supabase_admin -d postgres
    $seedExit = $LASTEXITCODE
    if ($seedExit -ne 0) { throw "seed-fixtures failed: run=$run spec=$spec exit=$seedExit" }
    $integrated = Get-Content -Raw -LiteralPath 'tests/e2e/fixtures/phase-integrated-official-seed.sql'
    $integrated | & docker.exe @compose exec -T db psql -X -v ON_ERROR_STOP=1 -U supabase_admin -d postgres
    $integratedExit = $LASTEXITCODE
    if ($integratedExit -ne 0) { throw "integrated seed failed: run=$run spec=$spec exit=$integratedExit" }
    & docker.exe @compose run --rm --no-deps playwright node .local/priteca-e2e/run-playwright.mjs $spec
    $testExit = $LASTEXITCODE
    $results += [pscustomobject]@{ Run = $run; Spec = $spec; ExitCode = $testExit }
    if ($testExit -ne 0) { throw "Playwright failed: run=$run spec=$spec exit=$testExit" }
  }
}
$results | Format-Table -AutoSize
if ($results.ExitCode -contains 0 -and ($results | Where-Object ExitCode -ne 0).Count -eq 0) { exit 0 }
exit 1
