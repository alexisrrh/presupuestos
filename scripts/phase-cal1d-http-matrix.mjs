const base = process.env.PRITECA_E2E_BASE ?? 'http://kong:8000';
const key = process.env.PRITECA_E2E_ANON_KEY ?? 'e2e-anon-public-key';
const users = {
  owner: ['owner.e2e@example.test', 'E2e-Owner-Password-2026!'],
  admin: ['admin.e2e@example.test', 'E2e-Admin-Password-2026!'],
  employee: ['employee.e2e@example.test', 'E2e-Employee-Password-2026!'],
  external: ['owner-b.e2e@example.test', 'E2e-Owner-B-Password-2026!']
};
const typeId = 'ad100000-0000-0000-0000-000000000001';
const workerA = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2';
const workerBase = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1';
const workerB = 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbb1';
const orgA = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa';
const orgB = 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb';
const out = [];
async function token(pair) {
  const r = await fetch(`${base}/auth/v1/token?grant_type=password`, { method: 'POST', headers: { apikey: key, 'content-type': 'application/json' }, body: JSON.stringify({ email: pair[0], password: pair[1] }) });
  const b = await r.json().catch(() => ({}));
  return { status: r.status, token: b.access_token, error: b.error, code: b.error_code, message: b.msg ?? b.message };
}
async function call(path, method, jwt, body, extra = {}) {
  const headers = { apikey: key, 'content-type': 'application/json', ...extra };
  if (jwt) headers.authorization = `Bearer ${jwt}`;
  const r = await fetch(`${base}${path}`, { method, headers, body: body === undefined ? undefined : JSON.stringify(body) });
  const text = await r.text();
  let parsed; try { parsed = JSON.parse(text); } catch { parsed = text.slice(0, 200); }
  return { status: r.status, body: parsed };
}
function record(name, actual, expected) {
  const ok = expected(actual);
  out.push({ name, status: actual.status, pass: ok });
  if (!ok) throw new Error(`${name}: unexpected HTTP ${actual.status} ${JSON.stringify(actual.body).slice(0, 180)}`);
  return actual;
}
const sessions = {};
for (const [name, pair] of Object.entries(users)) {
  const t = await token(pair);
  if (t.status !== 200 || !t.token) throw new Error(`token ${name} failed: ${t.status} ${JSON.stringify(t)}`);
  sessions[name] = t.token;
}
const req = (worker, start, reason) => ({ p_worker_id: worker, p_absence_type_id: typeId, p_start_date: start, p_end_date: start, p_timezone: 'Europe/Madrid', p_reason: reason });
const ok2xx = r => r.status >= 200 && r.status < 300;
const denied = r => r.status === 401 || r.status === 403 || r.status === 406 || r.status >= 400;
record('owner creates own-org request', await call('/rest/v1/rpc/create_absence_request', 'POST', sessions.owner, req(workerBase, '2026-12-01', 'owner fixture')), ok2xx);
const own = record('employee creates own request', await call('/rest/v1/rpc/create_absence_request', 'POST', sessions.employee, req(workerA, '2026-12-02', 'employee fixture')), ok2xx);
const ownId = own.body.id;
record('employee cannot resolve own request', await call('/rest/v1/rpc/resolve_absence_request', 'POST', sessions.employee, { p_request_id: ownId, p_expected_revision: 1, p_decision: 'approved', p_reason: 'no self approval' }), denied);
record('owner resolves request', await call('/rest/v1/rpc/resolve_absence_request', 'POST', sessions.owner, { p_request_id: ownId, p_expected_revision: 1, p_decision: 'approved', p_reason: 'approved fixture' }), ok2xx);
record('duplicate resolution rejected', await call('/rest/v1/rpc/resolve_absence_request', 'POST', sessions.owner, { p_request_id: ownId, p_expected_revision: 1, p_decision: 'approved', p_reason: 'duplicate' }), denied);
record('employee cannot create foreign worker request', await call('/rest/v1/rpc/create_absence_request', 'POST', sessions.employee, req(workerBase, '2026-12-03', 'foreign')), denied);
record('other organization cannot create request', await call('/rest/v1/rpc/create_absence_request', 'POST', sessions.external, req(workerA, '2026-12-04', 'cross org')), denied);
record('admin without labor capability cannot create labor request', await call('/rest/v1/rpc/create_absence_request', 'POST', sessions.admin, req(workerBase, '2026-12-05', 'capability separation')), denied);
record('employee same-org read has no foreign rows', await call(`/rest/v1/absence_requests?worker_id=eq.${workerBase}&select=id`, 'GET', sessions.employee), r => ok2xx(r) && Array.isArray(r.body) && r.body.length === 0);
record('other organization read has no rows', await call(`/rest/v1/absence_requests?organization_id=eq.${orgA}&select=id`, 'GET', sessions.external), r => ok2xx(r) && Array.isArray(r.body) && r.body.length === 0);
record('direct update denied', await call(`/rest/v1/absence_requests?id=eq.${ownId}`, 'PATCH', sessions.owner, { status: 'approved' }, { Prefer: 'return=representation' }), denied);
record('anonymous RPC denied', await call('/rest/v1/rpc/create_absence_request', 'POST', null, req(workerA, '2026-12-06', 'anon')), denied);
record('invalid session denied', await call('/rest/v1/rpc/create_absence_request', 'POST', 'invalid.jwt', req(workerA, '2026-12-07', 'invalid')), denied);
const cancel = record('employee cancels own pending request', await call('/rest/v1/rpc/create_absence_request', 'POST', sessions.employee, req(workerA, '2026-12-08', 'cancel fixture')), ok2xx);
record('cancel operation succeeds', await call('/rest/v1/rpc/cancel_absence_request', 'POST', sessions.employee, { p_request_id: cancel.body.id, p_expected_revision: 1, p_reason: 'withdrawn' }), ok2xx);
const pending = record('owner creates concurrent request', await call('/rest/v1/rpc/create_absence_request', 'POST', sessions.owner, req(workerBase, '2026-12-09', 'concurrency fixture')), ok2xx);
const [c1, c2] = await Promise.all([
  call('/rest/v1/rpc/resolve_absence_request', 'POST', sessions.owner, { p_request_id: pending.body.id, p_expected_revision: 1, p_decision: 'approved', p_reason: 'first' }),
  call('/rest/v1/rpc/resolve_absence_request', 'POST', sessions.owner, { p_request_id: pending.body.id, p_expected_revision: 1, p_decision: 'rejected', p_reason: 'second' })
]);
const conflict = ok2xx(c1) ? c2 : c1;
if (!((ok2xx(c1) && denied(c2)) || (ok2xx(c2) && denied(c1)))) throw new Error(`concurrency unexpected: ${c1.status}/${c2.status}`);
const conflictDetails = typeof conflict.body?.details === 'string' ? (() => { try { return JSON.parse(conflict.body.details); } catch { return {}; } })() : (conflict.body?.details ?? {});
const conflictCode = conflict.body?.code ?? conflictDetails.code ?? null;
if (conflict.status !== 409 || (conflictCode !== '40001' && conflict.body?.code !== 'PT409')) throw new Error(`concurrency conflict not HTTP 409/PT409: ${JSON.stringify(conflict.body).slice(0,200)}`);
out.push({ name: 'concurrent resolution one commit one conflict', status: `${c1.status}/${c2.status}`, conflict_code: conflictCode, pass: true });
console.log(JSON.stringify({ pass: true, cases: out }, null, 2));
