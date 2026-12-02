-- Fase 2: perfil privado del titular. Las futuras fichas públicas de vendedores
-- se diseñarán por separado para no exponer correo ni otros datos de la cuenta.
create table public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  display_name text not null,
  city text not null,
  created_at timestamptz not null default now(),
  constraint profiles_name_length check (char_length(btrim(display_name)) between 2 and 60),
  constraint profiles_city_length check (char_length(btrim(city)) between 2 and 60)
);

comment on table public.profiles is 'Perfil privado: solo el titular puede leerlo o editarlo durante la fase 2.';
comment on column public.profiles.id is 'Propietario de Auth; no se puede reasignar desde el cliente.';

-- Los GRANT abren las operaciones y RLS decide qué filas puede usar cada cuenta.
-- Se revocan los permisos heredados por defecto antes de dar el mínimo necesario.
alter table public.profiles enable row level security;
revoke all on public.profiles from public, anon, authenticated;
grant select on public.profiles to authenticated;
grant insert (id, display_name, city) on public.profiles to authenticated;
grant update (display_name, city) on public.profiles to authenticated;

create policy profiles_select_own on public.profiles
  for select to authenticated
  using ((select auth.uid()) = id);

create policy profiles_insert_own on public.profiles
  for insert to authenticated
  with check ((select auth.uid()) = id);

-- UPDATE requiere SELECT y verifica tanto la fila original como la resultante.
-- La restricción por columnas también impide cambiar id o created_at.
create policy profiles_update_own on public.profiles
  for update to authenticated
  using ((select auth.uid()) = id)
  with check ((select auth.uid()) = id);

-- No hay política ni privilegio DELETE: borrar una cuenta será un flujo
-- específico con revocación de sesiones, fuera del alcance de esta fase.
