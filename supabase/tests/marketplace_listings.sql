-- Integración transaccional de RLS y validaciones. Solo crea metadatos de
-- Storage, no archivos físicos; ROLLBACK elimina todos los datos de esta prueba.
begin;
do $$
declare
  a uuid := gen_random_uuid(); b uuid := gen_random_uuid();
  ad uuid := gen_random_uuid(); bd uuid := gen_random_uuid();
  photo text; affected integer;
begin
  insert into auth.users (id) values (a), (b);
  perform set_config('request.jwt.claim.sub', a::text, true);
  execute 'set local role authenticated';
  insert into public.listings (id,title,description,category,condition,price_centavos,city)
    values (ad,'Producto A','Descripción válida para la prueba','technology','Usado',12550,'Tarija');
  select count(*) into affected from public.listings where id = ad and owner_id = a and status = 'draft';
  if affected <> 1 then raise exception 'No se asignó propietario y borrador desde el servidor'; end if;

  begin
    update public.listings set status = 'active' where id = ad;
    raise exception 'Se activó un anuncio sin foto';
  exception when check_violation then null; end;
  photo := a::text || '/' || ad::text || '/foto.jpg';
  begin
    update public.listings set photo_paths = array[photo], status = 'active' where id = ad;
    raise exception 'Se aceptó una foto que no existe';
  exception when check_violation then null; end;

  insert into storage.objects (bucket_id,name,owner_id) values ('listing-photos',photo,a::text);
  update public.listings set photo_paths = array[photo], status = 'active' where id = ad;
  begin
    delete from storage.objects where bucket_id = 'listing-photos' and name = photo;
    get diagnostics affected = row_count;
    if affected > 0 then raise exception 'Se borró una foto referenciada'; end if;
  exception when insufficient_privilege then null;
  end;
  begin
    update public.listings set owner_id = b where id = ad;
    raise exception 'Se pudo reasignar el anuncio';
  exception when insufficient_privilege then null; end;
  begin
    update public.listings set price_centavos = 0 where id = ad;
    raise exception 'Se aceptó precio cero';
  exception when check_violation then null; end;

  perform set_config('request.jwt.claim.sub', b::text, true);
  select count(*) into affected from public.listings where id = ad;
  if affected <> 1 then raise exception 'Otra cuenta no ve un anuncio activo'; end if;
  update public.listings set title = 'Alterado por B' where id = ad;
  get diagnostics affected = row_count;
  if affected <> 0 then raise exception 'B editó a A'; end if;
  insert into public.listings (id,title,description,category,condition,price_centavos,city)
    values (bd,'Producto B','Descripción válida para la prueba','home','Nuevo',20000,'La Paz');
  begin
    insert into storage.objects (bucket_id,name,owner_id)
      values ('listing-photos',b::text || '/' || ad::text || '/ajena.jpg',b::text);
    raise exception 'B subió una foto en el anuncio de A';
  exception when insufficient_privilege then null; end;
  begin
    update public.listings set photo_paths = array[photo], status = 'active' where id = bd;
    raise exception 'B reutilizó la foto privada de A';
  exception when check_violation then null; end;

  execute 'reset role';
  perform set_config('request.jwt.claim.sub', '', true);
  execute 'set local role anon';
  select count(*) into affected from public.listings where id = ad;
  if affected <> 1 then raise exception 'Visitante no ve el anuncio activo'; end if;
  select count(*) into affected from public.listings where id = bd;
  if affected <> 0 then raise exception 'Visitante ve borradores'; end if;
  select count(*) into affected from storage.objects where bucket_id = 'listing-photos' and name = photo;
  if affected <> 1 then raise exception 'Visitante no puede ver la foto activa'; end if;
  begin
    update public.listings set title = 'Alterado sin cuenta' where id = ad;
    raise exception 'Visitante pudo escribir';
  exception when insufficient_privilege then null; end;

  execute 'reset role';
  perform set_config('request.jwt.claim.sub', a::text, true);
  execute 'set local role authenticated';
  update public.listings set status = 'paused' where id = ad;
  execute 'reset role';
  perform set_config('request.jwt.claim.sub', '', true);
  execute 'set local role anon';
  select count(*) into affected from public.listings where id = ad;
  if affected <> 0 then raise exception 'Visitante ve el anuncio pausado'; end if;
  select count(*) into affected from storage.objects where bucket_id = 'listing-photos' and name = photo;
  if affected <> 0 then raise exception 'Visitante ve fotos pausadas'; end if;

  execute 'reset role';
  perform set_config('request.jwt.claim.sub', a::text, true);
  execute 'set local role authenticated';
  update public.listings set status = 'sold' where id = ad;
  begin
    update public.listings set status = 'active' where id = ad;
    raise exception 'Se reactivó un anuncio vendido';
  exception when check_violation then null; end;
  execute 'reset role';
end $$;
select 'Publicaciones y fotos verificadas: borradores, propiedad, activación, pausa y venta.' as result;
rollback;
