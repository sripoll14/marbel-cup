-- Quitar el femenino · PASO 1: SOLO MIRA, no cambia nada.
-- Enseña las ligas femeninas del Navideño y de Cartagena, con cuántos
-- equipos, partidos y porras tiene cada una (todo eso se borraría en el paso 2).
-- Al final salen también las de Prebenjamín 1º año · Medio, solo para que las veas.
select t.nombre as torneo,
       c.nombre || coalesce(' · Grupo ' || l.grupo, '') as liga,
       l.nivel_id as nivel,
       (select count(*) from public.liga_equipos le where le.liga_id = l.id) as equipos,
       (select count(*) from public.partidos p where p.liga_id = l.id) as partidos,
       (select count(*) from public.predicciones pr where pr.liga_id = l.id) as porras,
       case when l.nivel_id = 'femenino' or c.femenina then 'se borra en el paso 2' else 'solo para que lo veas' end as que_pasa
  from public.ligas l
  join public.torneos t on t.id = l.torneo_id
  join public.categorias c on c.id = l.categoria_id
 where (t.nombre ilike '%navide%' or t.nombre ilike '%cartagena%')
   and (l.nivel_id = 'femenino' or c.femenina
        or (c.nombre = 'Prebenjamín 1º año' and l.nivel_id = 'medio'))
 order by 7, 1, 2;
