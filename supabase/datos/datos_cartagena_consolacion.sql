-- Marbel Football Cup Cartagena 2026 · partidos de consolación
-- 3º A vs 4º B y 3º B vs 4º A, a las 12:45 (Benjamín 1º) y 19:45 (Benjamín 2º).
-- Sin equipos todavía: se eligen con «Cambiar equipos» al acabar los grupos.
-- ANTES: ejecuta 20_fase_consolacion.sql (en otra ejecución, no en la misma).
-- Se puede ejecutar más de una vez (no los duplica).
do $$
declare
  t uuid; s uuid; r record; n int := 0;
begin
  select id into t from public.torneos where nombre ilike 'Marbel Football Cup Cartagena%';
  if t is null then raise exception 'No encuentro el torneo de Cartagena'; end if;
  select id into s from public.sedes where nombre = 'Cartagena';

  for r in
    select l.id as liga, c.nombre as cat
      from public.ligas l join public.categorias c on c.id = l.categoria_id
     where l.torneo_id = t and l.grupo = 'A'
  loop
    if exists (select 1 from public.partidos where liga_id = r.liga and fase = 'consolacion') then
      continue;
    end if;
    insert into public.partidos (liga_id, fase, jornada, local_id, visitante_id, sede_id, campo, hora)
    select r.liga, 'consolacion', j, null, null, s, campo,
           ('2026-12-06 ' || case when r.cat like '%1º%' then '12:45' else '19:45' end || '+01')::timestamptz
      from (values (1, 'Campo A'), (2, 'Campo B')) v(j, campo);
    n := n + 2;
  end loop;
  raise notice 'Creados % partidos de consolación.', n;
end $$;

-- Comprobación: tienen que salir 4 (2 por categoría)
select c.nombre as categoria, p.jornada as partido, p.campo,
       to_char(p.hora at time zone 'Europe/Madrid', 'HH24:MI') as hora
  from public.partidos p
  join public.ligas l on l.id = p.liga_id
  join public.categorias c on c.id = l.categoria_id
  join public.torneos t on t.id = l.torneo_id
 where t.nombre ilike 'Marbel Football Cup Cartagena%' and p.fase = 'consolacion'
 order by 4, 2;
