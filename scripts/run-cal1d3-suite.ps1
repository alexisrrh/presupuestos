param([int]$Runs = 2)
$ErrorActionPreference = 'Stop'
$compose = @(
  'compose','--project-name','priteca-cal1d3',
  '--env-file','.local/priteca-storage-baseline-official/docker/.env',
  '-f','.local/priteca-storage-baseline-official/docker/docker-compose.yml',
  '-f','.local/priteca-storage-baseline-official/docker/docker-compose.kong.yml',
  '-f','.local/priteca-storage-baseline-official/docker/compose.baseline.override.yaml',
  '-f','.local/priteca-storage-baseline-official/docker/compose.baseline.pinned.yaml',
  '-f','.local/priteca-storage-baseline-official/docker/compose.priteca-e2e.yaml',
  '-f','.local/priteca-storage-baseline-official/docker/compose.cal1d-clean.override.yaml',
  '-f','.local/priteca-storage-baseline-official/docker/compose.cal1d3-clean.override.yaml'
)
$specs = @(
  'tests/e2e/monthly-control.e2e.spec.js',
  'tests/e2e/monthly-control-cm3.e2e.spec.js',
  'tests/e2e/monthly-control-cm4.e2e.spec.js',
  'tests/e2e/labor-alerts.e2e.spec.js',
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
    foreach ($fixture in @('.local/priteca-e2e/seed-fixtures.sql', '.local/priteca-storage-baseline-official/seed-integrated-e2e.sql', 'tests/e2e/fixtures/phase-cm3-salary-seed.sql', 'tests/e2e/fixtures/phase-cal1d3-period.sql', 'tests/e2e/fixtures/phase-cal2b-alert-seed.sql')) {
      Get-Content -Raw -LiteralPath $fixture | & docker.exe @compose exec -T db psql -X -v ON_ERROR_STOP=1 -U postgres -d postgres
      $fixtureExit = $LASTEXITCODE
      if ($fixtureExit -ne 0) { throw "fixture failed: run=$run spec=$spec fixture=$fixture exit=$fixtureExit" }
    }
    & docker.exe @compose run --rm --no-deps priteca-e2e ./node_modules/.bin/playwright test $spec
    $testExit = $LASTEXITCODE
    $results += [pscustomobject]@{ Run = $run; Spec = $spec; ExitCode = $testExit }
    if ($testExit -ne 0) { throw "Playwright failed: run=$run spec=$spec exit=$testExit" }
  }
}
$results | Format-Table -AutoSize
if (($results | Where-Object ExitCode -ne 0).Count -eq 0) { exit 0 }
exit 1
