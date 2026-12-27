# Supabase 1.1 — Preparación del despliegue

**✅ Control remoto manual aprobado el 2026-12-27.** El usuario confirmó que **Exposed schemas** guarda únicamente `public`. Siguen pendientes la migración, el alta del administrador y las verificaciones posteriores con la API real. La suite local del 14/12 registró 108/108 pruebas con Storage simulado. [Registro técnico](SUPABASE_STAGE_1.md).

## Resultados del control remoto

Resultados del control manual en `mbarete-posada`, confirmados por el usuario al retomar el proyecto.

| Control | Resultado |
|---|---|
| Proyecto y Data API | Proyecto reactivado, Data API habilitada y exposición automática de tablas desactivada. El usuario confirmó que **Integrations → Data API → Settings → Exposed schemas** guarda únicamente `public`. |
| Entorno e inventario | PostgreSQL 17.12, editor con rol `postgres`, dependencias de Auth y Storage disponibles, incluido `storage.allow_any_operation(text[])`. El esquema `private` y el registro de migraciones estaban ausentes y el inventario devolvió cero objetos de instalaciones anteriores. La consulta condicional del historial no correspondía. |
| RLS y permisos administrativos | RLS activo en `storage.objects` y `storage.buckets`. El editor no está sujeto a RLS en esas tablas. Los 11 permisos requeridos devolvieron `true`. El inventario de políticas de Storage devolvió cero filas. |
| Roles de API | `anon` y `authenticated` carecen de login, superusuario, bypass de RLS y membresía de roles elevados. En ambas tablas de Storage tampoco tienen `TRUNCATE`, `REFERENCES`, `TRIGGER` ni `MAINTAIN` efectivos. Los privilegios de `authenticator` y `service_role` son compatibles. La consulta condicional de funciones accesibles no correspondía. |
| Privilegios predeterminados | Grants administrados compatibles con las revocaciones explícitas de la migración. |
| Bucket | `guest-memories-private` todavía no existe. |

Los bloques siguientes conservan el procedimiento usado. Las pruebas de roles, descargas y firmas con la API real corresponden al período posterior a la migración.

## Dashboard y ejecución

1. Abrí el proyecto **mbarete-posada** en el dashboard. En **Integrations → Data API → Settings**, revisá que Data API esté habilitada, que `public` figure en **Exposed schemas** y que `private`, `storage` y `auth` queden fuera. Verificá que **Automatically expose new tables** siga desactivado según la configuración documentada del proyecto. Documentá cualquier diferencia antes de seguir. [Ubicación de la configuración de Data API](https://supabase.com/docs/guides/api/using-custom-schemas).
2. En **Storage → Buckets**, verificá que abra la pantalla y buscá `guest-memories-private`. Para una instalación limpia se espera que todavía no exista. Si ya figura, revisá con el bloque 5 si es un bucket deliberadamente preparado. La migración actualizaría su privacidad, tamaño y MIME; los objetos existentes quedarían en su lugar.
3. Para **cada bloque SQL** de abajo, usá **SQL Editor → New query** dentro del mismo proyecto, con el rol predeterminado `postgres` y la base principal, si aparecen selectores. Pegá únicamente ese bloque y pulsá **Run**. Los resultados son del rol de administración, con verificaciones explícitas sobre los roles de la API. Guardá el resultado de cada control en un registro privado. [SQL Editor de Supabase](https://supabase.com/docs/guides/database/overview).

## 1. Entorno y objetos de la migración

En **SQL Editor → New query**, ejecutá el inventario. Se esperan `postgres`, las cuatro dependencias `auth.users`, `auth.uid()`, `storage.buckets` y `storage.objects`, y el helper `storage.allow_any_operation(text[])` de Storage. El esquema `private` y el registro de migraciones pueden no existir todavía.

```sql
select current_user as rol_editor,
       current_database() as base,
       current_setting('server_version') as version_pg,
       to_regclass('auth.users') as auth_users,
       to_regprocedure('auth.uid()') as auth_uid,
       to_regclass('storage.buckets') as buckets,
       to_regclass('storage.objects') as objects,
       to_regprocedure('storage.allow_any_operation(text[])') as storage_operation,
       to_regnamespace('private') as esquema_private,
       to_regclass('supabase_migrations.schema_migrations') as registro_migraciones;
```

En otra **New query**, buscá los nombres de la migración y de la versión inicial. Se esperan **cero filas**. Una función con el mismo nombre y otra firma también requiere revisión para evitar dejar una RPC anterior habilitada.

```sql
select n.nspname as esquema, c.relname as objeto, c.relkind::text as tipo
from pg_class c
join pg_namespace n on n.oid = c.relnamespace
where (n.nspname, c.relname) in (
  ('public', 'admin_users'), ('public', 'guest_memories'),
  ('public', 'approved_guest_memories'), ('public', 'guest_memories_status_idx'),
  ('public', 'guest_memories_approved_idx'), ('private', 'submission_limits'),
  ('private', 'submission_attempts'), ('private', 'guest_memory_moderation_history'),
  ('private', 'guest_memory_moderation_history_id_seq'),
  ('private', 'guest_memory_moderation_history_memory_idx')
)
union all
select n.nspname, p.oid::regprocedure::text, 'función'
from pg_proc p
join pg_namespace n on n.oid = p.pronamespace
where (n.nspname = 'public'
       and p.proname in ('submit_guest_memory', 'moderate_guest_memory'))
   or (n.nspname = 'private' and p.proname in (
     'is_admin', 'can_read_guest_photo', 'is_approved_photo',
     'prevent_client_admin_writes', 'stamp_guest_moderation'
   ))
order by 1, 2;
```

Si `registro_migraciones` existe, ejecutá además en otra **New query**. Se esperan **cero filas**. Si alguna vez se usó el SQL Editor para aplicar DDL de forma manual, contrastá siempre el catálogo anterior con el registro operativo.

```sql
select version
from supabase_migrations.schema_migrations
where version = '20261205000001';
```

## 2. RLS, roles y funciones de Storage

En **SQL Editor → New query**, confirmá RLS en ambas tablas, el dueño de cada una y el alcance del rol que sería dueño de las RPC. Se esperan `rls_activo = true` en las dos filas y `editor_sujeto_a_rls = false` para que el dueño de las futuras RPC pueda consultar objetos pendientes. Que el dueño de Storage sea `supabase_storage_admin` es normal. [Permisos de objetos administrados](https://supabase.com/kb/troubleshooting/revoking-privileges-on-storage-pg_cron-vault-and-extension-objects-has-no-effect-916576).

```sql
select c.oid::regclass as tabla, c.relowner::regrole as propietario,
       c.relrowsecurity as rls_activo, c.relforcerowsecurity as rls_forzado,
       row_security_active(c.oid) as editor_sujeto_a_rls
from pg_class c
where c.oid in ('storage.objects'::regclass, 'storage.buckets'::regclass)
order by 1;
```

En otra **New query**, comprobá los permisos necesarios para aplicar el SQL. Se espera `true` en todos los campos de permisos. `puede_crear_private` comprueba `CREATE` de la base si todavía no existe el esquema; si ya existe, comprueba que el usuario tenga acceso de propietario para aplicar el DDL y administrar sus permisos.

```sql
select has_schema_privilege(current_user, 'public', 'CREATE') as crea_en_public,
       case when to_regnamespace('private') is null
            then has_database_privilege(current_user, current_database(), 'CREATE')
            else (select pg_has_role(current_user, n.nspowner, 'USAGE')
                  from pg_namespace n where n.nspname = 'private')
       end as puede_crear_private,
       has_schema_privilege(current_user, 'auth', 'USAGE') as usa_auth,
       has_function_privilege(current_user, 'auth.uid()', 'EXECUTE') as ejecuta_auth_uid,
       has_column_privilege(current_user, 'auth.users', 'id', 'REFERENCES') as referencia_auth_users,
       has_schema_privilege(current_user, 'storage', 'USAGE') as usa_storage,
       has_table_privilege(current_user, 'storage.buckets', 'SELECT') as lee_buckets,
       has_table_privilege(current_user, 'storage.buckets', 'INSERT') as crea_bucket,
       has_table_privilege(current_user, 'storage.buckets', 'UPDATE') as actualiza_bucket,
       has_table_privilege(current_user, 'storage.objects', 'SELECT') as lee_objetos,
       has_function_privilege(current_user, 'storage.allow_any_operation(text[])', 'EXECUTE') as ejecuta_helper;
```

En otra **New query**, inventariá las políticas de ambas tablas. Revisá cualquier política restrictiva aplicable a `PUBLIC`, `anon` o `authenticated` que alcance al bucket del álbum. Si impediría las lecturas o descargas previstas, resolvé la compatibilidad antes de seguir. Una política permisiva existente no anula las guardas restrictivas de la migración. Se esperan **cero políticas del álbum** antes de aplicarla. [Evaluación de acceso de Storage](https://supabase.com/docs/guides/storage/security/access-control).

```sql
select tablename, policyname, permissive, roles, cmd, qual, with_check
from pg_policies
where schemaname = 'storage' and tablename in ('objects', 'buckets')
order by tablename, policyname;
```

## 3. Privilegios efectivos de los roles de API

En **SQL Editor → New query**, ejecutá esta matriz. Se esperan ocho filas. `anon` y `authenticated` deben carecer de login, superusuario, bypass de RLS y membresía de `service_role`. Ambos necesitan `USAGE` en Storage, `SELECT` en `storage.objects` y acceso al helper. `service_role` debe poder escribir objetos para la futura carga desde servidor. `authenticator` es el rol de conexión de la API y puede cambiar a los roles de las solicitudes, por lo que su membresía de `service_role` se interpreta por separado de la de los roles cliente.

```sql
with roles as (
  select oid, rolname, rolcanlogin, rolsuper, rolbypassrls
  from pg_roles where rolname in ('anon', 'authenticated', 'authenticator', 'service_role')
), tablas as (
  select oid from pg_class
  where oid in ('storage.objects'::regclass, 'storage.buckets'::regclass)
)
select r.rolname, t.oid::regclass as tabla, r.rolcanlogin, r.rolsuper, r.rolbypassrls,
       pg_has_role(r.oid, 'service_role', 'MEMBER') as miembro_service_role,
       exists (select 1 from pg_roles elevated
               where (elevated.rolsuper or elevated.rolbypassrls)
                 and elevated.oid <> r.oid
                 and pg_has_role(r.oid, elevated.oid, 'MEMBER')) as miembro_rol_elevado,
       has_schema_privilege(r.oid, 'storage', 'USAGE') as usa_storage,
       has_function_privilege(r.oid, 'storage.allow_any_operation(text[])', 'EXECUTE') as usa_helper,
       has_table_privilege(r.oid, t.oid, 'SELECT') as puede_select,
       has_table_privilege(r.oid, t.oid, 'INSERT') as puede_insert,
       has_table_privilege(r.oid, t.oid, 'UPDATE') as puede_update,
       has_table_privilege(r.oid, t.oid, 'DELETE') as puede_delete,
       has_table_privilege(r.oid, t.oid, 'TRUNCATE') as puede_truncate,
       has_table_privilege(r.oid, t.oid, 'REFERENCES') as puede_references,
       has_table_privilege(r.oid, t.oid, 'TRIGGER') as puede_trigger,
       case when current_setting('server_version_num')::int >= 170000
            then has_table_privilege(r.oid, t.oid, 'MAINTAIN') end as puede_maintain
from roles r cross join tablas t
order by r.rolname, tabla;
```

Los permisos ordinarios de escritura de los clientes en las tablas administradas de Storage se gobiernan por RLS. Para `TRUNCATE`, `REFERENCES`, `TRIGGER` y `MAINTAIN` se espera `false` en roles cliente cuando el proyecto ya recibió el ajuste de Supabase. Si aparece algún grant legado, detené la aprobación hasta confirmar que esos roles carezcan de vías para ejecutarlo desde SQL directo o RPC expuestas. Una ausencia de vías debe documentarse. El SQL Editor no es el lugar para revocar estos grants administrados de forma global. [Grants legados de Storage y alcance de RLS](https://supabase.com/kb/troubleshooting/revoking-privileges-on-storage-pg_cron-vault-and-extension-objects-has-no-effect-916576).

Si hay grants legados, usá otra **New query** para identificar funciones alcanzables. Ajustá la lista `('public')` si el dashboard muestra más esquemas expuestos. Revisá las funciones propias con capacidad de ejecutar SQL arbitrario o actuar sobre Storage. La consulta lista firmas y permisos solamente.

```sql
select n.nspname as esquema, p.oid::regprocedure as firma,
       p.proowner::regrole as propietario, p.prosecdef as security_definer,
       has_function_privilege('anon', p.oid, 'EXECUTE') as ejecuta_anon,
       has_function_privilege('authenticated', p.oid, 'EXECUTE') as ejecuta_authenticated
from pg_proc p
join pg_namespace n on n.oid = p.pronamespace
where n.nspname in ('public') and p.prokind = 'f'
  and (has_function_privilege('anon', p.oid, 'EXECUTE')
       or has_function_privilege('authenticated', p.oid, 'EXECUTE'))
order by esquema, firma;
```

## 4. Privilegios predeterminados

En **SQL Editor → New query**, registrá los defaults globales y de los dos esquemas relevantes. Pueden variar entre proyectos. La migración concede y revoca explícitamente por objeto. Un default administrado esperado por sí solo no impide continuar. Una concesión a un rol adicional con acceso externo requiere revisión. La ausencia de filas para funciones no elimina el default integrado de PostgreSQL de `EXECUTE` para `PUBLIC`, que la migración revoca expresamente.

```sql
select d.defaclrole::regrole as creador, coalesce(n.nspname, '(global)') as esquema,
       d.defaclobjtype as tipo,
       case when a.grantee = 0 then 'PUBLIC' else a.grantee::regrole::text end as rol,
       a.privilege_type as privilegio, a.is_grantable as delegable
from pg_default_acl d
left join pg_namespace n on n.oid = d.defaclnamespace
cross join lateral aclexplode(d.defaclacl) a
where (d.defaclnamespace = 0 or n.nspname in ('public', 'private'))
  and d.defaclobjtype in ('r', 'f', 'S')
order by 1, 2, 3, 4, 5;
```

## 5. Configuración del bucket

En **SQL Editor → New query**, ejecutá la consulta de configuración. Se esperan **cero filas** si el destino es nuevo. Si ya existe el bucket, comprobá que sea deliberado, esté vacío y sea privado antes de decidir si se puede reutilizar. La configuración final esperada es `public = false`, límite de `5242880` bytes y JPEG, PNG y WebP.

```sql
select b.id, b.name, b.public, b.file_size_limit, b.allowed_mime_types,
       exists (select 1 from storage.objects o where o.bucket_id = b.id) as tiene_objetos
from storage.buckets b
where b.id = 'guest-memories-private';
```

**Detenerse antes de aplicar** ante un proyecto o rol incorrecto, dependencias de Auth o Storage faltantes, RLS desactivado, permisos requeridos insuficientes, evidencia de aplicación previa, nombres ya ocupados, exposición de esquemas internos, privilegios de cliente con vías de bypass, conflictos de políticas o un bucket existente sin procedencia aclarada. Estas consultas no prueban descargas ni firmas reales. Esas pruebas quedan para después de la migración. [Siguiente etapa operativa](SUPABASE_STAGE_1.md#siguiente-etapa-en-mbarete-posada).

## Respaldo en Git y revisión externa

**Inventario local del 2026-12-27.** `prueba_jere` en `7e3a58e` coincide con la referencia local `origin/prueba_jere` (0 adelante y 0 atrás). El estado y el resumen de los ocho archivos rastreados modificados coinciden con el registro del 14/12, con el índice vacío y archivos nuevos sin rastrear. Las cinco huellas de la migración y las pruebas coinciden con las del 14/12. Para el resto del árbol de trabajo sin commit, la comparación se limita al inventario disponible.

| Incluir en el respaldo futuro | Excluir del respaldo nuevo |
|---|---|
| `.gitignore`, `.env.example` con valores de plantilla, `AGENTS.md` y los Markdown actuales de `docs/`. | `.env` y variantes reales, llaves de servicio, tokens, contraseñas, cadenas de conexión, claves privadas, volcados y exportaciones. |
| `src/app/app.component.html`, `src/app/app.component.ts`, `src/app/app.css`, `src/app/components/habitantes-ibera/habitantes-ibera.component.ts`, `src/index.html`, `src/styles.css` y `tailwind.config.js`. Incluir los componentes nuevos bajo `src/app/components/` y `src/app/shared/reveal.ts`. | `node_modules/`, `.angular/cache/`, `dist/`, `coverage/`, `tmp/`, `supabase/.temp/`, `supabase/.branches/`, logs y capturas. `.atl/` y `.playwright-mcp/` están sin rastrear y no están ignoradas. Excluilas seleccionando rutas concretas al preparar el futuro respaldo. |
| Directorios de `src/assets/` agregados para el sitio: `alojamiento/`, `cocina/`, `esencia/`, `espacios/`, `experiencias/`, `fonts/` con licencia, `galeria/`, `hero/`, `ibera/`, `identidad/` y `vecinos/`. Incluir `src/assets/logo-mbarete.svg` y `src/assets/logo-mbarete-inverso.svg`. | Excluir de `src/assets/espacios/` los cuatro `espacios-bano-*` y `espacios-thumb-13.webp` y `espacios-thumb-19.webp`, que no tienen referencias en el sitio. |
| La migración y los cuatro archivos de prueba de Supabase listados abajo. | Originales externos y `tests/vecinos/`. Los tres binarios del prototipo coinciden por SHA-256 con sus copias en `src/assets/vecinos/` y su HTML es una maqueta local. |

La selección propuesta tiene 200 rutas. En sus 64 archivos de texto, el análisis por patrones no encontró indicios de llaves privadas, tokens ni URLs de base de datos con credenciales. Se confirmó por separado que los tres valores de `.env.example` son de plantilla. La revisión se limitó a la selección del futuro commit.

El archivo histórico `src/assets/wildlife/ciervo-photo.jpg` ya está rastreado. Su restricción de uso sigue registrada en `AGENTS.md`. Cuando se autorice preparar el commit, compará la lista preparada con el inventario usando `git diff --cached --name-status`. `git diff --check` detectó el 14/12 espacios finales preexistentes en `habitantes-ibera.component.ts` y una línea vacía extra en `.gitignore`.

| Archivo para revisión externa | Ruta |
|---|---|
| Migración | [20261205000001_guest_memories_foundation.sql](../supabase/migrations/20261205000001_guest_memories_foundation.sql) |
| Suite pgTAP | [test_guest_memories.sql](../supabase/tests/test_guest_memories.sql) |
| Concurrencia | [test_guest_memories_concurrency.sql](../supabase/tests/test_guest_memories_concurrency.sql) |
| Harness | [harness.sql](../supabase/tests/harness.sql) |
| Runner | [run-tests.ps1](../supabase/tests/run-tests.ps1) |
| Documentación de Supabase | [SUPABASE_STAGE_1.md](SUPABASE_STAGE_1.md) |

SHA-256 de la migración revisada `AB56E6F617B6C54F73BCDC63E7B2C5158EA0CB82CC5B9890D18F23E2E0E885E0`.
