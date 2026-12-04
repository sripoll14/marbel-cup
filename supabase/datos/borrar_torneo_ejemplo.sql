-- Borra los torneos de ejemplo y todo lo suyo (ligas, partidos, avisos,
-- porras...) y la sede de ejemplo. No toca nada más.
--   · «Torneo de Ejemplo Primavera 2027» (el de Elche para Myriam)
--   · «Nombre del torneo» (el de ejemplo-minimo.json, si se llegó a subir)
--   · «Torneo Ejemplo» (otro de prueba)
-- Se puede ejecutar más de una vez.
delete from public.torneos where nombre in ('Torneo de Ejemplo Primavera 2027', 'Nombre del torneo', 'Torneo Ejemplo');
delete from public.sedes s
 where s.nombre = 'Elche (ejemplo)'
   and not exists (select 1 from public.partidos p where p.sede_id = s.id);

-- Comprobación: tienen que salir solo los torneos de verdad
select nombre, activo as en_curso, publicado from public.torneos order by inicio;
