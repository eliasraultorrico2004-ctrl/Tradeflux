-- Solo cuentas y textos sintéticos, dentro de una transacción que se revierte.
-- No se confirma ningún mensaje: Realtime no entrega eventos de un ROLLBACK.
begin;
do $$
declare
  seller uuid := gen_random_uuid(); buyer uuid := gen_random_uuid(); outsider uuid := gen_random_uuid();
  listing uuid := gen_random_uuid(); chat uuid; message uuid := gen_random_uuid();
  photo text; affected integer;
begin
  insert into auth.users(id) values (seller),(buyer),(outsider);
  perform set_config('request.jwt.claim.sub',seller::text,true);
  execute 'set local role authenticated';
  insert into public.listings(id,title,description,category,condition,price_centavos,city)
    values(listing,'Prueba de chat','Descripción sintética de la prueba de privacidad.','technology','Usado',150,'La Paz');
  photo := seller::text || '/' || listing::text || '/fixture.jpg';
  insert into storage.objects(bucket_id,name,owner_id) values('listing-photos',photo,seller::text);
  update public.listings set photo_paths=array[photo],status='active' where id=listing;
  begin
    insert into public.conversations(listing_id) values(listing);
    raise exception 'Se permitió contactar consigo mismo';
  exception when check_violation then null; end;

  perform set_config('request.jwt.claim.sub',buyer::text,true);
  insert into public.favorites(listing_id) values(listing);
  insert into public.favorites(listing_id) values(listing) on conflict(user_id,listing_id) do nothing;
  select count(*) into affected from public.favorites where listing_id=listing;
  if affected<>1 then raise exception 'Un reintento duplicó el favorito'; end if;
  begin
    insert into public.favorites(user_id,listing_id) values(outsider,listing);
    raise exception 'Se pudo guardar un favorito para otra cuenta';
  exception when insufficient_privilege then null; end;
  begin
    insert into public.conversations(listing_id,buyer_id) values(listing,outsider);
    raise exception 'Se pudo abrir un chat para otro comprador';
  exception when check_violation then null; end;
  insert into public.conversations(listing_id) values(listing) returning id into chat;
  insert into public.conversations(listing_id) values(listing) on conflict(listing_id,buyer_id) do nothing;
  select count(*) into affected from public.conversations where id=chat and buyer_id=buyer and seller_id=seller and listing_title='Prueba de chat';
  if affected<>1 then raise exception 'Participantes o título no fueron derivados del servidor'; end if;
  insert into public.messages(id,conversation_id,body) values(message,chat,'Mensaje sintético sin destinatarios reales');
  insert into public.messages(id,conversation_id,body) values(message,chat,'Mensaje sintético sin destinatarios reales') on conflict(id) do nothing;
  select count(*) into affected from public.messages where conversation_id=chat and sender_id=buyer;
  if affected<>1 then raise exception 'Reintentar duplicó el mensaje'; end if;
  begin
    insert into public.messages(id,conversation_id,body) values(gen_random_uuid(),chat,E' \n\t ');
    raise exception 'El servidor aceptó un mensaje vacío';
  exception when check_violation then null; end;
  begin
    insert into public.messages(id,conversation_id,body) values(gen_random_uuid(),chat,repeat('a',1001));
    raise exception 'El servidor aceptó más de 1000 caracteres';
  exception when check_violation then null; end;
  begin
    insert into public.messages(id,conversation_id,sender_id,body) values(gen_random_uuid(),chat,seller,'Autor falsificado');
    raise exception 'Se pudo falsificar el autor';
  exception when insufficient_privilege then null; end;
  begin
    insert into public.conversations(listing_id,buyer_id,seller_id,listing_title) values(listing,outsider,seller,'Falso');
    raise exception 'Se pudieron elegir participantes';
  exception when insufficient_privilege then null; end;

  perform set_config('request.jwt.claim.sub',outsider::text,true);
  select count(*) into affected from public.favorites;
  if affected<>0 then raise exception 'Una tercera cuenta ve favoritos ajenos'; end if;
  delete from public.favorites where user_id=buyer and listing_id=listing;
  get diagnostics affected=row_count;
  if affected<>0 then raise exception 'Una tercera cuenta borró un favorito ajeno'; end if;
  select count(*) into affected from public.conversations where id=chat;
  if affected<>0 then raise exception 'Una tercera cuenta ve conversaciones ajenas'; end if;
  select count(*) into affected from public.messages where conversation_id=chat;
  if affected<>0 then raise exception 'Una tercera cuenta ve mensajes ajenos'; end if;
  select count(*) into affected from public.conversation_inbox where id=chat;
  if affected<>0 then raise exception 'La vista de bandeja elude RLS'; end if;
  begin
    insert into public.messages(id,conversation_id,body) values(gen_random_uuid(),chat,'Mensaje intruso');
    raise exception 'Una tercera cuenta escribió en el chat';
  exception when insufficient_privilege then null; end;

  perform set_config('request.jwt.claim.sub',seller::text,true);
  select count(*) into affected from public.conversation_inbox where id=chat and last_body='Mensaje sintético sin destinatarios reales';
  if affected<>1 then raise exception 'El vendedor no puede leer la bandeja privada'; end if;
  insert into public.messages(id,conversation_id,body) values(gen_random_uuid(),chat,'Respuesta sintética');
  begin
    update public.messages set body='Editado' where id=message;
    raise exception 'Se pudo alterar un mensaje';
  exception when insufficient_privilege then null; end;
  begin
    update public.conversations set buyer_id=outsider where id=chat;
    raise exception 'Se pudieron reasignar participantes';
  exception when insufficient_privilege then null; end;
  select count(*) into affected from public.profiles where id=buyer;
  if affected<>0 then raise exception 'El chat expone el perfil privado ajeno'; end if;
  update public.listings set status='paused' where id=listing;

  perform set_config('request.jwt.claim.sub',outsider::text,true);
  begin
    insert into public.conversations(listing_id) values(listing);
    raise exception 'Se inició un chat nuevo sobre un anuncio pausado';
  exception when check_violation then null; end;
  perform set_config('request.jwt.claim.sub',buyer::text,true);
  insert into public.messages(id,conversation_id,body) values(gen_random_uuid(),chat,'El chat existente conserva la conversación');
  select count(*) into affected from public.favorites f left join public.listings l on l.id=f.listing_id
    where f.listing_id=listing and l.id is null;
  if affected<>1 then raise exception 'No se ocultan los datos del favorito pausado'; end if;
  delete from public.favorites where listing_id=listing;
  get diagnostics affected=row_count;
  if affected<>1 then raise exception 'El titular no pudo quitar su favorito no disponible'; end if;

  execute 'reset role';
  perform set_config('request.jwt.claim.sub','',true);
  execute 'set local role anon';
  begin
    perform 1 from public.favorites;
    raise exception 'Visitante consulta favoritos';
  exception when insufficient_privilege then null; end;
  begin
    perform 1 from public.messages;
    raise exception 'Visitante consulta mensajes';
  exception when insufficient_privilege then null; end;
  begin
    perform 1 from public.conversation_inbox;
    raise exception 'Visitante consulta la bandeja';
  exception when insufficient_privilege then null; end;
  execute 'reset role';
end $$;
select 'Privacidad e idempotencia verificadas: favoritos, comprador, vendedor, tercero y visitante.' as result;
rollback;
