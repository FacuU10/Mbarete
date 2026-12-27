-- ============================================================
-- Harness de pruebas LOCAL (contenedor desechable)
-- NO ejecutar en Supabase remoto.
--
-- El image public.ecr.aws/supabase/postgres trae roles
-- (anon/authenticated/service_role/authenticator), auth.users,
-- auth.uid() y gen_random_uuid(), pero NO las tablas de
-- storage (las crea storage-api al arrancar). Este harness
-- crea stubs mínimos de storage con las columnas que usa la
-- migración, e instala pgTAP.
-- ============================================================

-- pgTAP en extensions (el search_path de la imagen ya lo incluye).
create extension if not exists pgtap with schema extensions;
create extension if not exists dblink with schema extensions;
grant usage on schema extensions to public;

-- Emula grants históricos de Supabase para el rol que aplica la migración.
alter default privileges in schema public grant all on tables to anon, authenticated, service_role;
alter default privileges in schema public grant execute on functions to anon, authenticated, service_role;

-- ---- stub: storage.buckets -----------------------------------
create table if not exists storage.buckets (
  id                 text primary key,
  name               text not null,
  public             boolean not null default false,
  file_size_limit    bigint,
  allowed_mime_types text[],
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now()
);
alter table storage.buckets enable row level security;

-- ---- stub: storage.objects -----------------------------------
create table if not exists storage.objects (
  id         uuid primary key default gen_random_uuid(),
  bucket_id  text not null references storage.buckets (id),
  name       text not null,
  owner      uuid,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  metadata   jsonb,
  unique (bucket_id, name)
);
alter table storage.objects enable row level security;

grant usage on schema storage to anon, authenticated, service_role;
grant select, insert, update, delete on storage.buckets, storage.objects
  to anon, authenticated, service_role;

-- Simula el contexto de operación que inyecta Storage API en el servidor.
create function storage.allow_any_operation(p_operations text[])
returns boolean
language sql stable
as $$
  select coalesce(current_setting('storage.operation', true) = any (p_operations), false);
$$;
