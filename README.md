# Arte Mak

Tienda de arte (cuadros, ilustraciones, ropa intervenida y accesorios) con panel de administración pensado para iPad.

- `index.html`: tienda pública (en construcción).
- `admin/`: panel de administración (productos, editor de fotos, mensajes, pedidos, clientes y métricas).
- `config.js`: URL y clave pública de Supabase.
- `supabase/schema.sql`: tablas, reglas de seguridad, métricas y almacenamiento de fotos.

## Puesta en marcha (todo gratis)

1. Supabase → SQL Editor → pegar `supabase/schema.sql` → Run.
2. Supabase → Authentication → Users → Add user (tu correo y una contraseña).
3. SQL Editor → pegar `supabase/hacerme-admin.sql` con tu correo → Run.
4. Supabase → Authentication → Sign In / Providers → desactivar "Allow new users to sign up".
5. Completar `config.js` con la Project URL y la clave anon/publishable.
6. Cloudflare Pages → conectar este repositorio (sin comando de build, carpeta de salida `/`).
7. Abrir `https://<tu-sitio>/admin/` en el iPad y usar "Compartir → Agregar a pantalla de inicio".

## Licencias de terceros

El quitar fondo con IA usa [@imgly/background-removal](https://github.com/imgly/background-removal-js) (AGPL-3.0), que se carga desde jsDelivr y corre dentro del navegador. Por eso el código de este repositorio es público.
