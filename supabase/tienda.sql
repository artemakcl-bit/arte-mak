-- Arte Mak: funciones de la tienda pública (pedidos y preguntas de clientes).
-- Pegar completo en Supabase > SQL Editor > + (consulta nueva) > Run.
-- Se puede ejecutar más de una vez sin romper nada.
--
-- Por qué funciones: el cliente nunca puede leer datos de otros clientes.
-- La base de datos revisa precios, stock y costo de envío, numera el pedido
-- y guarda al cliente una sola vez aunque compre o pregunte varias veces.

create or replace function public._tienda_ms() returns bigint
language sql stable as $$ select (extract(epoch from now()) * 1000)::bigint $$;

-- Busca al cliente por teléfono o correo; si no existe, lo crea.
create or replace function public._tienda_cliente(c jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  nombre text := left(btrim(coalesce(c->>'nombre','')), 80);
  tel text := left(btrim(coalesce(c->>'telefono','')), 40);
  mail text := lower(left(btrim(coalesce(c->>'email','')), 120));
  digitos text := regexp_replace(tel, '\D', '', 'g');
  fila record;
  nuevo jsonb;
begin
  if nombre = '' then raise exception 'Falta tu nombre'; end if;
  if length(digitos) < 8 and mail !~ '^[^@\s]+@[^@\s]+\.[^@\s]+$' then
    raise exception 'Falta un teléfono o correo para contactarte';
  end if;
  select id, data into fila from clientes
   where (length(digitos) >= 8 and right(regexp_replace(coalesce(data->>'telefono',''), '\D', '', 'g'), 8) = right(digitos, 8))
      or (mail <> '' and lower(coalesce(data->>'email','')) = mail)
   order by actualizado limit 1;
  if found then
    nuevo := fila.data || jsonb_build_object('id', fila.id, 'nombre', nombre, 'actualizado', _tienda_ms());
    if tel <> '' then nuevo := nuevo || jsonb_build_object('telefono', tel); end if;
    if mail <> '' then nuevo := nuevo || jsonb_build_object('email', mail); end if;
    if coalesce(c->>'comuna','') <> '' then nuevo := nuevo || jsonb_build_object('comuna', left(btrim(c->>'comuna'), 60)); end if;
    update clientes set data = nuevo, actualizado = now() where id = fila.id;
    return nuevo;
  end if;
  nuevo := jsonb_build_object('id', gen_random_uuid()::text, 'nombre', nombre, 'telefono', tel, 'email', mail,
    'comuna', left(btrim(coalesce(c->>'comuna','')), 60), 'canal', 'Tienda web',
    'creado', _tienda_ms(), 'actualizado', _tienda_ms());
  insert into clientes (id, data) values (nuevo->>'id', nuevo);
  return nuevo;
end $$;

-- Crea un pedido "pendiente" desde el carrito.
-- p = {cliente:{nombre,telefono,email,comuna}, items:[{productoId,cant}], entrega:'delivery'|'retiro', direccion, nota}
create or replace function public.crear_pedido(p jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  cli jsonb;
  it jsonb;
  prod record;
  cant int;
  stock int;
  items jsonb := '[]';
  subtotal numeric := 0;
  envio numeric := 0;
  entrega text := case when p->>'entrega' = 'retiro' then 'retiro' else 'delivery' end;
  num int;
  pedido jsonb;
begin
  if jsonb_typeof(p->'items') <> 'array' or jsonb_array_length(p->'items') = 0 then
    raise exception 'El carrito está vacío';
  end if;
  if jsonb_array_length(p->'items') > 50 then raise exception 'Demasiados productos en un pedido'; end if;
  if entrega = 'delivery' and btrim(coalesce(p->>'direccion','')) = '' then
    raise exception 'Falta la dirección para el delivery';
  end if;
  for it in select * from jsonb_array_elements(p->'items') loop
    select id, data into prod from productos where id = it->>'productoId';
    if not found then raise exception 'Una obra del carrito ya no está disponible'; end if;
    if prod.data->>'estado' = 'vendido' or (prod.data->>'estado' = 'publicado' and coalesce((prod.data->>'stock')::numeric, 0) < 1) then
      raise exception 'Ya no está disponible: %', prod.data->>'titulo';
    end if;
    if prod.data->>'estado' <> 'publicado' then raise exception 'Una obra del carrito ya no está disponible'; end if;
    stock := floor((prod.data->>'stock')::numeric)::int;
    cant := greatest(1, least(coalesce(floor((it->>'cant')::numeric)::int, 1), stock));
    items := items || jsonb_build_array(jsonb_build_object('productoId', prod.id,
      'titulo', prod.data->>'titulo', 'precio', coalesce((prod.data->>'precio')::numeric, 0), 'cant', cant));
    subtotal := subtotal + coalesce((prod.data->>'precio')::numeric, 0) * cant;
  end loop;
  if entrega = 'delivery' then
    select coalesce((data->>'envio')::numeric, 0) into envio from ajustes where id = 'tienda';
    envio := coalesce(envio, 0);
  end if;
  cli := _tienda_cliente(p->'cliente');
  perform pg_advisory_xact_lock(4242);
  select coalesce(max(floor((data->>'numero')::numeric)::int), 1000) + 1 into num from pedidos;
  pedido := jsonb_build_object('id', gen_random_uuid()::text, 'numero', num, 'fecha', _tienda_ms(),
    'clienteId', cli->>'id', 'clienteNombre', cli->>'nombre', 'telefono', cli->>'telefono', 'email', cli->>'email',
    'items', items, 'envio', envio, 'total', subtotal + envio, 'entrega', entrega,
    'direccion', case when entrega = 'delivery' then left(btrim(p->>'direccion'), 200) else '' end,
    'estado', 'pendiente', 'nota', left(btrim(coalesce(p->>'nota','')), 1000), 'canal', 'Tienda web',
    'actualizado', _tienda_ms());
  insert into pedidos (id, data) values (pedido->>'id', pedido);
  return jsonb_build_object('id', pedido->>'id', 'numero', num, 'total', subtotal + envio, 'envio', envio);
end $$;

-- Un cliente hace una pregunta (sobre una obra o general). Devuelve el código secreto de la conversación.
-- p = {nombre, telefono, email, productoId, texto}
create or replace function public.enviar_consulta(p jsonb) returns text
language plpgsql security definer set search_path = public as $$
declare
  cli jsonb;
  texto text := left(btrim(coalesce(p->>'texto','')), 2000);
  conv jsonb;
begin
  if texto = '' then raise exception 'Escribe tu pregunta'; end if;
  cli := _tienda_cliente(p);
  conv := jsonb_build_object('id', gen_random_uuid()::text, 'clienteId', cli->>'id', 'clienteNombre', cli->>'nombre',
    'productoId', nullif(p->>'productoId',''),
    'mensajes', jsonb_build_array(jsonb_build_object('de','cliente','texto',texto,'fecha',_tienda_ms())),
    'noLeido', true, 'estado', 'abierta', 'canal', 'Tienda web', 'actualizado', _tienda_ms());
  insert into conversaciones (id, data) values (conv->>'id', conv);
  return conv->>'id';
end $$;

-- El cliente ve sus propias conversaciones (solo con el código que guardó su teléfono).
create or replace function public.ver_consultas(ids text[]) returns setof jsonb
language sql security definer set search_path = public as $$
  select jsonb_build_object('id', id, 'productoId', data->'productoId', 'mensajes', data->'mensajes',
         'estado', data->'estado', 'actualizado', data->'actualizado')
  from conversaciones where id = any(ids[1:30]);
$$;

-- El cliente responde en su conversación.
create or replace function public.responder_consulta(p_id text, p_texto text) returns void
language plpgsql security definer set search_path = public as $$
declare texto text := left(btrim(coalesce(p_texto,'')), 2000);
begin
  if texto = '' then raise exception 'Escribe tu mensaje'; end if;
  update conversaciones set actualizado = now(), data = data
    || jsonb_build_object('mensajes', coalesce(data->'mensajes','[]'::jsonb)
         || jsonb_build_array(jsonb_build_object('de','cliente','texto',texto,'fecha',_tienda_ms())),
       'noLeido', true, 'estado', 'abierta', 'actualizado', _tienda_ms())
  where id = p_id;
  if not found then raise exception 'No encontramos esa conversación'; end if;
end $$;

revoke execute on function public._tienda_cliente(jsonb) from public, anon, authenticated;
grant execute on function public._tienda_ms() to anon, authenticated;
grant execute on function public.crear_pedido(jsonb), public.enviar_consulta(jsonb),
  public.ver_consultas(text[]), public.responder_consulta(text, text) to anon, authenticated;
