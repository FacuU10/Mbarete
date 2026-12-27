-- Supabase 1.1 — Base y refinamiento de seguridad del álbum de huéspedes.
-- Aplicar una sola vez por entorno, tras verificar los permisos de Storage.
begin;

create schema if not exists private;
revoke all on schema private from public, anon, authenticated, service_role, authenticator;
grant usage on schema public to anon, authenticated, service_role;

create table public.admin_users (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null unique references auth.users (id) on delete cascade,
  is_active boolean not null default true,
  created_at timestamptz not null default now()
);

create table public.guest_memories (
  id uuid primary key default gen_random_uuid(),
  guest_name text not null,
  locality text,
  dedication text,
  photo_path text not null unique,
  consent_given boolean not null check (consent_given),
  consent_given_at timestamptz not null default now(),
  consent_version text not null check (btrim(consent_version) <> ''),
  status text not null default 'pending'
    check (status in ('pending', 'approved', 'rejected', 'withdrawn')),
  created_at timestamptz not null default now(),
  reviewed_at timestamptz,
  reviewed_by uuid references public.admin_users (id) on delete set null,
  published_at timestamptz,
  constraint guest_memories_name_not_blank check (btrim(guest_name) <> ''),
  constraint guest_memories_name_len check (length(guest_name) <= 100),
  constraint guest_memories_locality_len check (locality is null or length(locality) <= 120),
  constraint guest_memories_dedication_len check (dedication is null or length(dedication) <= 250),
  constraint guest_memories_photo_path_len check (length(photo_path) between 1 and 250)
);

create index guest_memories_status_idx on public.guest_memories (status);
create index guest_memories_approved_idx on public.guest_memories (published_at desc)
  where status = 'approved';

-- Una fila por IP. Solo se guardan los últimos cinco envíos aceptados.
create table private.submission_limits (
  client_ip inet primary key,
  submitted_at timestamptz[] not null check (cardinality(submitted_at) between 1 and 5)
);

create table private.guest_memory_moderation_history (
  id bigint generated always as identity primary key,
  memory_id uuid not null references public.guest_memories (id),
  from_status text not null,
  to_status text not null,
  -- Se conserva la identidad histórica aun si se elimina la cuenta del admin.
  admin_id uuid not null,
  changed_at timestamptz not null
);
create index guest_memory_moderation_history_memory_idx
  on private.guest_memory_moderation_history (memory_id, id);

alter table public.admin_users enable row level security;
alter table public.guest_memories enable row level security;
alter table private.submission_limits enable row level security;
alter table private.guest_memory_moderation_history enable row level security;

create function private.is_admin()
returns boolean
language sql stable security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.admin_users
    where user_id = (select auth.uid()) and is_active
  );
$$;

create function private.can_read_guest_photo(p_path text, p_allow_pending boolean)
returns boolean
language sql stable security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.guest_memories
    where photo_path = p_path
      and (status = 'approved' or
        (status = 'pending' and p_allow_pending and (select private.is_admin())))
  );
$$;

create function private.prevent_client_admin_writes()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if current_user in ('anon', 'authenticated', 'authenticator') then
    raise exception 'admin_users is not writable by client roles' using errcode = '42501';
  end if;
  if tg_op = 'DELETE' then
    return old;
  end if;
  return new;
end;
$$;

create trigger admin_users_block_client
  before insert or update or delete on public.admin_users
  for each row execute function private.prevent_client_admin_writes();

create policy guest_memories_admin_select
  on public.guest_memories for select to authenticated
  using ((select private.is_admin()));

create function public.submit_guest_memory(
  p_guest_name text,
  p_photo_path text,
  p_consent_given boolean,
  p_consent_version text,
  p_client_ip inet,
  p_locality text default null,
  p_dedication text default null
)
returns uuid
language plpgsql security definer
set search_path = ''
as $$
declare
  v_consent_version constant text := 'v1';
  v_client_ip inet := p_client_ip;
  v_id uuid;
begin
  if p_guest_name is null or btrim(p_guest_name) = '' or length(p_guest_name) > 100 then
    raise exception 'guest_name must be 1-100 characters' using errcode = '22023';
  end if;
  if length(p_locality) > 120 then
    raise exception 'locality must be at most 120 characters' using errcode = '22023';
  end if;
  if length(p_dedication) > 250 then
    raise exception 'dedication must be at most 250 characters' using errcode = '22023';
  end if;
  if p_photo_path is null or length(p_photo_path) > 250
     or p_photo_path !~ '^[A-Za-z0-9][A-Za-z0-9._/-]*$'
     or position('..' in p_photo_path) > 0 then
    raise exception 'invalid photo_path' using errcode = '22023';
  end if;
  if p_consent_given is distinct from true then
    raise exception 'explicit consent is required' using errcode = '22023';
  end if;
  if p_consent_version is distinct from v_consent_version then
    raise exception 'current consent version is required' using errcode = '22023';
  end if;
  if p_client_ip is null or masklen(p_client_ip) <> (case family(p_client_ip) when 4 then 32 else 128 end) then
    raise exception 'a single client IP is required' using errcode = '22023';
  end if;
  -- IPv4 y su representación IPv6 mapeada comparten la misma cuota.
  if p_client_ip <<= '::ffff:0:0/96'::inet then
    v_client_ip := '0.0.0.0'::inet + (p_client_ip - '::ffff:0:0'::inet);
  end if;
  if not exists (
    select 1 from storage.objects
    where bucket_id = 'guest-memories-private' and name = p_photo_path
  ) then
    raise exception 'photo does not exist in guest-memories-private' using errcode = '22023';
  end if;

  -- El conflicto en la PK serializa la cuota por IP. PostgreSQL vuelve a evaluar
  -- el WHERE sobre la fila bloqueada. Un envío fallido revierte también su cuota.
  insert into private.submission_limits as limits (client_ip, submitted_at)
  values (v_client_ip, array[clock_timestamp()])
  on conflict (client_ip) do update
    set submitted_at = case
      when cardinality(limits.submitted_at) < 5 then limits.submitted_at || clock_timestamp()
      else limits.submitted_at[2:5] || clock_timestamp()
    end
    where cardinality(limits.submitted_at) < 5
       or limits.submitted_at[1] <= clock_timestamp() - interval '1 hour';
  if not found then
    raise exception 'rate limit exceeded' using errcode = 'P0001';
  end if;

  insert into public.guest_memories (
    guest_name, locality, dedication, photo_path, consent_given, consent_version
  ) values (
    btrim(p_guest_name), nullif(btrim(p_locality), ''), nullif(btrim(p_dedication), ''),
    p_photo_path, p_consent_given, p_consent_version
  ) returning id into v_id;
  return v_id;
end;
$$;

create function public.moderate_guest_memory(p_memory_id uuid, p_status text)
returns void
language plpgsql security definer
set search_path = ''
as $$
declare
  v_admin_id uuid;
  v_memory public.guest_memories%rowtype;
  v_changed_at timestamptz;
begin
  select id into v_admin_id
  from public.admin_users
  where user_id = (select auth.uid()) and is_active
  for share;
  if not found then
    raise exception 'active administrator required' using errcode = '42501';
  end if;

  select * into v_memory
  from public.guest_memories where id = p_memory_id
  for update;
  if not found then
    raise exception 'guest memory not found' using errcode = 'P0002';
  end if;
  if p_status is null or not (
    (v_memory.status = 'pending' and p_status in ('approved', 'rejected'))
    or (v_memory.status = 'approved' and p_status = 'withdrawn')
  ) then
    raise exception 'invalid moderation transition' using errcode = '22023';
  end if;
  if p_status = 'approved' and not exists (
    select 1 from storage.objects
    where bucket_id = 'guest-memories-private' and name = v_memory.photo_path
  ) then
    raise exception 'photo does not exist in guest-memories-private' using errcode = '22023';
  end if;

  v_changed_at := clock_timestamp();
  update public.guest_memories
  set status = p_status, reviewed_by = v_admin_id, reviewed_at = v_changed_at,
      published_at = case when p_status = 'approved' then v_changed_at else v_memory.published_at end
  where id = p_memory_id;

  insert into private.guest_memory_moderation_history (
    memory_id, from_status, to_status, admin_id, changed_at
  ) values (p_memory_id, v_memory.status, p_status, v_admin_id, v_changed_at);
end;
$$;

-- Explícito por objeto, incluso cuando Supabase concede ACL por defecto.
revoke all on function public.submit_guest_memory(text, text, boolean, text, inet, text, text),
  public.moderate_guest_memory(uuid, text), private.is_admin(),
  private.can_read_guest_photo(text, boolean), private.prevent_client_admin_writes()
  from public, anon, authenticated, service_role, authenticator;
grant execute on function public.submit_guest_memory(text, text, boolean, text, inet, text, text)
  to service_role;
grant execute on function public.moderate_guest_memory(uuid, text), private.is_admin()
  to authenticated;
grant execute on function private.can_read_guest_photo(text, boolean) to anon, authenticated;

-- La vista se evalúa con los permisos del dueño y proyecta solo datos públicos.
create view public.approved_guest_memories as
select id, guest_name, locality, dedication, photo_path, created_at, published_at
from public.guest_memories where status = 'approved';

revoke all on table public.admin_users, public.guest_memories, public.approved_guest_memories,
  private.submission_limits, private.guest_memory_moderation_history
  from public, anon, authenticated, service_role, authenticator;
revoke all on sequence private.guest_memory_moderation_history_id_seq
  from public, anon, authenticated, service_role, authenticator;
grant select, insert, update, delete on public.admin_users to service_role;
grant select on public.guest_memories to authenticated, service_role;
grant select on public.approved_guest_memories to anon, authenticated;

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('guest-memories-private', 'guest-memories-private', false, 5242880,
  array['image/jpeg', 'image/png', 'image/webp'])
on conflict (id) do update
set public = false, file_size_limit = excluded.file_size_limit,
    allowed_mime_types = excluded.allowed_mime_types;

-- Storage usa sus ACL administradas. Estas políticas restrictivas se combinan
-- con cualquier policy permisiva y dejan pasar las operaciones de otros buckets.
create policy guest_memories_read
  on storage.objects for select to anon, authenticated
  using (bucket_id = 'guest-memories-private');
create policy guest_memories_read_guard
  on storage.objects as restrictive for select to anon, authenticated
  using (bucket_id <> 'guest-memories-private'
    or private.can_read_guest_photo(name, current_user = 'authenticated'
      and (select storage.allow_any_operation(array[
        'object.get_authenticated_info', 'object.get_authenticated'
      ]))));

create policy guest_memories_object_insert_guard
  on storage.objects as restrictive for insert to anon, authenticated
  with check (bucket_id <> 'guest-memories-private');
create policy guest_memories_object_update_guard
  on storage.objects as restrictive for update to anon, authenticated
  using (bucket_id <> 'guest-memories-private') with check (bucket_id <> 'guest-memories-private');
create policy guest_memories_object_delete_guard
  on storage.objects as restrictive for delete to anon, authenticated
  using (bucket_id <> 'guest-memories-private');

create policy guest_memories_bucket_insert_guard
  on storage.buckets as restrictive for insert to anon, authenticated
  with check (id <> 'guest-memories-private');
create policy guest_memories_bucket_update_guard
  on storage.buckets as restrictive for update to anon, authenticated
  using (id <> 'guest-memories-private') with check (id <> 'guest-memories-private');
create policy guest_memories_bucket_delete_guard
  on storage.buckets as restrictive for delete to anon, authenticated
  using (id <> 'guest-memories-private');

commit;
