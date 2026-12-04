-- Fase 3: los borradores y anuncios pausados/vendidos solo los ve su titular.
-- Los límites técnicos iniciales (3 fotos, 5 MB) son revisables antes de la beta.
create table public.listings (
  id uuid primary key,
  owner_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  title text not null check (char_length(btrim(title)) between 3 and 80),
  description text not null check (char_length(btrim(description)) between 15 and 1000),
  category text not null check (category in ('technology','home','clothing','sports','books','games')),
  condition text not null check (condition in ('Nuevo','Usado')),
  price_centavos bigint not null check (price_centavos between 1 and 99999999999),
  city text not null check (char_length(btrim(city)) between 2 and 60),
  status text not null default 'draft' check (status in ('draft','active','paused','sold')),
  photo_paths text[] not null default '{}',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint listing_photos_count check (
    cardinality(photo_paths) <= 3 and
    (status = 'draft' or cardinality(photo_paths) >= 1)
  )
);
comment on table public.listings is 'Publicaciones reales en BOB (centavos); los borradores no son públicos.';

create index listings_owner_created_idx on public.listings(owner_id, created_at desc, id desc);
create index listings_active_created_idx on public.listings(created_at desc, id desc) where status = 'active';
create index listings_active_category_idx on public.listings(category, created_at desc, id desc) where status = 'active';

alter table public.listings enable row level security;
revoke all on public.listings from public, anon, authenticated;
grant select on public.listings to anon, authenticated;
grant insert (id, title, description, category, condition, price_centavos, city) on public.listings to authenticated;
grant update (title, description, category, condition, price_centavos, city, status, photo_paths) on public.listings to authenticated;

create policy listings_read_active on public.listings for select to anon, authenticated using (status = 'active');
create policy listings_read_own on public.listings for select to authenticated using ((select auth.uid()) = owner_id);
create policy listings_insert_own_draft on public.listings for insert to authenticated
  with check ((select auth.uid()) = owner_id and status = 'draft');
create policy listings_update_own on public.listings for update to authenticated
  using ((select auth.uid()) = owner_id) with check ((select auth.uid()) = owner_id);

-- Un bucket privado conserva el control de lectura al pausar un anuncio. El
-- cliente descarga a través del SDK, sin generar enlaces públicos permanentes.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('listing-photos', 'listing-photos', false, 5242880, array['image/jpeg','image/png','image/webp']);

create policy listing_photos_read on storage.objects for select to anon, authenticated
  using (bucket_id = 'listing-photos' and exists (
    select 1 from public.listings l
    where l.id::text = (storage.foldername(name))[2]
      and l.owner_id::text = (storage.foldername(name))[1]
      and (l.owner_id = (select auth.uid()) or (l.status = 'active' and name = any(l.photo_paths)))
  ));

create policy listing_photos_upload_own on storage.objects for insert to authenticated
  with check (bucket_id = 'listing-photos'
    and (storage.foldername(name))[1] = (select auth.uid())::text
    and array_length(storage.foldername(name), 1) = 2
    and exists (select 1 from public.listings l where l.id::text = (storage.foldername(name))[2]
      and l.owner_id = (select auth.uid())));

-- No se permiten sobrescrituras. Una foto nueva recibe otro nombre y se
-- referencia únicamente cuando su subida finaliza. Solo se limpian huérfanos.
create policy listing_photos_remove_unused on storage.objects for delete to authenticated
  using (bucket_id = 'listing-photos' and exists (
    select 1 from public.listings l where l.id::text = (storage.foldername(name))[2]
      and l.owner_id = (select auth.uid()) and not (name = any(l.photo_paths))
      and l.owner_id::text = (storage.foldername(name))[1]
  ));

create function public.validate_listing_photos() returns trigger
language plpgsql security invoker set search_path = '' as $$
declare photo text;
begin
  -- Ejecutar con permisos del solicitante mantiene RLS también en Storage.
  -- No basta con enviar una ruta: la foto debe existir dentro de ese anuncio.
  foreach photo in array new.photo_paths loop
    if photo is null or split_part(photo, '/', 1) <> new.owner_id::text
      or split_part(photo, '/', 2) <> new.id::text
      or not exists (select 1 from storage.objects o
        where o.bucket_id = 'listing-photos' and o.name = photo) then
      raise exception 'La fotografía no pertenece a esta publicación o no terminó de subir.' using errcode = '23514';
    end if;
  end loop;
  if (select count(distinct item) from unnest(new.photo_paths) item) <> cardinality(new.photo_paths) then
    raise exception 'No se puede repetir una fotografía.' using errcode = '23514';
  end if;
  if tg_op = 'UPDATE' and old.status = 'sold' and new.status <> 'sold' then
    raise exception 'Una publicación vendida no se reactiva.' using errcode = '23514';
  end if;
  new.updated_at := now();
  return new;
end $$;
revoke all on function public.validate_listing_photos() from public, anon, authenticated;
create trigger validate_listing_before_write before insert or update on public.listings
  for each row execute function public.validate_listing_photos();
