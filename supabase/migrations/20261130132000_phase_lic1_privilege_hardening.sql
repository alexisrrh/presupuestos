-- Corrección incremental: las escrituras de LIC-1 solo pasan por RPC autorizadas.
revoke all on public.tenders, public.tender_audit_log from public, anon, authenticated;
grant select on public.tenders, public.tender_audit_log to authenticated;
