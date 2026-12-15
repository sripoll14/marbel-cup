-- =====================================================================
-- 25 · Navideño: Prebenjamín 1º año pasa de Élite a Medio
--   · En el cuadro «Qué se juega, cuándo y dónde» (calendario e información):
--     domingo 27 dic, Bigastro por la mañana → Prebenjamín 1º año MEDIO.
--   · La liga Prebenjamín 1º Élite (ya vacía) se borra, solo si no tiene
--     equipos, partidos ni porras.
-- Los equipos ya están en Prebenjamín 1º Medio (lo hiciste desde el panel).
-- Se puede ejecutar más de una vez.
-- =====================================================================

update public.torneos t
   set proyecto = jsonb_set(
         t.proyecto, '{info_bloques}',
         (select jsonb_agg(
                   case when b->>'tipo' = 'horario'
                        then replace(b::text,
                               '{"franja": "manana", "niveles": ["elite"], "categoria": "Prebenjamín 1º año"}',
                               '{"franja": "manana", "niveles": ["medio"], "categoria": "Prebenjamín 1º año"}')::jsonb
                        else b end
                   order by o)
            from jsonb_array_elements(t.proyecto->'info_bloques') with ordinality as x(b, o)))
 where t.nombre ilike '%navide%' and t.nombre not ilike 'prueba%';

delete from public.ligas l
 using public.torneos t, public.categorias c
 where t.id = l.torneo_id and c.id = l.categoria_id
   and t.nombre ilike '%navide%' and t.nombre not ilike 'prueba%'
   and c.nombre = 'Prebenjamín 1º año' and l.nivel_id = 'elite'
   and not exists (select 1 from public.liga_equipos le where le.liga_id = l.id)
   and not exists (select 1 from public.partidos p where p.liga_id = l.id)
   and not exists (select 1 from public.predicciones pr where pr.liga_id = l.id);

-- Comprobación: qué se juega el domingo 27 en Bigastro, y qué ligas tiene Prebenjamín 1º
select d->>'dia' as dia, d->'sedes'->3 as bigastro
  from public.torneos t,
       jsonb_array_elements(t.proyecto->'info_bloques') b,
       jsonb_array_elements(b->'dias') d
 where t.nombre ilike '%navide%' and t.nombre not ilike 'prueba%'
   and b->>'tipo' = 'horario' and d->>'dia' = '2026-12-27';

select c.nombre, l.nivel_id, l.grupo,
       (select count(*) from public.liga_equipos le where le.liga_id = l.id) as equipos
  from public.ligas l join public.torneos t on t.id = l.torneo_id
  join public.categorias c on c.id = l.categoria_id
 where t.nombre ilike '%navide%' and t.nombre not ilike 'prueba%' and c.nombre = 'Prebenjamín 1º año';
