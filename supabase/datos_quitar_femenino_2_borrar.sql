-- Quitar el femenino · PASO 2: BORRA las ligas femeninas del Navideño y de
-- Cartagena, con sus partidos y sus porras. No se puede deshacer.
-- Los clubes NO se borran. Los que solo estaban en una liga femenina dejan
-- de estar apuntados a ese torneo (siguen en los demás).
-- Ejecuta antes el paso 1 para ver qué se va a borrar.
do $$
declare
  ligas_f uuid[];
  n_ligas int; n_partidos int; n_apuntados int;
begin
  select coalesce(array_agg(l.id), '{}') into ligas_f
    from public.ligas l
    join public.torneos t on t.id = l.torneo_id
    join public.categorias c on c.id = l.categoria_id
   where (t.nombre ilike '%navide%' or t.nombre ilike '%cartagena%')
     and (l.nivel_id = 'femenino' or c.femenina);

  n_ligas := coalesce(array_length(ligas_f, 1), 0);
  if n_ligas = 0 then
    raise notice 'No hay ligas femeninas: nada que borrar.';
    return;
  end if;

  select count(*) into n_partidos from public.partidos where liga_id = any(ligas_f);

  -- Clubes que solo estaban en ligas femeninas de ese torneo: dejan de estar apuntados
  with fuera as (
    select distinct l.torneo_id, le.equipo_id
      from public.liga_equipos le join public.ligas l on l.id = le.liga_id
     where le.liga_id = any(ligas_f)
       and not exists (
         select 1 from public.liga_equipos o join public.ligas ol on ol.id = o.liga_id
          where o.equipo_id = le.equipo_id and ol.torneo_id = l.torneo_id and not (o.liga_id = any(ligas_f)))
  )
  delete from public.torneo_equipos te using fuera
   where te.torneo_id = fuera.torneo_id and te.equipo_id = fuera.equipo_id;
  get diagnostics n_apuntados = row_count;

  update public.ligas set final_en = null where final_en = any(ligas_f);
  delete from public.ligas where id = any(ligas_f);   -- borra también sus partidos, equipos de la liga y porras

  raise notice 'Borradas % ligas femeninas y % partidos. % clubes dejan de estar apuntados.', n_ligas, n_partidos, n_apuntados;
end $$;

-- Comprobación: tiene que salir 0
select count(*) as ligas_femeninas_que_quedan
  from public.ligas l
  join public.torneos t on t.id = l.torneo_id
  join public.categorias c on c.id = l.categoria_id
 where (t.nombre ilike '%navide%' or t.nombre ilike '%cartagena%')
   and (l.nivel_id = 'femenino' or c.femenina);
