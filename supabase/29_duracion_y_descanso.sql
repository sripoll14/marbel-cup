-- =====================================================================
-- 29 · Duración de los partidos y descanso en Infantil
-- IV Torneo Navideño 26-27
--
-- · Los partidos duran 25 minutos (en los horarios van de 30 en 30 por
--   tener 5 minutos de margen). Los de Infantil F11 duran 40: dos partes
--   de 20 con descanso.
-- · Minuto en directo: se queda en «25'+» al pasarse. En Infantil, la 1ª
--   parte se queda en «20'+», en el descanso sale «Descanso» y la 2ª parte
--   va de 21' a «40'+».
-- · La mesa tiene en Infantil un botón más: Próximo · En juego · Descanso ·
--   Final. «Descanso» para el minuto; al volver a «En juego» empieza la 2ª
--   parte. En el resto de categorías no sale.
--
-- Se puede ejecutar más de una vez. EJECÚTALO ANTES de subir la
-- actualización 2 versión 8.
-- =====================================================================

-- 1. Cuándo empieza el descanso y cuándo empieza la 2ª parte
alter table public.partidos add column if not exists descanso_inicio timestamptz;
alter table public.partidos add column if not exists segunda_inicio timestamptz;

-- 2. Si un partido vuelve a «Próximo», se borran también el descanso y la 2ª parte
create or replace function public.partidos_inicio_real() returns trigger
language plpgsql as $$
begin
  if new.estado = 'en_juego' and (tg_op = 'INSERT' or old.estado is distinct from 'en_juego')
     and new.inicio_real is null then
    new.inicio_real := now();
  elsif new.estado = 'programado' then
    new.inicio_real := null;
    new.descanso_inicio := null;
    new.segunda_inicio := null;
  end if;
  return new;
end $$;

-- 3. Duración de los partidos y categorías con descanso (solo estos datos
--    del proyecto; el resto queda igual)
update torneos
   set proyecto = proyecto
       || jsonb_build_object('duracion_partido', 25)
       || jsonb_build_object('duracion_categorias', jsonb_build_object('Infantil F11', 40))
       || jsonb_build_object('descanso_categorias', jsonb_build_array('Infantil F11'))
 where id = '94a7b901-4bae-4337-99a0-fb57c35a398b';

select nombre,
       proyecto->'duracion_partido'    as duracion,
       proyecto->'duracion_categorias' as duracion_por_categoria,
       proyecto->'descanso_categorias' as con_descanso
  from torneos where id = '94a7b901-4bae-4337-99a0-fb57c35a398b';
