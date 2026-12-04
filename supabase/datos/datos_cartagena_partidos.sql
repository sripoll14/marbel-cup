-- YA EJECUTADO el 3 dic. Se guarda como copia: no hace falta volver a ejecutarlo.
-- =====================================================================
-- Marbel Football Cup Cartagena · domingo 6 de diciembre
-- Equipos, grupos y partidos de Benjamín 1º año (mañana) y 2º año (tarde),
-- tal cual los horarios oficiales.
--
-- ANTES: sube el proyecto marbel-cup-cartagena.json desde
-- Panel → Torneos → «Nuevo torneo (subir proyecto)».
--
-- Qué hace:
--   · Crea los clubes que no existan (los que ya existen los reutiliza):
--     Real Murcia C.F. A y B, Selección Murciana Blanca, Roja y Azul…
--   · Los apunta al torneo y los mete en su grupo (A o B) de cada categoría.
--   · Mete los 24 partidos de grupos con su hora y su campo (Campo A / Campo B).
--   · Deja preparadas las semifinales (1ºA–2ºB y 1ºB–2ºA), el 3er y 4º puesto
--     y la final, sin equipos todavía: se eligen a mano al acabar los grupos.
--
-- Si algo falla, no cambia nada. Si los grupos ya tienen partidos, se para
-- para no duplicarlos.
-- =====================================================================

create or replace function pg_temp.equipo(p_base text, p_letra text default null)
returns uuid language plpgsql as $$
declare
  v_id uuid; v_club uuid;
  v_nombre text := p_base || coalesce(' ' || p_letra, '');
begin
  select id into v_id from public.equipos where lower(nombre) = lower(v_nombre);
  if v_id is not null then return v_id; end if;

  if p_letra is null then
    insert into public.equipos (nombre) values (p_base) returning id into v_id;
    return v_id;
  end if;

  select id into v_club from public.equipos
   where lower(nombre_base) = lower(p_base) and club_id is null
   order by creado limit 1;
  if v_club is null then
    -- El club no existe: se crea ya con su letra («Real Murcia A»)
    insert into public.equipos (nombre, letra) values (p_base, p_letra) returning id into v_id;
  else
    -- Otro equipo del mismo club: copia nombre, escudo y localidad
    insert into public.equipos (club_id, letra, nombre) values (v_club, p_letra, v_nombre) returning id into v_id;
  end if;
  return v_id;
end $$;

create or replace function pg_temp.categoria(p_anio text) returns uuid
language plpgsql as $$
declare v_id uuid; v_lista text;
begin
  select id into v_id from public.categorias
   where not femenina and nombre ilike 'benjam%' and nombre like '%' || p_anio || '%'
   order by orden limit 1;
  if v_id is null then
    select string_agg(nombre, ', ' order by orden) into v_lista from public.categorias;
    raise exception 'No encuentro la categoría Benjamín % año. Las que hay: %', p_anio, v_lista;
  end if;
  return v_id;
end $$;

create or replace function pg_temp.liga(p_torneo uuid, p_cat uuid, p_grupo text) returns uuid
language plpgsql as $$
declare v_id uuid;
begin
  select id into v_id from public.ligas
   where torneo_id = p_torneo and categoria_id = p_cat and nivel_id = 'medio' and grupo = p_grupo;
  if v_id is null then
    insert into public.ligas (torneo_id, categoria_id, nivel_id, grupo)
    values (p_torneo, p_cat, 'medio', p_grupo) returning id into v_id;
  end if;
  return v_id;
end $$;

do $$
declare
  t uuid; s uuid;
  cat1 uuid; cat2 uuid;
  m_a uuid; m_b uuid; t_a uuid; t_b uuid;   -- grupos A y B de mañana (1º) y tarde (2º)
  dia constant text := '2026-12-06 ';
  -- [hora, campo, local, letra, visitante, letra, grupo, jornada]
  partidos text[][] := array[
    -- Benjamín 1º año · mañana
    ['09:00','Campo A','Selección Murciana','Blanca','E.F. Santa Ana - Cartagena',null,'mA','1'],
    ['09:00','Campo B','Real Murcia C.F.','B','Deportiva Minera',null,'mA','1'],
    ['09:30','Campo A','Selección Murciana','Roja','Lorca C.F.B.',null,'mB','1'],
    ['09:30','Campo B','Dream Soccer Academy',null,'Real Murcia C.F.','A','mB','1'],
    ['10:00','Campo A','E.F. Santa Ana - Cartagena',null,'Deportiva Minera',null,'mA','2'],
    ['10:00','Campo B','Selección Murciana','Blanca','Real Murcia C.F.','B','mA','2'],
    ['10:30','Campo A','Lorca C.F.B.',null,'Real Murcia C.F.','A','mB','2'],
    ['10:30','Campo B','Selección Murciana','Roja','Dream Soccer Academy',null,'mB','2'],
    ['11:00','Campo A','E.F. Santa Ana - Cartagena',null,'Real Murcia C.F.','B','mA','3'],
    ['11:00','Campo B','Deportiva Minera',null,'Selección Murciana','Blanca','mA','3'],
    ['11:30','Campo A','Lorca C.F.B.',null,'Dream Soccer Academy',null,'mB','3'],
    ['11:30','Campo B','Real Murcia C.F.','A','Selección Murciana','Roja','mB','3'],
    -- Benjamín 2º año · tarde
    ['16:00','Campo A','Ranero Club de Fútbol',null,'Selección Murciana','Azul','tA','1'],
    ['16:00','Campo B','Catral Castrum C.F.',null,'E.F. Santa Ana - Cartagena',null,'tA','1'],
    ['16:30','Campo A','Dream Soccer Academy',null,'Academia Afán',null,'tB','1'],
    ['16:30','Campo B','Kelme C.F.',null,'Real Murcia C.F.','A','tB','1'],
    ['17:00','Campo A','Selección Murciana','Azul','E.F. Santa Ana - Cartagena',null,'tA','2'],
    ['17:00','Campo B','Ranero Club de Fútbol',null,'Catral Castrum C.F.',null,'tA','2'],
    ['17:30','Campo A','Academia Afán',null,'Real Murcia C.F.','A','tB','2'],
    ['17:30','Campo B','Dream Soccer Academy',null,'Kelme C.F.',null,'tB','2'],
    ['18:00','Campo A','Selección Murciana','Azul','Catral Castrum C.F.',null,'tA','3'],
    ['18:00','Campo B','E.F. Santa Ana - Cartagena',null,'Ranero Club de Fútbol',null,'tA','3'],
    ['18:30','Campo A','Academia Afán',null,'Kelme C.F.',null,'tB','3'],
    ['18:30','Campo B','Real Murcia C.F.','A','Dream Soccer Academy',null,'tB','3']
  ];
  p text[]; v_liga uuid; v_loc uuid; v_vis uuid;
begin
  select id into t from public.torneos where nombre ilike 'Marbel Football Cup Cartagena%';
  if t is null then
    raise exception 'No encuentro el torneo «Marbel Football Cup Cartagena». Sube antes el proyecto marbel-cup-cartagena.json desde el panel.';
  end if;
  select id into s from public.sedes where nombre = 'Cartagena';
  if s is null then
    raise exception 'No encuentro la sede «Cartagena». Se crea al subir el proyecto marbel-cup-cartagena.json.';
  end if;

  cat1 := pg_temp.categoria('1');
  cat2 := pg_temp.categoria('2');
  m_a := pg_temp.liga(t, cat1, 'A');  m_b := pg_temp.liga(t, cat1, 'B');
  t_a := pg_temp.liga(t, cat2, 'A');  t_b := pg_temp.liga(t, cat2, 'B');

  if exists (select 1 from public.partidos where liga_id in (m_a, m_b, t_a, t_b)) then
    raise exception 'Los grupos de Cartagena ya tienen partidos. Bórralos en el panel antes de volver a ejecutar esto.';
  end if;

  foreach p slice 1 in array partidos loop
    v_liga := case p[7] when 'mA' then m_a when 'mB' then m_b when 'tA' then t_a else t_b end;
    v_loc := pg_temp.equipo(p[3], p[4]);
    v_vis := pg_temp.equipo(p[5], p[6]);

    insert into public.torneo_equipos (torneo_id, equipo_id) values (t, v_loc), (t, v_vis)
      on conflict do nothing;
    insert into public.liga_equipos (liga_id, equipo_id) values (v_liga, v_loc), (v_liga, v_vis)
      on conflict do nothing;
    insert into public.partidos (liga_id, fase, jornada, local_id, visitante_id, sede_id, campo, hora)
    values (v_liga, 'liga', p[8]::int, v_loc, v_vis, s, p[2], (dia || p[1] || '+01')::timestamptz);
  end loop;

  -- Fase final conjunta de cada categoría (se guarda en el grupo A; el B apunta a él)
  insert into public.partidos (liga_id, fase, jornada, local_id, visitante_id, sede_id, campo, hora) values
    (m_a, 'semifinal',     1, null, null, s, 'Campo A', (dia || '12:15+01')::timestamptz),
    (m_a, 'semifinal',     2, null, null, s, 'Campo B', (dia || '12:15+01')::timestamptz),
    (m_a, 'tercer_puesto', 1, null, null, s, 'Campo A', (dia || '13:15+01')::timestamptz),
    (m_a, 'final',         1, null, null, s, 'Campo B', (dia || '13:15+01')::timestamptz),
    (t_a, 'semifinal',     1, null, null, s, 'Campo A', (dia || '19:15+01')::timestamptz),
    (t_a, 'semifinal',     2, null, null, s, 'Campo B', (dia || '19:15+01')::timestamptz),
    (t_a, 'tercer_puesto', 1, null, null, s, 'Campo A', (dia || '20:15+01')::timestamptz),
    (t_a, 'final',         1, null, null, s, 'Campo B', (dia || '20:15+01')::timestamptz);
  update public.ligas set final_en = m_a where id = m_b;
  update public.ligas set final_en = t_a where id = t_b;
end $$;

-- Comprobación: tiene que salir 4 grupos · 13 equipos (Dream Soccer, Santa Ana y Real Murcia A juegan mañana y tarde) · 24 partidos de grupos · 8 de fase final
select
  (select count(*) from public.ligas l join public.torneos t on t.id = l.torneo_id
    where t.nombre ilike 'Marbel Football Cup Cartagena%') as grupos,
  (select count(*) from public.torneo_equipos te join public.torneos t on t.id = te.torneo_id
    where t.nombre ilike 'Marbel Football Cup Cartagena%') as equipos,
  (select count(*) filter (where p.fase = 'liga') from public.partidos p join public.ligas l on l.id = p.liga_id
    join public.torneos t on t.id = l.torneo_id where t.nombre ilike 'Marbel Football Cup Cartagena%') as partidos_grupos,
  (select count(*) filter (where p.fase <> 'liga') from public.partidos p join public.ligas l on l.id = p.liga_id
    join public.torneos t on t.id = l.torneo_id where t.nombre ilike 'Marbel Football Cup Cartagena%') as fase_final;
