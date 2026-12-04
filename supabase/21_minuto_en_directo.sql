-- =====================================================================
-- 21 · Minuto en directo
-- Guarda cuándo empieza de verdad cada partido (al marcarlo «En juego»),
-- para que la web enseñe el minuto que lleva: 12', 25'+…
-- · La app de la mesa manda la hora de su móvil (vale aunque no haya cobertura
--   y el cambio llegue más tarde).
-- · Si llega sin hora, se pone la del servidor. Si vuelve a «Próximo», se borra.
-- Se puede ejecutar más de una vez. EJECÚTALO ANTES de subir la versión 28.
-- =====================================================================

alter table public.partidos add column if not exists inicio_real timestamptz;

create or replace function public.partidos_inicio_real() returns trigger
language plpgsql as $$
begin
  if new.estado = 'en_juego' and (tg_op = 'INSERT' or old.estado is distinct from 'en_juego')
     and new.inicio_real is null then
    new.inicio_real := now();
  elsif new.estado = 'programado' then
    new.inicio_real := null;
  end if;
  return new;
end $$;

drop trigger if exists partidos_inicio_real on public.partidos;
create trigger partidos_inicio_real before insert or update of estado, inicio_real on public.partidos
  for each row execute function public.partidos_inicio_real();

-- Los que ya estén en juego ahora mismo: desde su hora (con retraso)
update public.partidos
   set inicio_real = hora + make_interval(mins => retraso_min)
 where estado = 'en_juego' and inicio_real is null;

select 'sql_21' as paso, true as hecho;
