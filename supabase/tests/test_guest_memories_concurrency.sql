-- pgTAP local: ocho sesiones independientes sobre la misma IP.
-- Los fixtures quedan visibles a las sesiones dblink del contenedor desechable.
insert into storage.objects (bucket_id, name)
select 'guest-memories-private', 'concurrent-' || n || '.jpg' from generate_series(1, 8) as n;

create function public.test_concurrent_submission(p_number integer)
returns text
language plpgsql
as $$
begin
  perform public.submit_guest_memory(
    'Concurrencia', 'concurrent-' || p_number || '.jpg', true, 'v1', '198.51.100.201'
  );
  return 'accepted';
exception when raise_exception then
  if sqlerrm <> 'rate limit exceeded' then
    raise;
  end if;
  return 'limited';
end;
$$;

create temporary table concurrency_results (outcome text);
create temporary table concurrency_sessions (worker integer primary key, pid integer not null);

select no_plan();

do $$
declare
  worker integer;
  connection text;
  backend_pid integer;
begin
  for worker in 1..8 loop
    connection := 'guest_worker_' || worker;
    perform dblink_connect(connection, format('dbname=%L user=%L', current_database(), current_user));
    perform dblink_exec(connection, 'set role service_role');
    select pid into backend_pid
      from dblink(connection, 'select pg_backend_pid()') as result(pid integer);
    insert into concurrency_sessions values (worker, backend_pid);
  end loop;
end;
$$;

select is((select count(distinct pid) from concurrency_sessions), 8::bigint, 'ocho backends independientes');
select dblink_exec('guest_worker_1', 'begin') as leader_tx \gset
select is(result.outcome, 'accepted', 'la primera sesión mantiene abierta la transacción de la cuota')
  from dblink('guest_worker_1', 'select public.test_concurrent_submission(1)') as result(outcome text);

do $$
declare
  worker integer;
begin
  for worker in 2..8 loop
    if dblink_send_query('guest_worker_' || worker,
      format('select public.test_concurrent_submission(%s)', worker)) <> 1 then
      raise exception 'could not dispatch worker %', worker;
    end if;
  end loop;
end;
$$;

-- Demuestra que las otras siete llamadas se solaparon antes del primer commit.
create function pg_temp.wait_for_workers()
returns bigint
language plpgsql
as $$
declare
  waiting bigint;
  deadline timestamptz := clock_timestamp() + interval '10 seconds';
begin
  loop
    perform pg_stat_clear_snapshot();
    select count(*) into waiting
    from pg_stat_activity a join concurrency_sessions s on s.pid = a.pid
    where s.worker > 1 and a.wait_event_type = 'Lock' and a.state = 'active';
    exit when waiting = 7 or clock_timestamp() >= deadline;
    perform pg_sleep(0.05);
  end loop;
  return waiting;
end;
$$;

select is(pg_temp.wait_for_workers(), 7::bigint, 'siete llamadas bloqueadas mientras la primera sigue abierta');
select dblink_exec('guest_worker_1', 'commit') as leader_tx \gset

insert into concurrency_results values ('accepted');
insert into concurrency_results
select result.outcome
from generate_series(2, 8) as worker
cross join lateral dblink_get_result('guest_worker_' || worker) as result(outcome text);

select is((select count(*) from concurrency_results where outcome = 'accepted'), 5::bigint,
  'cinco envíos aceptados con concurrencia real');
select is((select count(*) from concurrency_results where outcome = 'limited'), 3::bigint,
  'tres llamadas rechazadas por cuota');
select is((select count(*) from public.guest_memories where photo_path like 'concurrent-%'), 5::bigint,
  'exactamente cinco recuerdos persistidos');
select is((select cardinality(submitted_at) from private.submission_limits where client_ip = '198.51.100.201'),
  5, 'exactamente cinco registros en la ventana');

do $$
begin
  for worker in 1..8 loop
    perform dblink_disconnect('guest_worker_' || worker);
  end loop;
end;
$$;
drop function public.test_concurrent_submission(integer);

select * from finish();
