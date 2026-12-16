-- Arreglo: da permiso a la aplicación para leer y guardar en las tablas.
-- Pegar completo en Supabase > SQL Editor > + (consulta nueva) > Run.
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
