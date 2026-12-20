-- =====================================================================
-- 31 · Empates a puntos: se resuelven solos según el reglamento
--
-- Reglamento (página 4):
--   · Empate entre DOS equipos: 1) enfrentamiento directo, 2) más goles a
--     favor, 3) menos goles en contra, 4) tanda de 3 penaltis.
--   · Empate entre TRES (o más): 1) más goles a favor, 2) enfrentamiento
--     directo, 3) si siguen empatados dos, menos goles en contra, 4) sorteo.
--
-- La clasificación aplica sola los pasos 1 a 3. Lo que quede empatado
-- (penaltis o sorteo) lo sigue ordenando la organización a mano en
-- Panel → Calendario y sedes → «Ordenar empates»; mientras tanto salen
-- por orden alfabético y con el aviso «* Empate sin resolver».
--
-- La app hace la misma cuenta; esto es para que la base de datos (La
-- Porra, la fase final automática) ordene igual que lo que se ve.
-- Se puede ejecutar más de una vez.
-- =====================================================================

-- Valor de un equipo en un criterio de desempate (más alto = mejor).
--   'directo': puntos en los partidos contra los equipos de p_grupo
--   'gf': goles a favor en la liga · 'gc': goles en contra (en negativo)
create or replace function public.valor_desempate(p_liga uuid, p_equipo uuid, p_grupo uuid[], p_criterio text)
returns int language sql stable set search_path = public as $$
  with r as (
    select case when local_id = p_equipo then goles_local else goles_visitante end as gf,
           case when local_id = p_equipo then goles_visitante else goles_local end as gc,
           case when local_id = p_equipo then visitante_id else local_id end      as rival
      from partidos
     where liga_id = p_liga and fase = 'liga' and estado = 'finalizado'
       and goles_local is not null and goles_visitante is not null
       and local_id is not null and visitante_id is not null
       and (local_id = p_equipo or visitante_id = p_equipo)
  )
  select case p_criterio
           when 'directo' then (select coalesce(sum(case when gf > gc then 3 when gf = gc then 1 else 0 end), 0)
                                  from r where rival = any(p_grupo))
           when 'gf'      then (select coalesce(sum(gf), 0) from r)
           else              - (select coalesce(sum(gc), 0) from r)
         end::int;
$$;

-- Aplica los criterios en orden. Devuelve el puesto de cada equipo dentro
-- del grupo (1 = mejor); los que comparten puesto siguen empatados.
create or replace function public.criterios_desempate(p_liga uuid, p_equipos uuid[], p_criterios text[])
returns table(equipo_id uuid, rango int) language plpgsql stable set search_path = public as $$
declare
  v record;
  base int := 0;
begin
  if cardinality(p_equipos) < 2 or coalesce(cardinality(p_criterios), 0) = 0 then
    return query select u, 1 from unnest(p_equipos) u;
    return;
  end if;
  for v in
    select x.val, array_agg(x.e) as eqs
      from (select e, valor_desempate(p_liga, e, p_equipos, p_criterios[1]) as val
              from unnest(p_equipos) e) x
     group by x.val order by x.val desc
  loop
    return query select c.equipo_id, c.rango + base
                   from criterios_desempate(p_liga, v.eqs, p_criterios[2:cardinality(p_criterios)]) c;
    base := base + cardinality(v.eqs);
  end loop;
end $$;

-- Desempate de unos equipos empatados a puntos, según el reglamento.
create or replace function public.desempate_reglamento(p_liga uuid, p_equipos uuid[])
returns table(equipo_id uuid, rango int) language plpgsql stable set search_path = public as $$
declare
  s record;
  t record;
  base int := 0;
begin
  -- Dos equipos: directo, goles a favor, goles en contra
  if cardinality(p_equipos) = 2 then
    return query select * from criterios_desempate(p_liga, p_equipos, array['directo', 'gf', 'gc']);
    return;
  end if;
  -- Tres o más: primero goles a favor
  for s in
    select x.val, array_agg(x.e) as eqs
      from (select e, valor_desempate(p_liga, e, p_equipos, 'gf') as val from unnest(p_equipos) e) x
     group by x.val order by x.val desc
  loop
    if cardinality(s.eqs) <= 2 then
      -- quedan dos (o uno): directo y goles en contra
      return query select c.equipo_id, c.rango + base
                     from criterios_desempate(p_liga, s.eqs, array['directo', 'gc']) c;
      base := base + cardinality(s.eqs);
    else
      -- siguen tres o más: puntos entre ellos y, luego, goles en contra
      for t in
        select y.val, array_agg(y.e) as eqs
          from (select e, valor_desempate(p_liga, e, s.eqs, 'directo') as val from unnest(s.eqs) e) y
         group by y.val order by y.val desc
      loop
        return query select c.equipo_id, c.rango + base
                       from criterios_desempate(p_liga, t.eqs,
                              case when cardinality(t.eqs) = 2 then array['directo', 'gc'] else array['gc'] end) c;
        base := base + cardinality(t.eqs);
      end loop;
    end if;
  end loop;
end $$;

-- Clasificación: puntos, desempate del reglamento y, si aún empatan, el
-- orden puesto a mano (penaltis o sorteo). Si no, por orden alfabético.
create or replace view public.clasificacion with (security_invoker = true) as
with r as (
  select liga_id, local_id as equipo_id, goles_local as gf, goles_visitante as gc
    from partidos where fase = 'liga' and estado = 'finalizado'
     and local_id is not null and goles_local is not null and goles_visitante is not null
  union all
  select liga_id, visitante_id, goles_visitante, goles_local
    from partidos where fase = 'liga' and estado = 'finalizado'
     and visitante_id is not null and goles_local is not null and goles_visitante is not null
), t as (
  select le.liga_id, le.equipo_id,
         count(r.equipo_id)::int                               as pj,
         count(*) filter (where r.gf > r.gc)::int              as g,
         count(*) filter (where r.gf = r.gc)::int              as e,
         count(*) filter (where r.gf < r.gc)::int              as p,
         coalesce(sum(r.gf), 0)::int                           as gf,
         coalesce(sum(r.gc), 0)::int                           as gc,
         coalesce(sum(r.gf - r.gc), 0)::int                    as dg,
         (3 * count(*) filter (where r.gf > r.gc)
            + count(*) filter (where r.gf = r.gc))::int        as pts,
         max(le.orden_manual)                                  as orden_manual
    from liga_equipos le
    left join r on r.liga_id = le.liga_id and r.equipo_id = le.equipo_id
   group by le.liga_id, le.equipo_id
), empates as (
  -- grupos de equipos empatados a puntos (si ya han jugado)
  select liga_id, pts, array_agg(equipo_id) as eqs
    from t group by liga_id, pts
  having count(*) > 1 and max(pj) > 0
), rangos as (
  select em.liga_id, d.equipo_id, d.rango
    from empates em cross join lateral desempate_reglamento(em.liga_id, em.eqs) d
)
select t.liga_id, t.equipo_id, t.pj, t.g, t.e, t.p, t.gf, t.gc, t.dg, t.pts,
       row_number() over (partition by t.liga_id
                          order by t.pts desc, coalesce(rg.rango, 1), t.orden_manual nulls last,
                                   e.nombre, t.equipo_id)::int as pos
  from t
  join equipos e on e.id = t.equipo_id
  left join rangos rg on rg.liga_id = t.liga_id and rg.equipo_id = t.equipo_id;
