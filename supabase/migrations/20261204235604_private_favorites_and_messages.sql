-- Fase 4: favoritos privados. El propietario se deriva de Auth, no del formulario.
create table public.favorites (
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  listing_id uuid not null references public.listings(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (user_id, listing_id)
);
create index favorites_user_created_idx on public.favorites(user_id, created_at desc);
-- También acelera la comprobación de la FK al retirar un anuncio.
create index favorites_listing_idx on public.favorites(listing_id);
alter table public.favorites enable row level security;
revoke all on public.favorites from public, anon, authenticated;
grant select, delete on public.favorites to authenticated;
grant insert (listing_id) on public.favorites to authenticated;
create policy favorites_read_own on public.favorites for select to authenticated using (user_id = (select auth.uid()));
create policy favorites_remove_own on public.favorites for delete to authenticated using (user_id = (select auth.uid()));
create policy favorites_add_own_active on public.favorites for insert to authenticated
  with check (user_id = (select auth.uid()) and exists (
    select 1 from public.listings l where l.id = listing_id and l.status = 'active'
  ));

create table public.conversations (
  id uuid primary key default gen_random_uuid(),
  listing_id uuid not null references public.listings(id),
  buyer_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  seller_id uuid not null references auth.users(id) on delete cascade,
  listing_title text not null,
  created_at timestamptz not null default now(),
  unique (listing_id, buyer_id),
  check (buyer_id <> seller_id)
);
create index conversations_buyer_created_idx on public.conversations(buyer_id, created_at desc);
create index conversations_seller_created_idx on public.conversations(seller_id, created_at desc);
alter table public.conversations enable row level security;
revoke all on public.conversations from public, anon, authenticated;
grant select on public.conversations to authenticated;
grant insert (listing_id) on public.conversations to authenticated;
create policy conversations_read_participant on public.conversations for select to authenticated
  using ((select auth.uid()) in (buyer_id, seller_id));
create policy conversations_create_buyer on public.conversations for insert to authenticated
  with check (buyer_id = (select auth.uid()) and buyer_id <> seller_id and exists (
    select 1 from public.listings l where l.id = listing_id and l.owner_id = seller_id and l.status = 'active'
  ));

create function public.prepare_conversation() returns trigger
language plpgsql security invoker set search_path = '' as $$
declare listing_row public.listings;
begin
  -- El cliente solo envía listing_id. Derivar vendedor y título impide crear
  -- participantes arbitrarios o exponer el correo/perfil privado del vendedor.
  select * into listing_row from public.listings where id = new.listing_id and status = 'active';
  if not found or new.buyer_id is distinct from auth.uid() or listing_row.owner_id = auth.uid() then
    raise exception 'Solo se puede contactar a otro vendedor de una publicación activa.' using errcode = '23514';
  end if;
  new.seller_id := listing_row.owner_id;
  new.listing_title := listing_row.title;
  return new;
end $$;
revoke all on function public.prepare_conversation() from public, anon, authenticated;
create trigger prepare_conversation_before_insert before insert on public.conversations
  for each row execute function public.prepare_conversation();

-- Mensajes inmutables: su ID estable permite reintentar después de una respuesta
-- perdida. Autor y fecha se asignan en el servidor y no se pueden falsificar.
create table public.messages (
  id uuid primary key,
  conversation_id uuid not null references public.conversations(id) on delete cascade,
  sender_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  body text not null check (char_length(btrim(body)) between 1 and 1000 and body ~ '[^[:space:]]'),
  created_at timestamptz not null default now()
);
create index messages_conversation_created_idx on public.messages(conversation_id, created_at desc, id desc);
create index messages_sender_idx on public.messages(sender_id);
alter table public.messages enable row level security;
revoke all on public.messages from public, anon, authenticated;
grant select on public.messages to authenticated;
grant insert (id, conversation_id, body) on public.messages to authenticated;
create policy messages_read_participant on public.messages for select to authenticated
  using (exists (select 1 from public.conversations c where c.id = conversation_id
    and (select auth.uid()) in (c.buyer_id, c.seller_id)));
create policy messages_send_participant on public.messages for insert to authenticated
  with check (sender_id = (select auth.uid()) and exists (
    select 1 from public.conversations c where c.id = conversation_id and (select auth.uid()) in (c.buyer_id, c.seller_id)
  ));

-- La vista respeta RLS de ambas tablas. Evita conceder UPDATE sobre fechas o
-- mantener un resumen del chat mediante funciones con privilegios elevados.
create view public.conversation_inbox with (security_invoker = true) as
  select c.*, last_message.body as last_body, last_message.sender_id as last_sender_id,
    coalesce(last_message.created_at, c.created_at) as activity_at
  from public.conversations c
  left join lateral (
    select m.body, m.sender_id, m.created_at from public.messages m
    where m.conversation_id = c.id order by m.created_at desc, m.id desc limit 1
  ) last_message on true;
revoke all on public.conversation_inbox from public, anon, authenticated;
grant select on public.conversation_inbox to authenticated;

-- El cliente escucha únicamente INSERT, autorizado por SELECT/RLS. No usamos
-- Broadcast ni eventos DELETE, que no ofrecen la misma comprobación de filas.
alter publication supabase_realtime add table public.conversations, public.messages;
