-- Sede de Cartagena (Marbel Football Cup Cartagena 2026): enlace de Google Maps,
-- foto del campo y servicios. La sede ya existía al subir el proyecto, y
-- «Actualizar proyecto» no cambia las sedes que ya existen: por eso va aquí.
-- Se puede ejecutar más de una vez.
update public.sedes
   set nombre_oficial = 'Campo Municipal Santa Ana',
       maps_url  = 'https://maps.app.goo.gl/vvjAAnJdW3gYyCfU7',
       foto_url  = 'assets/images/sedes/santa-ana.jpg',
       servicios = array['Dos campos (A y B)', 'Cantina', 'Gradas', '4 vestuarios', 'Aseo público', 'Zonas de calentamiento']
 where nombre = 'Cartagena';

select nombre, nombre_oficial, maps_url, foto_url from public.sedes where nombre = 'Cartagena';
