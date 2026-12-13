-- Ejecutar DESPUÉS de crear tu usuario en Supabase > Authentication > Users > Add user.
-- Cambia el correo por el tuyo y presiona Run.
insert into public.admins (user_id)
select id from auth.users where email = 'TU_CORREO@ejemplo.com'
on conflict do nothing;
