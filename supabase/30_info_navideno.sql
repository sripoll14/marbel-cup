-- =====================================================================
-- 30 · Navideño: cambios en Información
--   · «Qué incluye»: «Medallas a los 1º, 2º, 3º y 4º» (antes hasta el 3º) y,
--     en el recuadro de debajo, «Los 4 primeros: trofeo por equipo y medalla
--     individual…» (antes «Los 3 primeros»).
--   · Se quita el apartado «Cabezas de serie confirmados · Categoría Élite».
--   · «Precios y cómo participar» pasa a «Reserva tu plaza» y solo lleva los
--     botones «Reservar por WhatsApp» y «Escribir un email» (sin precios,
--     pasos ni aviso).
-- Solo toca esos apartados; el resto de la información queda igual.
-- No hace falta la app nueva para que se vea. Se puede ejecutar más de una vez.
-- =====================================================================

update public.torneos t
   set proyecto = jsonb_set(t.proyecto, '{info_bloques}', (
     select coalesce(jsonb_agg(
              case
                when b->>'tipo' = 'precios'
                  then '{"tipo": "precios", "titulo": "Reserva tu plaza", "botones": true}'::jsonb
                when b->>'tipo' = 'lista_iconos'
                  then replace(replace(b::text,
                         'Medallas a los 1º, 2º y 3º', 'Medallas a los 1º, 2º, 3º y 4º'),
                         'Los 3 primeros: trofeo', 'Los 4 primeros: trofeo')::jsonb
                else b
              end order by n), '[]'::jsonb)
       from jsonb_array_elements(t.proyecto->'info_bloques') with ordinality as x(b, n)
      where b->>'tipo' <> 'equipos_destacados'))
 where t.id = '94a7b901-4bae-4337-99a0-fb57c35a398b';

-- Comprobación: los apartados de Información, en orden
select b->>'tipo' as apartado, coalesce(b->>'titulo', '') as titulo
  from public.torneos t, jsonb_array_elements(t.proyecto->'info_bloques') b
 where t.id = '94a7b901-4bae-4337-99a0-fb57c35a398b';
