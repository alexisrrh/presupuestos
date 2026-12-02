param([string]$Container = 'priteca-cal1d3-db')
$ErrorActionPreference = 'Stop'
$orgId = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa'
$workerId = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1'
$ownerId = '11111111-1111-1111-1111-111111111111'
$calendarId = 'c2c00000-0000-0000-0000-000000000001'
$root = Join-Path $env:TEMP "priteca-cal2c-$([DateTime]::UtcNow.ToString('yyyyMMddHHmmssfff'))"
New-Item -ItemType Directory -Path $root -Force | Out-Null

$setup = @"
begin;
delete from public.labor_alert_audit_log where worker_id = '$workerId';
delete from public.labor_alerts where worker_id = '$workerId';
delete from public.labor_calendar_assignments where calendar_id = '$calendarId';
delete from public.labor_calendar_rules where calendar_id = '$calendarId';
delete from public.labor_calendars where id = '$calendarId';
insert into public.labor_calendars(id, organization_id, name, timezone, territorial_scope, valid_from, created_by, updated_by)
values ('$calendarId','$orgId','CAL-2C concurrency','Europe/Madrid','company','2026-03-01','$ownerId','$ownerId');
insert into public.labor_calendar_rules(calendar_id, organization_id, weekday, sequence_no, is_working_day, start_local, end_local, created_by, updated_by)
select '$calendarId','$orgId',d,1,true,'09:00','17:00','$ownerId','$ownerId' from generate_series(1,3) d;
insert into public.labor_calendar_assignments(organization_id,worker_id,calendar_id,valid_from,created_by,updated_by)
values ('$orgId','$workerId','$calendarId','2026-03-01','$ownerId','$ownerId');
commit;
"@
$sessionA = @"
begin;
set local role authenticated;
select set_config('request.jwt.claim.sub','$ownerId',true);
select * from public.evaluate_labor_alerts_for_organization('$orgId','2026-03-02','2026-03-04');
select pg_sleep(2);
commit;
"@
$sessionB = @"
begin;
set local role authenticated;
select set_config('request.jwt.claim.sub','$ownerId',true);
select * from public.evaluate_labor_alerts_for_organization('$orgId','2026-03-02','2026-03-04');
commit;
"@
Set-Content (Join-Path $root 'setup.sql') $setup -NoNewline
Set-Content (Join-Path $root 'a.sql') $sessionA -NoNewline
Set-Content (Join-Path $root 'b.sql') $sessionB -NoNewline
Get-Content -Raw (Join-Path $root 'setup.sql') | docker exec -i $Container psql -X -v ON_ERROR_STOP=1 -U postgres -d postgres | Out-Null
$aOut = Join-Path $root 'a.out'; $bOut = Join-Path $root 'b.out'
docker cp (Join-Path $root 'a.sql') "$Container`:/tmp/cal2c-a.sql" | Out-Null
docker cp (Join-Path $root 'b.sql') "$Container`:/tmp/cal2c-b.sql" | Out-Null
$procA = Start-Process docker -ArgumentList @('exec','-i',$Container,'psql','-X','-v','ON_ERROR_STOP=1','-U','postgres','-d','postgres','-f','/tmp/cal2c-a.sql') -RedirectStandardOutput $aOut -RedirectStandardError ($aOut+'.err') -PassThru
Start-Sleep -Milliseconds 300
$procB = Start-Process docker -ArgumentList @('exec','-i',$Container,'psql','-X','-v','ON_ERROR_STOP=1','-U','postgres','-d','postgres','-f','/tmp/cal2c-b.sql') -RedirectStandardOutput $bOut -RedirectStandardError ($bOut+'.err') -PassThru
$procA.WaitForExit(); $procB.WaitForExit()
$aText = (Get-Content -Raw $aOut) + (Get-Content -Raw ($aOut+'.err'))
$bText = (Get-Content -Raw $bOut) + (Get-Content -Raw ($bOut+'.err'))
if ($aText -match 'ERROR' -or $aText -notmatch 'COMMIT') { throw "Sesión A inesperada: $aText" }
if ($bText -match 'ERROR' -or $bText -notmatch 'COMMIT') { throw "Sesión B inesperada: $bText" }
$final = docker exec $Container psql -X -At -U postgres -d postgres -c "select count(*) || '|' || (select count(*) from public.labor_alert_audit_log where worker_id='$workerId' and action='detected') from public.labor_alerts where worker_id='$workerId';"
if (($final -join ' ') -notmatch '^1\|1') { throw "Duplicado o auditoría inesperada: $final" }
Write-Output "phase_cal2c_controlled_evaluation_concurrency: OK (PID_A=$($procA.Id), PID_B=$($procB.Id))"
