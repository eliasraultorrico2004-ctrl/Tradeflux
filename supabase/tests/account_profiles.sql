-- Prueba de integración transaccional: no envía correos ni deja usuarios de
-- prueba. Ejecutar con una conexión administrativa sobre la base de desarrollo.
begin;

do $$
declare
  user_a uuid := gen_random_uuid();
  user_b uuid := gen_random_uuid();
  user_c uuid := gen_random_uuid();
  affected integer;
begin
  insert into auth.users (id) values (user_a), (user_b), (user_c);
  insert into public.profiles (id, display_name, city)
    values (user_a, 'Prueba A', 'Tarija'), (user_b, 'Prueba B', 'La Paz');

  -- Reproducimos el rol y los claims que PostgREST recibe desde un JWT válido.
  -- Las comprobaciones siguientes ya no se ejecutan como administrador.
  perform set_config('request.jwt.claim.sub', user_a::text, true);
  execute 'set local role authenticated';
  select count(*) into affected from public.profiles;
  if affected <> 1 then raise exception 'A puede leer perfiles ajenos'; end if;

  update public.profiles set city = 'Sucre' where id = user_b;
  get diagnostics affected = row_count;
  if affected <> 0 then raise exception 'A puede modificar a B'; end if;

  -- Es el mismo patrón de primera escritura empleado por el cliente Flutter.
  insert into public.profiles (id, display_name, city)
    values (user_a, 'No sobrescribir', 'Tarija') on conflict (id) do nothing;
  update public.profiles set display_name = 'A editado', city = 'Sucre' where id = user_a;
  get diagnostics affected = row_count;
  if affected <> 1 then raise exception 'A no puede editar su perfil'; end if;

  begin
    insert into public.profiles (id, display_name, city) values (user_c, 'Ajeno', 'Tarija');
    raise exception 'A puede crear un perfil ajeno';
  exception when insufficient_privilege then null;
  end;
  begin
    update public.profiles set id = user_c where id = user_a;
    raise exception 'A puede reasignar su perfil';
  exception when insufficient_privilege then null;
  end;
  begin
    update public.profiles set created_at = now() where id = user_a;
    raise exception 'A puede alterar fechas del servidor';
  exception when insufficient_privilege then null;
  end;
  begin
    delete from public.profiles where id = user_a;
    raise exception 'El cliente puede borrar perfiles';
  exception when insufficient_privilege then null;
  end;
  begin
    update public.profiles set display_name = ' ' where id = user_a;
    raise exception 'El servidor acepta un nombre vacío';
  exception when check_violation then null;
  end;

  perform set_config('request.jwt.claim.sub', user_b::text, true);
  select count(*) into affected from public.profiles where id = user_a;
  if affected <> 0 then raise exception 'B puede leer a A'; end if;

  execute 'reset role';
  execute 'set local role anon';
  begin
    perform 1 from public.profiles;
    raise exception 'Un visitante puede leer perfiles';
  exception when insufficient_privilege then null;
  end;
  execute 'reset role';
end $$;

select 'Permisos de perfiles verificados: titular, otra cuenta y visitante.' as result;
rollback;
