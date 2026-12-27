-- pgTAP local: permisos efectivos, envíos, moderación y RLS de Storage.
begin;
select no_plan();

insert into auth.users (id, email) values
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'admin@mbarete.test'),
  ('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb', 'guest@mbarete.test'),
  ('cccccccc-cccc-cccc-cccc-cccccccccccc', 'inactive@mbarete.test'),
  ('eeeeeeee-eeee-eeee-eeee-eeeeeeeeeeee', 'second@mbarete.test');
insert into public.admin_users (id, user_id, is_active) values
  ('dddddddd-dddd-dddd-dddd-dddddddddddd', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', true),
  ('cccccccc-cccc-cccc-cccc-cccccccccccc', 'cccccccc-cccc-cccc-cccc-cccccccccccc', false),
  ('eeeeeeee-eeee-eeee-eeee-eeeeeeeeeeee', 'eeeeeeee-eeee-eeee-eeee-eeeeeeeeeeee', true);

insert into storage.buckets (id, name, public) values ('other-bucket', 'other-bucket', false);
insert into storage.objects (bucket_id, name) values
  ('other-bucket', 'other.jpg'), ('other-bucket', 'wrong-bucket.jpg'),
  ('guest-memories-private', 'approved.jpg'), ('guest-memories-private', 'pending.jpg'),
  ('guest-memories-private', 'reject.jpg'), ('guest-memories-private', 'unlinked.jpg');
insert into storage.objects (bucket_id, name)
select 'guest-memories-private', 'upload-' || n || '.jpg' from generate_series(1, 10) as n;

insert into public.guest_memories (id, guest_name, locality, dedication, photo_path, consent_given,
  consent_given_at, consent_version, status, published_at) values
  ('00000000-0000-0000-0000-000000000001', 'Ana', null, null, 'approved.jpg', true, now(), 'v1', 'approved', now()),
  ('00000000-0000-0000-0000-000000000002', 'Luis', 'Posadas', 'Gracias', 'pending.jpg', true, now(), 'v1', 'pending', null),
  ('00000000-0000-0000-0000-000000000003', 'María', null, null, 'reject.jpg', true, now(), 'v1', 'pending', null),
  ('00000000-0000-0000-0000-000000000004', 'Sin foto', null, null, 'missing.jpg', true, now(), 'v1', 'pending', null);

-- Simula una política permisiva preexistente que no debe anular los guards.
create policy test_permissive_objects on storage.objects for all to anon, authenticated
  using (true) with check (true);
create policy test_permissive_buckets on storage.buckets for all to anon, authenticated
  using (true) with check (true);

select has_table('public', 'admin_users', 'existe admin_users');
select has_table('public', 'guest_memories', 'existe guest_memories');
select has_table('private', 'submission_limits', 'existe la tabla de cuota');
select has_table('private', 'guest_memory_moderation_history', 'existe el historial privado');
select has_view('public', 'approved_guest_memories', 'existe la vista pública');
select has_trigger('public', 'admin_users', 'admin_users_block_client', 'existe el trigger anti autoasignación');
select ok((select bool_and(relrowsecurity) from pg_class where oid in (
  'public.admin_users'::regclass, 'public.guest_memories'::regclass,
  'private.submission_limits'::regclass, 'private.guest_memory_moderation_history'::regclass
)), 'RLS activo en las cuatro tablas de la aplicación');
select columns_are('public', 'approved_guest_memories',
  array['id', 'guest_name', 'locality', 'dedication', 'photo_path', 'created_at', 'published_at']);
select is((select public from storage.buckets where id = 'guest-memories-private'), false, 'bucket privado');
select is((select file_size_limit from storage.buckets where id = 'guest-memories-private'), 5242880::bigint, 'límite 5 MiB');
select is((select allowed_mime_types from storage.buckets where id = 'guest-memories-private'),
  array['image/jpeg', 'image/png', 'image/webp'], 'formatos admitidos');
select ok(not exists (
  select 1 from pg_proc p cross join lateral aclexplode(p.proacl) a
  where p.oid = 'public.submit_guest_memory(text,text,boolean,text,inet,text,text)'::regprocedure
    and a.grantee = 0 and a.privilege_type = 'EXECUTE'
), 'PUBLIC sin EXECUTE en envío');
select ok(not has_function_privilege('authenticator',
  'public.submit_guest_memory(text,text,boolean,text,inet,text,text)', 'EXECUTE'), 'authenticator sin EXECUTE en envío');
select ok(has_function_privilege('service_role',
  'public.submit_guest_memory(text,text,boolean,text,inet,text,text)', 'EXECUTE'), 'service_role con EXECUTE en envío');
select ok(not has_table_privilege('authenticated', 'public.guest_memories', 'UPDATE, DELETE, INSERT, TRUNCATE'),
  'authenticated sin privilegios directos de escritura');
select ok(not has_table_privilege('anon', 'public.guest_memories', 'SELECT, INSERT, UPDATE, DELETE, TRUNCATE'),
  'anon sin privilegios de tabla');
select ok(not has_table_privilege('service_role', 'public.guest_memories', 'INSERT, UPDATE, DELETE, TRUNCATE'),
  'service_role tampoco altera recuerdos por tabla');
select ok(not has_table_privilege('service_role', 'private.guest_memory_moderation_history', 'SELECT, UPDATE, DELETE'),
  'historial sin acceso para service_role');
select ok(not has_schema_privilege('authenticated', 'private', 'USAGE'), 'esquema privado sin USAGE para authenticated');

set local role anon;
select throws_ok($$select public.submit_guest_memory('X', 'upload-1.jpg', true, 'v1', '198.51.100.1')$$,
  '42501', null, 'anon no puede invocar envío');
select throws_ok($$select public.moderate_guest_memory(null, 'approved')$$, '42501', null, 'anon no puede moderar');
select throws_ok($$select * from public.guest_memories$$, '42501', null, 'anon no lee la tabla');
select results_eq($$select photo_path from public.approved_guest_memories$$,
  $$values ('approved.jpg'::text)$$, 'anon solo ve recuerdos aprobados');
select results_eq($$select name from storage.objects where bucket_id = 'guest-memories-private'$$,
  $$values ('approved.jpg'::text)$$, 'anon solo ve fotos aprobadas, aun con policy permisiva');
select throws_ok($$insert into storage.objects (bucket_id, name) values ('guest-memories-private', 'new.jpg')$$,
  '42501', null, 'anon no sube fotos al álbum');
select lives_ok($$insert into storage.objects (bucket_id, name) values ('other-bucket', 'new.jpg')$$,
  'el guard permite subir a otro bucket con su propia policy');
select is((select count(*) from storage.objects where bucket_id = 'other-bucket'), 3::bigint, 'el guard no afecta lecturas ajenas');
select throws_ok($$update storage.objects set bucket_id = 'guest-memories-private' where name = 'other.jpg'$$,
  '42501', null, 'no se puede mover un objeto desde otro bucket al del álbum');
reset role;

set local role service_role;
select throws_ok($$select public.submit_guest_memory('X', 'upload-1.jpg', p_consent_version => 'v1', p_client_ip => '198.51.100.1')$$,
  '42883', null, 'consentimiento omitido');
select throws_ok($$select public.submit_guest_memory('X', 'upload-1.jpg', null, 'v1', '198.51.100.1')$$,
  '22023', 'explicit consent is required', 'consentimiento nulo');
select throws_ok($$select public.submit_guest_memory('X', 'upload-1.jpg', false, 'v1', '198.51.100.1')$$,
  '22023', 'explicit consent is required', 'consentimiento falso');
select throws_ok($$select public.submit_guest_memory('X', 'upload-1.jpg', true, null, '198.51.100.1')$$,
  '22023', 'current consent version is required', 'versión ausente');
select throws_ok($$select public.submit_guest_memory('X', 'upload-1.jpg', true, '', '198.51.100.1')$$,
  '22023', 'current consent version is required', 'versión vacía');
select throws_ok($$select public.submit_guest_memory('X', 'upload-1.jpg', true, 'v0', '198.51.100.1')$$,
  '22023', 'current consent version is required', 'versión no vigente');
select throws_ok($$select public.submit_guest_memory('X', 'upload-1.jpg', true, 'v1')$$,
  '42883', null, 'IP omitida');
select throws_ok($$select public.submit_guest_memory('X', 'upload-1.jpg', true, 'v1', null)$$,
  '22023', 'a single client IP is required', 'IP nula');
select throws_ok($$select public.submit_guest_memory('X', 'upload-1.jpg', true, 'v1', 'invalid')$$,
  '22P02', null, 'IP inválida');
select throws_ok($$select public.submit_guest_memory('X', 'upload-1.jpg', true, 'v1', '198.51.100.1/24')$$,
  '22023', 'a single client IP is required', 'red IPv4 rechazada');
select throws_ok($$select public.submit_guest_memory('X', 'upload-1.jpg', true, 'v1', '2001:db8::/64')$$,
  '22023', 'a single client IP is required', 'red IPv6 rechazada');
select throws_ok($$select public.submit_guest_memory('X', 'missing.jpg', true, 'v1', '198.51.100.1')$$,
  '22023', 'photo does not exist in guest-memories-private', 'foto inexistente');
select throws_ok($$select public.submit_guest_memory('X', 'wrong-bucket.jpg', true, 'v1', '198.51.100.1')$$,
  '22023', 'photo does not exist in guest-memories-private', 'foto de otro bucket');
select throws_ok($$select public.submit_guest_memory('X', '../wrong.jpg', true, 'v1', '198.51.100.1')$$,
  '22023', 'invalid photo_path', 'ruta inválida');
select throws_ok($$select public.submit_guest_memory(' ', 'upload-1.jpg', true, 'v1', '198.51.100.1')$$,
  '22023', null, 'nombre vacío');
select throws_ok($$select public.submit_guest_memory('X', 'upload-1.jpg', true, 'v1', '198.51.100.1', repeat('a', 121))$$,
  '22023', null, 'localidad supera límite');
select throws_ok($$select public.submit_guest_memory('X', 'upload-1.jpg', true, 'v1', '198.51.100.1', null, repeat('a', 251))$$,
  '22023', null, 'dedicatoria supera límite');
select lives_ok($$select public.submit_guest_memory(' Uno ', 'upload-1.jpg', true, 'v1', '198.51.100.1', ' Posadas ', ' Gracias ')$$,
  'envío válido');
select ok((select status = 'pending' and guest_name = 'Uno' and locality = 'Posadas' and dedication = 'Gracias'
  and consent_given and consent_given_at is not null and consent_version = 'v1'
  and reviewed_by is null and published_at is null from public.guest_memories where photo_path = 'upload-1.jpg'),
  'envío conserva consentimiento y queda pendiente');
select throws_ok($$select public.submit_guest_memory('Dup', 'upload-1.jpg', true, 'v1', '198.51.100.1')$$,
  '23505', null, 'ruta duplicada');
select lives_ok($$select public.submit_guest_memory('Límite', 'upload-' || n || '.jpg', true, 'v1', '198.51.100.1')
  from generate_series(2, 5) as n$$, 'otros cuatro envíos válidos, la colisión no consumió cuota');
select throws_ok($$select public.submit_guest_memory('Sexto', 'upload-6.jpg', true, 'v1', '198.51.100.1')$$,
  'P0001', 'rate limit exceeded', 'sexto envío bloqueado');
select throws_ok($$select public.submit_guest_memory('Sexto mapeado', 'upload-6.jpg', true, 'v1', '::ffff:198.51.100.1')$$,
  'P0001', 'rate limit exceeded', 'IPv4 mapeada comparte cuota');
select lives_ok($$select public.submit_guest_memory('Otra IP', 'upload-7.jpg', true, 'v1', '2001:db8::1')$$,
  'IPv6 válida con cuota independiente');
select throws_ok($$select public.moderate_guest_memory(null, 'approved')$$, '42501', null, 'service_role no usa la RPC de admin');
reset role;
update private.submission_limits
set submitted_at[1] = clock_timestamp() - interval '61 minutes' where client_ip = '198.51.100.1';
set local role service_role;
select lives_ok($$select public.submit_guest_memory('Cuota liberada', 'upload-6.jpg', true, 'v1', '198.51.100.1')$$,
  'ventana móvil admite un envío al vencer el más antiguo');
select throws_ok($$select public.submit_guest_memory('Cuota completa', 'upload-8.jpg', true, 'v1', '198.51.100.1')$$,
  'P0001', 'rate limit exceeded', 'solo se libera una plaza');
reset role;

select set_config('request.jwt.claim.sub', 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb', true) as jwt \gset
set local role authenticated;
select throws_ok($$select public.submit_guest_memory('X', 'upload-9.jpg', true, 'v1', '198.51.100.9')$$,
  '42501', null, 'authenticated sin invocación de envío');
select throws_ok($$select public.moderate_guest_memory('00000000-0000-0000-0000-000000000002', 'approved')$$,
  '42501', 'active administrator required', 'huésped no modera');
select is((select count(*) from public.guest_memories), 0::bigint, 'huésped no lee la tabla');
select is((select count(*) from storage.objects where bucket_id = 'guest-memories-private'), 1::bigint,
  'huésped solo ve la foto aprobada');
select throws_ok($$insert into public.admin_users (user_id) values ('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb')$$,
  '42501', null, 'huésped no se autoasigna admin');
reset role;

select set_config('request.jwt.claim.sub', 'cccccccc-cccc-cccc-cccc-cccccccccccc', true) as jwt \gset
set local role authenticated;
select throws_ok($$select public.moderate_guest_memory('00000000-0000-0000-0000-000000000002', 'approved')$$,
  '42501', 'active administrator required', 'admin inactivo no modera');
select is((select count(*) from public.guest_memories), 0::bigint, 'admin inactivo no lee la tabla');
set local storage.operation = 'object.get_authenticated';
select is((select count(*) from storage.objects where name = 'pending.jpg'), 0::bigint,
  'admin inactivo no lee fotos pendientes');
reset role;

select set_config('request.jwt.claim.sub', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', true) as jwt \gset
set local role authenticated;
select throws_ok($$select public.submit_guest_memory('X', 'upload-9.jpg', true, 'v1', '198.51.100.9')$$,
  '42501', null, 'admin activo tampoco tiene EXECUTE para enviar');
select is((select count(*) from public.guest_memories where status = 'pending'), 10::bigint,
  'admin activo lee recuerdos pendientes');
select results_eq(
  $$select name from storage.objects where bucket_id = 'guest-memories-private' and name in
    ('approved.jpg', 'pending.jpg', 'reject.jpg', 'unlinked.jpg') order by name$$,
  $$values ('approved.jpg'::text), ('pending.jpg'::text), ('reject.jpg'::text)$$,
  'admin activo lee fotos aprobadas y pendientes vinculadas');
set local storage.operation = 'storage.object.sign';
select is((select count(*) from storage.objects where name = 'pending.jpg'), 0::bigint,
  'admin no puede firmar una foto pendiente');
set local storage.operation = 'storage.object.sign_many';
select is((select count(*) from storage.objects where name = 'pending.jpg'), 0::bigint,
  'firma por lotes tampoco obtiene fotos pendientes');
set local storage.operation = 'object.get_authenticated';
select is((select count(*) from public.approved_guest_memories), 1::bigint, 'vista pública filtra pendientes también para admin');
select throws_ok($$update public.guest_memories set guest_name = 'Otro', consent_version = 'v2'$$,
  '42501', null, 'admin no puede modificar originales ni consentimiento');
select throws_ok($$update public.guest_memories set status = 'approved', reviewed_at = now()$$,
  '42501', null, 'admin no puede cambiar estado ni sellos directamente');
select throws_ok($$delete from public.guest_memories$$, '42501', null, 'admin no borra recuerdos');
select throws_ok($$select * from private.guest_memory_moderation_history$$, '42501', null, 'historial privado para admin');
select throws_ok($$insert into private.guest_memory_moderation_history (memory_id) values (null)$$,
  '42501', null, 'admin no escribe el historial');
select throws_ok($$insert into storage.objects (bucket_id, name) values ('guest-memories-private', 'manual.jpg')$$,
  '42501', null, 'admin tampoco escribe en Storage');
create temporary table storage_denials (action text, affected bigint);
with changed as (update storage.objects set name = 'hacked.jpg' where name = 'pending.jpg' returning 1)
  insert into storage_denials select 'update photo', count(*) from changed;
with changed as (delete from storage.objects where name = 'pending.jpg' returning 1)
  insert into storage_denials select 'delete photo', count(*) from changed;
with changed as (update storage.buckets set public = true where id = 'guest-memories-private' returning 1)
  insert into storage_denials select 'publish bucket', count(*) from changed;
with changed as (delete from storage.buckets where id = 'guest-memories-private' returning 1)
  insert into storage_denials select 'delete bucket', count(*) from changed;
select is((select sum(affected) from storage_denials), 0::numeric, 'no se modifica ni borra foto ni bucket');
select throws_ok($$select public.moderate_guest_memory('00000000-0000-0000-0000-000000000002', 'withdrawn')$$,
  '22023', 'invalid moderation transition', 'pendiente no pasa directo a retirado');
select throws_ok($$select public.moderate_guest_memory('00000000-0000-0000-0000-000000000002', null)$$,
  '22023', 'invalid moderation transition', 'estado nulo rechazado');
select throws_ok($$select public.moderate_guest_memory(gen_random_uuid(), 'approved')$$,
  'P0002', 'guest memory not found', 'recuerdo inexistente');
select throws_ok($$select public.moderate_guest_memory('00000000-0000-0000-0000-000000000004', 'approved')$$,
  '22023', 'photo does not exist in guest-memories-private', 'no se publica un recuerdo sin objeto');
select lives_ok($$select public.moderate_guest_memory('00000000-0000-0000-0000-000000000002', 'approved')$$,
  'admin activo aprueba un recuerdo pendiente');
select throws_ok($$select public.moderate_guest_memory('00000000-0000-0000-0000-000000000002', 'approved')$$,
  '22023', 'invalid moderation transition', 'aprobar repetidamente es inválido');
select lives_ok($$select public.moderate_guest_memory('00000000-0000-0000-0000-000000000003', 'rejected')$$,
  'admin activo rechaza un recuerdo pendiente');
select throws_ok($$select public.moderate_guest_memory('00000000-0000-0000-0000-000000000003', 'approved')$$,
  '22023', 'invalid moderation transition', 'rechazado es terminal');
select is((select count(*) from storage.objects where name = 'reject.jpg'), 0::bigint, 'foto rechazada fuera de la lectura de admin');
reset role;

set local role anon;
select is((select count(*) from public.approved_guest_memories), 2::bigint, 'el recuerdo aprobado aparece en la vista');
select is((select count(*) from storage.objects where name = 'pending.jpg'), 1::bigint, 'la foto aprobada se vuelve legible');
set local storage.operation = 'storage.object.sign';
select is((select count(*) from storage.objects where name = 'pending.jpg'), 1::bigint,
  'la foto aprobada es visible también para la operación de firma');
reset role;
select set_config('request.jwt.claim.sub', 'eeeeeeee-eeee-eeee-eeee-eeeeeeeeeeee', true) as jwt \gset
set local role authenticated;
select lives_ok($$select public.moderate_guest_memory('00000000-0000-0000-0000-000000000002', 'withdrawn')$$,
  'otro admin activo retira el recuerdo aprobado');
select throws_ok($$select public.moderate_guest_memory('00000000-0000-0000-0000-000000000002', 'approved')$$,
  '22023', 'invalid moderation transition', 'retirado es terminal');
select is((select count(*) from storage.objects where name = 'pending.jpg'), 0::bigint, 'el admin tampoco puede leer la foto retirada');
reset role;

set local role anon;
select is((select count(*) from public.approved_guest_memories where photo_path = 'pending.jpg'), 0::bigint,
  'recuerdo retirado deja de estar en la vista pública');
set local storage.operation = 'object.get_authenticated';
select is((select count(*) from storage.objects where name = 'pending.jpg'), 0::bigint,
  'objeto retirado no es seleccionable para descarga anónima');
set local storage.operation = 'storage.object.sign';
select is((select count(*) from storage.objects where name = 'pending.jpg'), 0::bigint,
  'objeto retirado no es seleccionable para nueva firma anónima');
reset role;
select set_config('request.jwt.claim.sub', 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb', true) as jwt \gset
set local role authenticated;
select is((select count(*) from storage.objects where name = 'pending.jpg'), 0::bigint,
  'objeto retirado tampoco es seleccionable para un huésped autenticado');
reset role;

select results_eq($$select from_status, to_status, admin_id from private.guest_memory_moderation_history
  where memory_id = '00000000-0000-0000-0000-000000000002' order by id$$,
  $$values ('pending'::text, 'approved'::text, 'dddddddd-dddd-dddd-dddd-dddddddddddd'::uuid),
           ('approved'::text, 'withdrawn'::text, 'eeeeeeee-eeee-eeee-eeee-eeeeeeeeeeee'::uuid)$$,
  'historial registra ambos cambios con el admin correcto');
select is((select count(*) from private.guest_memory_moderation_history), 3::bigint,
  'solo las tres transiciones válidas generan historial');
select ok((select m.published_at = approved.changed_at and m.reviewed_at = withdrawn.changed_at
  and m.reviewed_at >= m.published_at and m.reviewed_by = withdrawn.admin_id
  from public.guest_memories m
  join private.guest_memory_moderation_history approved on approved.memory_id = m.id and approved.to_status = 'approved'
  join private.guest_memory_moderation_history withdrawn on withdrawn.memory_id = m.id and withdrawn.to_status = 'withdrawn'
  where m.id = '00000000-0000-0000-0000-000000000002'), 'fechas y moderadores coinciden con el historial');
select ok((select guest_name = 'Luis' and locality = 'Posadas' and dedication = 'Gracias'
  and photo_path = 'pending.jpg' and consent_given and consent_version = 'v1' and consent_given_at = now()
  from public.guest_memories where id = '00000000-0000-0000-0000-000000000002'),
  'moderar conserva los datos originales y el consentimiento');
select ok((select m.reviewed_at = h.changed_at and m.reviewed_by = h.admin_id and m.published_at is null
  from public.guest_memories m join private.guest_memory_moderation_history h on h.memory_id = m.id
  where h.to_status = 'rejected'), 'rechazo queda registrado y nunca se publica');

grant insert on public.admin_users to authenticated;
set local role authenticated;
select throws_ok($$insert into public.admin_users (user_id) values ('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb')$$,
  '42501', 'admin_users is not writable by client roles', 'trigger impide autoasignación aun con un grant accidental');
reset role;

select * from finish();
rollback;
