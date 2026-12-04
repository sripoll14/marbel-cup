-- =====================================================================
-- 19 · La Porra con grupos (A, B…)
-- Cuando una categoría está dividida en grupos, La Porra es una sola para
-- toda la categoría: el ganador de cada grupo (se guarda en su grupo) y
-- finalistas, campeón y 3er puesto (se guardan en el grupo A, donde va la
-- fase final conjunta). Los puntos no cambian.
--
-- · Se cierra 30 minutos antes del primer partido de CUALQUIER grupo.
-- · En el ranking, «Esta categoría» junta todos sus grupos.
-- Se puede ejecutar más de una vez. Necesita el 14.
-- =====================================================================

create or replace function public.porra_abierta(p_liga uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select coalesce(
    now() < (select min(p.hora)
               from partidos p
               join ligas x on x.id = p.liga_id
               join ligas l on l.id = p_liga
              where x.torneo_id = l.torneo_id and x.categoria_id = l.categoria_id
                and x.nivel_id = l.nivel_id) - interval '30 minutes',
    true)
$$;

create or replace function public.ranking_torneo(p_torneo uuid, p_liga uuid default null)
returns table (pos int, nombre text, equipo text, puntos int, soy_yo boolean)
language sql stable security definer set search_path = public as $$
  with liga_acabada as (
    select l.id as liga_id from ligas l
     where exists (select 1 from partidos x where x.liga_id = l.id and x.fase = 'liga')
       and not exists (select 1 from partidos x where x.liga_id = l.id and x.fase = 'liga' and x.estado <> 'finalizado')
  ), pr as (
    select p.*, coalesce(l.final_en, l.id) as liga_final
      from predicciones p join ligas l on l.id = p.liga_id
     where (p_liga is null or exists (
              select 1 from ligas e
               where e.id = p_liga and e.torneo_id = l.torneo_id
                 and e.categoria_id = l.categoria_id and e.nivel_id = l.nivel_id))
       and (p_torneo is null or l.torneo_id = p_torneo)
  ), puntos as (
    select pr.usuario_id, pr.liga_id, pr.tipo, pr.equipo_id,
      case pr.tipo
        when 'campeon_liga' then (select 3 from clasificacion c join liga_acabada a using (liga_id)
                                   where c.liga_id = pr.liga_id and c.pos = 1 and c.equipo_id = pr.equipo_id)
        when 'fuera_semis'  then (select 2 from clasificacion c join liga_acabada a using (liga_id)
                                   where c.liga_id = pr.liga_id and c.pos = 5 and c.equipo_id = pr.equipo_id)
        when 'finalista'    then (select 4 from partidos f where f.liga_id = pr.liga_final and f.fase = 'final'
                                   and pr.equipo_id in (f.local_id, f.visitante_id))
        when 'campeon'      then (select 8 from partidos f where f.liga_id = pr.liga_final and f.fase = 'final'
                                   and ganador_partido(f) = pr.equipo_id)
        when 'tercer_puesto' then (select 2 from partidos f where f.liga_id = pr.liga_final and f.fase = 'tercer_puesto'
                                   and ganador_partido(f) = pr.equipo_id)
      end as pts
    from pr
  ), total as (
    select usuario_id, coalesce(sum(pts), 0)::int as puntos from puntos group by usuario_id
  )
  select row_number() over (order by t.puntos desc, lower(coalesce(pf.alias, '~')))::int,
         alias_visible(pf.alias, pf.alias_vetado_en),
         null::text,
         t.puntos,
         coalesce(t.usuario_id = auth.uid(), false)
    from total t
    join perfiles pf on pf.id = t.usuario_id
   order by 1;
$$;

grant execute on function public.ranking_torneo(uuid, uuid) to anon, authenticated;

select 'sql_19' as paso, true as hecho;
