-- =====================================================================
-- 27 · Navideño: «Cabezas de serie» con el nombre como está ahora
--   «F.C. Cartagena SAD» → «FC Cartagena SAD» (sin puntos, como en Equipos).
-- Se puede ejecutar más de una vez.
-- =====================================================================

update public.torneos
   set proyecto = replace(proyecto::text, '"F.C. Cartagena SAD"', '"FC Cartagena SAD"')::jsonb
 where nombre ilike '%navide%' and nombre not ilike 'prueba%';

-- Comprobación
select b->'equipos' as cabezas_de_serie
  from public.torneos t, jsonb_array_elements(t.proyecto->'info_bloques') b
 where t.nombre ilike '%navide%' and t.nombre not ilike 'prueba%' and b->>'tipo' = 'equipos_destacados';
