-- =====================================================================
-- 23 · Niveles dobles para Infantil F11
--   · «Iniciación - Medio» (iniciacion_medio) y «Medio - Élite» (medio_elite).
--   · En la web, al filtrar por Iniciación, Medio o Élite también salen.
--   · En el IV Torneo Navideño: Infantil F11 Iniciación pasa a Iniciación -
--     Medio, e Infantil F11 Élite pasa a Medio - Élite (con sus equipos,
--     partidos y porras, no se pierde nada). La liga Infantil F11 Medio,
--     que está vacía, se borra.
-- Se puede ejecutar más de una vez. EJECÚTALO ANTES de subir la
-- actualización 2 versión 3.
-- =====================================================================

insert into public.niveles (id, nombre, color, orden) values
  ('iniciacion_medio', 'Iniciación - Medio', '#FF7A1A', 5),
  ('medio_elite',      'Medio - Élite',      '#FFD400', 6)
on conflict (id) do update set nombre = excluded.nombre, color = excluded.color, orden = excluded.orden;

-- Infantil F11 del Navideño
with nav as (
  select t.id from public.torneos t
   where t.nombre ilike '%navide%' and t.nombre not ilike 'prueba%'
   order by t.inicio desc limit 1
), inf as (
  select id from public.categorias where nombre = 'Infantil F11'
)
update public.ligas l
   set nivel_id = case l.nivel_id when 'iniciacion' then 'iniciacion_medio' else 'medio_elite' end
  from nav, inf
 where l.torneo_id = nav.id and l.categoria_id = inf.id and l.nivel_id in ('iniciacion', 'elite');

-- La de nivel Medio, solo si está vacía (sin equipos, partidos ni porras)
delete from public.ligas l
 using public.torneos t, public.categorias c
 where t.id = l.torneo_id and c.id = l.categoria_id
   and t.nombre ilike '%navide%' and t.nombre not ilike 'prueba%'
   and c.nombre = 'Infantil F11' and l.nivel_id = 'medio'
   and not exists (select 1 from public.liga_equipos le where le.liga_id = l.id)
   and not exists (select 1 from public.partidos p where p.liga_id = l.id)
   and not exists (select 1 from public.predicciones pr where pr.liga_id = l.id);

-- Comprobación: cómo queda Infantil F11 en el Navideño
select c.nombre as categoria, n.nombre as nivel, l.grupo,
       (select count(*) from public.liga_equipos le where le.liga_id = l.id) as equipos
  from public.ligas l
  join public.torneos t on t.id = l.torneo_id
  join public.categorias c on c.id = l.categoria_id
  join public.niveles n on n.id = l.nivel_id
 where t.nombre ilike '%navide%' and t.nombre not ilike 'prueba%' and c.nombre = 'Infantil F11'
 order by n.orden;
