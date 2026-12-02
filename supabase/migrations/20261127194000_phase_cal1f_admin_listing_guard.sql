-- CAL-1F.1: keep administrative work-session listing separate from the
-- personal employee read projection. The underlying RLS still permits an
-- employee to read their own session through the personal RPCs.
create or replace function public.admin_list_work_sessions(
  p_worker_id uuid default null,
  p_from date default null,
  p_to date default null,
  p_status text default null,
  p_limit integer default 100
)
returns table (
  session_id uuid,
  organization_id uuid,
  worker_id uuid,
  employee_code text,
  first_name text,
  last_name text,
  clock_in_at timestamptz,
  clock_out_at timestamptz,
  status text,
  revision integer,
  created_at timestamptz,
  updated_at timestamptz
)
language sql stable security invoker
set search_path = public
as $$
  select s.id, s.organization_id, s.worker_id, w.employee_code, w.first_name,
         w.last_name, s.clock_in_at, s.clock_out_at, s.status, s.revision,
         s.created_at, s.updated_at
  from public.work_sessions s
  join public.workers w on w.id = s.worker_id
  where public.is_organization_admin(s.organization_id)
    and (p_worker_id is null or s.worker_id = p_worker_id)
    and (p_from is null or s.clock_in_at >= p_from::timestamptz)
    and (p_to is null or s.clock_in_at < (p_to + 1)::timestamptz)
    and (p_status is null or s.status = p_status)
  order by s.clock_in_at desc
  limit greatest(1, least(coalesce(p_limit, 100), 200));
$$;

revoke all on function public.admin_list_work_sessions(uuid, date, date, text, integer) from public, anon;
grant execute on function public.admin_list_work_sessions(uuid, date, date, text, integer) to authenticated;
