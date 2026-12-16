-- Arte Mak: tablas, reglas de seguridad y almacenamiento de fotos.
-- Pegar completo en Supabase > SQL Editor > New query > Run.
-- Se puede ejecutar más de una vez sin romper nada.

-- 1. Quién administra la tienda -------------------------------------------
create table if not exists public.admins (
  user_id uuid primary key references auth.users(id) on delete cascade
);
alter table public.admins enable row level security;
drop policy if exists "admins se ven a sí mismos" on public.admins;
create policy "admins se ven a sí mismos" on public.admins for select using (user_id = auth.uid());

create or replace function public.es_admin() returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.admins where user_id = auth.uid());
$$;

-- 2. Tablas de la tienda ----------------------------------------------------
-- Cada fila guarda el registro completo en "data" (JSON), igual que el panel.
do $$
declare t text;
begin
  foreach t in array array['productos','categorias','clientes','conversaciones','pedidos','ajustes'] loop
    execute format('create table if not exists public.%I (
      id text primary key,
      data jsonb not null default ''{}'',
      actualizado timestamptz not null default now()
    )', t);
    execute format('alter table public.%I enable row level security', t);
    execute format('drop policy if exists "admin todo" on public.%I', t);
    execute format('create policy "admin todo" on public.%I for all using (public.es_admin()) with check (public.es_admin())', t);
  end loop;
end $$;

-- Lo que la tienda pública puede leer sin iniciar sesión
drop policy if exists "publico ve publicados" on public.productos;
create policy "publico ve publicados" on public.productos for select
  using (data->>'estado' in ('publicado','vendido'));
drop policy if exists "publico ve categorias" on public.categorias;
create policy "publico ve categorias" on public.categorias for select using (true);
drop policy if exists "publico ve ajustes" on public.ajustes;
create policy "publico ve ajustes" on public.ajustes for select using (id = 'tienda');

-- Lo que un cliente puede crear desde la tienda (sin poder leer lo de otros)
drop policy if exists "cliente pregunta" on public.conversaciones;
create policy "cliente pregunta" on public.conversaciones for insert with check (true);
drop policy if exists "cliente compra" on public.pedidos;
create policy "cliente compra" on public.pedidos for insert with check (data->>'estado' = 'pendiente');
drop policy if exists "cliente se registra" on public.clientes;
create policy "cliente se registra" on public.clientes for insert with check (true);

-- 3. Métricas: vistas, clics y carrito --------------------------------------
create table if not exists public.eventos (
  id bigint generated always as identity primary key,
  tipo text not null check (tipo in ('vista','click','carrito')),
  producto_id text,
  fecha timestamptz not null default now()
);
alter table public.eventos enable row level security;
drop policy if exists "admin lee eventos" on public.eventos;
create policy "admin lee eventos" on public.eventos for select using (public.es_admin());

create or replace function public.registrar_evento(p_producto text, p_tipo text) returns void
language plpgsql security definer set search_path = public as $$
declare campo text := case p_tipo when 'vista' then 'vistas' when 'click' then 'clicks' when 'carrito' then 'carritos' end;
begin
  if campo is null then return; end if;
  insert into eventos(tipo, producto_id) values (p_tipo, p_producto);
  update productos set data = jsonb_set(data, array[campo], to_jsonb(coalesce((data->>campo)::int, 0) + 1))
    where id = p_producto;
end $$;
grant execute on function public.registrar_evento(text, text) to anon, authenticated;

-- 4. Cambios en vivo para el panel -------------------------------------------
do $$
declare t text;
begin
  foreach t in array array['productos','categorias','clientes','conversaciones','pedidos','ajustes'] loop
    if not exists (select 1 from pg_publication_tables where pubname='supabase_realtime' and tablename=t) then
      execute format('alter publication supabase_realtime add table public.%I', t);
    end if;
  end loop;
end $$;

-- 5. Fotos -------------------------------------------------------------------
insert into storage.buckets (id, name, public) values ('fotos', 'fotos', true)
  on conflict (id) do update set public = true;
drop policy if exists "admin sube fotos" on storage.objects;
create policy "admin sube fotos" on storage.objects for insert to authenticated
  with check (bucket_id = 'fotos' and public.es_admin());
drop policy if exists "admin cambia fotos" on storage.objects;
create policy "admin cambia fotos" on storage.objects for update to authenticated
  using (bucket_id = 'fotos' and public.es_admin());
drop policy if exists "admin borra fotos" on storage.objects;
create policy "admin borra fotos" on storage.objects for delete to authenticated
  using (bucket_id = 'fotos' and public.es_admin());

-- 6. Permisos de la aplicación (los proyectos nuevos de Supabase no los dan solos) --
grant usage on schema public to anon, authenticated;
grant select, insert, update, delete on public.productos, public.categorias, public.clientes,
  public.conversaciones, public.pedidos, public.ajustes to authenticated;
grant select on public.admins, public.eventos to authenticated;
grant select on public.productos, public.categorias, public.ajustes to anon;
grant insert on public.conversaciones, public.pedidos, public.clientes to anon;
grant execute on function public.es_admin() to anon, authenticated;
grant execute on function public.registrar_evento(text, text) to anon, authenticated;

-- Permite al panel ver las fotos ya subidas (para recuperar las que quedaron sin producto)
drop policy if exists "admin ve fotos" on storage.objects;
create policy "admin ve fotos" on storage.objects for select to authenticated
  using (bucket_id = 'fotos' and public.es_admin());
