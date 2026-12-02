$ErrorActionPreference = 'Stop'
$container = 'priteca-storage-baseline-db'
$draftId = 'c1100000-0000-0000-0000-000000000010'
$orgId = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa'
$workerId = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2'
$ownerId = '11111111-1111-1111-1111-111111111111'
$setup = @"
begin;
delete from public.monthly_control_audit_log where draft_id = '$draftId';
delete from public.monthly_control_adjustments where draft_id = '$draftId';
delete from public.monthly_control_drafts where id = '$draftId';
insert into public.monthly_control_drafts
 (id,organization_id,worker_id,period_start,period_end,status,revision,source_fingerprint,prepared_summary,created_by,updated_by)
values ('$draftId','$orgId','$workerId','2026-11-01','2026-11-30','draft',1,'concurrency-fingerprint','{}','$ownerId','$ownerId');
commit;
"@
$a = @"
begin;
set local role authenticated;
select set_config('request.jwt.claim.sub', '$ownerId', true);
select public.submit_monthly_control_for_review('$draftId'::uuid,1,'Sesión A');
select pg_sleep(3);
commit;
"@
$b = @"
begin;
set local role authenticated;
select set_config('request.jwt.claim.sub', '$ownerId', true);
select public.submit_monthly_control_for_review('$draftId'::uuid,1,'Sesión B');
commit;
"@
$root = Join-Path $env:TEMP "priteca-cm1-concurrency-$([DateTime]::UtcNow.ToString('yyyyMMddHHmmssfff'))"
New-Item -ItemType Directory -Path $root -Force | Out-Null
Set-Content (Join-Path $root 'setup.sql') $setup -NoNewline
Set-Content (Join-Path $root 'a.sql') $a -NoNewline
Set-Content (Join-Path $root 'b.sql') $b -NoNewline
Get-Content -Raw (Join-Path $root 'setup.sql') | docker exec -i $container psql -X -v ON_ERROR_STOP=1 -U postgres -d postgres | Out-Null
docker cp (Join-Path $root 'a.sql') "$container`:/tmp/cm1-a.sql" | Out-Null
docker cp (Join-Path $root 'b.sql') "$container`:/tmp/cm1-b.sql" | Out-Null
$aOut = Join-Path $root 'a.out'; $bOut = Join-Path $root 'b.out'
$procA = Start-Process docker -ArgumentList @('exec','-i',$container,'psql','-X','-v','ON_ERROR_STOP=1','-U','postgres','-d','postgres','-f','/tmp/cm1-a.sql') -RedirectStandardOutput $aOut -RedirectStandardError ($aOut+'.err') -PassThru
Start-Sleep -Milliseconds 400
$procB = Start-Process docker -ArgumentList @('exec','-i',$container,'psql','-X','-v','ON_ERROR_STOP=0','-U','postgres','-d','postgres','-f','/tmp/cm1-b.sql') -RedirectStandardOutput $bOut -RedirectStandardError ($bOut+'.err') -PassThru
$procA.WaitForExit(); $procB.WaitForExit()
$aText=(Get-Content -Raw $aOut)+(Get-Content -Raw ($aOut+'.err'))
$bText=(Get-Content -Raw $bOut)+(Get-Content -Raw ($bOut+'.err'))
if($aText -match 'ERROR' -or $aText -notmatch 'COMMIT'){throw "Sesión A inesperada: $aText"}
if($bText -notmatch '40001|desactualizado'){throw "Sesión B no recibió 40001: $bText"}
$final=docker exec $container psql -X -At -U postgres -d postgres -c "select status || '|' || revision || '|' || (select count(*) from public.monthly_control_audit_log where draft_id='$draftId' and action='submitted') from public.monthly_control_drafts where id='$draftId';"
if(($final -join ' ') -notmatch 'pending_review\|2\|1'){throw "Estado final inesperado: $final"}
Write-Output "phase_cm1_monthly_control_concurrency: OK (PID_A=$($procA.Id), PID_B=$($procB.Id), B=40001)"
