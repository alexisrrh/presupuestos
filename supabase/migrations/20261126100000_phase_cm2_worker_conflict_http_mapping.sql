-- PostgREST 14 retries custom SQLSTATE 40001 RPC failures indefinitely.
-- Keep the private implementation's 40001 contract for SQL callers, but map
-- the public HTTP boundary to a finite 409 response.
create or replace function public.update_worker_with_revision(
  p_worker_id uuid,
  p_expected_revision integer,
  p_changes jsonb
)
returns public.workers
language plpgsql
security invoker
set search_path = public, priteca_private
as $$
begin
  return (
    select priteca_private.update_worker_with_revision_impl(
      p_worker_id, p_expected_revision, p_changes
    )
  );
exception
  when sqlstate '40001' then
    -- PostgREST sets request.path to the RPC path (without the /rest/v1
    -- prefix), while direct SQL callers leave it unset.
    if current_setting('request.path', true) is not null then
      raise sqlstate 'PT409'
        using message = 'La ficha ha cambiado. Actualiza los datos antes de guardar.',
              detail = '{"code":"40001"}';
    end if;
    raise;
end;
$$;
