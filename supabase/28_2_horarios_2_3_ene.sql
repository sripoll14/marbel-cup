-- =====================================================================
-- 28_2 · Horarios del sábado 2 y domingo 3 de enero · IV Torneo Navideño 26-27
--
-- Parte 2 de 2. La parte 1 (28_1) tiene el sábado 26 y el domingo 27 de diciembre.
-- Se pueden ejecutar en cualquier orden: cada una solo mira sus días.
--
-- Copiados de los 11 carteles de esos días. Crea 180 partidos de liga y
-- 54 de fase final (semifinales, consolación, 3er puesto y final):
-- 234 en total.
--
-- CÓMO ESTÁ HECHO
--   · Cada partido es una línea «select pg_temp.partido(...)» con, en este
--     orden: categoría, nivel, grupo, jornada, día, hora, sede, campo,
--     equipo local y equipo visitante. Encima de cada una hay un comentario
--     con el número de partido, la hora, el campo, el grupo y quién juega.
--   · Los equipos se buscan por su nombre DENTRO de su grupo. Si un nombre
--     no está en ese grupo, el SQL se para con un error que dice cuál es y
--     NO se guarda nada (va todo dentro de begin … commit).
--   · Los nombres son los de la web. Cuando en el cartel salen de otra
--     forma («Inter. Football Perf. Group-B», «Cartagena F.C.»…) lo pone
--     al lado, entre paréntesis.
--   · La jornada es solo el número que sale en «J1 de 5». Estos horarios no
--     van por jornadas cerradas, así que se ha repartido para que ningún
--     equipo juegue dos veces en la misma jornada y siguiendo la hora lo
--     más posible.
--   · Fase final: semifinales 1º A – 2º B y 1º B – 2º A; consolación
--     3º A – 4º B y 3º B – 4º A (solo donde el cartel la tiene). Se crean SIN
--     equipos: al acabar la liga se ponen desde Panel → Partidos y
--     resultados → «Cambiar equipos». La final y el 3er puesto se rellenan
--     solos cuando acaban las semifinales. Los dos grupos de cada categoría
--     comparten la fase final (se guarda en el grupo A).
--   · Infantil juega a la vez en dos sedes: el «Campo A» del cartel es una
--     sede y el «Campo B» la otra. Se guarda así, con esos nombres de campo.
--
-- ANTES DE EJECUTARLO
--   · Se ha comprobado con los equipos y grupos que hay ahora en la web
--     (18 dic): todos los equipos están en su grupo, cada grupo tiene su
--     liguilla completa (todos contra todos, una vez), ningún equipo juega
--     dos partidos a la vez y no hay dos partidos en el mismo campo a la
--     misma hora.
--   · Si ya hay algún partido del torneo en estos días, se para sin hacer
--     nada (para no duplicarlos). Para volver a ejecutarlo, borra antes los
--     partidos de estos días con el bloque «PARA BORRARLOS» de abajo (no
--     toca los de los otros días).
--
-- ÍNDICE (en el mismo orden que más abajo)
--   Sábado 2 ene    Alevín 1º año · Iniciación                20 de liga + 4 de fase final
--   Sábado 2 ene    Alevín 1º año · Medio                     12 de liga + 6 de fase final
--   Sábado 2 ene    Alevín 1º año · Élite                     20 de liga + 4 de fase final
--   Sábado 2 ene    Alevín 2º año · Iniciación                20 de liga + 4 de fase final
--   Sábado 2 ene    Alevín 2º año · Medio                     12 de liga + 6 de fase final
--   Sábado 2 ene    Alevín 2º año · Élite                     20 de liga + 4 de fase final
--   Domingo 3 ene   Benjamín 1º año · Iniciación              12 de liga + 6 de fase final
--   Domingo 3 ene   Benjamín 1º año · Élite                   12 de liga + 6 de fase final
--   Domingo 3 ene   Benjamín 2º año · Iniciación              12 de liga + 6 de fase final
--   Domingo 3 ene   Benjamín 2º año · Élite                   20 de liga + 4 de fase final
--   Domingo 3 ene   Infantil F11 · Medio - Élite              20 de liga + 4 de fase final
-- =====================================================================

-- PARA BORRARLOS (solo si hay que volver a ejecutar este SQL; quita los
-- dos guiones de cada línea, ejecútalo solo y luego ejecuta el SQL entero):
-- update ligas set final_en = null where torneo_id = '94a7b901-4bae-4337-99a0-fb57c35a398b' and final_en in (select liga_id from partidos where (hora at time zone 'Europe/Madrid')::date in ('2027-01-02', '2027-01-03'));
-- delete from partidos where liga_id in (select id from ligas where torneo_id = '94a7b901-4bae-4337-99a0-fb57c35a398b') and (hora at time zone 'Europe/Madrid')::date in ('2027-01-02', '2027-01-03');

begin;

-- ---------------------------------------------------------------------
-- 1. Comprobar que aún no hay partidos del torneo en estos días
-- ---------------------------------------------------------------------
do $$
begin
  if exists (select 1 from partidos p join ligas l on l.id = p.liga_id
              where l.torneo_id = '94a7b901-4bae-4337-99a0-fb57c35a398b'
                and (p.hora at time zone 'Europe/Madrid')::date in ('2027-01-02', '2027-01-03')) then
    raise exception 'Ya hay partidos del IV Torneo Navideño en estos días (Sábado 2 ene, Domingo 3 ene). Bórralos antes (bloque PARA BORRARLOS).';
  end if;
end $$;

-- ---------------------------------------------------------------------
-- 2. Campo C en Granja de Rocamora y en Rafal
--    Los carteles usan tres campos (A, B y C) en Granja (Prebenjamín 2º
--    Medio el 27 dic y Alevín Élite el 2 ene) y en Rafal (Benjamín Medio el
--    26 dic). Esas dos sedes solo tenían Campo A y Campo B. Va en el 28_1 y
--    en el 28_2: si ya se puso, no cambia nada. Bigastro y Albatera igual.
-- ---------------------------------------------------------------------
update sedes set campos = array['Campo A', 'Campo B', 'Campo C']
 where nombre in ('Granja de Rocamora', 'Rafal');

-- ---------------------------------------------------------------------
-- 3. Ayudas (pg_temp: solo existen mientras se ejecuta este SQL; no se
--    quedan guardadas en la base de datos)
-- ---------------------------------------------------------------------

-- Liga (grupo) de una categoría y nivel de este torneo. p_grupo null = grupo único.
create function pg_temp.liga(p_cat text, p_nivel text, p_grupo text) returns uuid
language plpgsql as $$
declare r uuid; n int;
begin
  select count(*), min(l.id::text)::uuid into n, r
    from ligas l join categorias c on c.id = l.categoria_id
   where l.torneo_id = '94a7b901-4bae-4337-99a0-fb57c35a398b' and c.nombre = p_cat and l.nivel_id = p_nivel
     and l.grupo is not distinct from p_grupo;
  if n <> 1 then
    raise exception 'No encuentro la liga: % · % · %', p_cat, p_nivel, coalesce('grupo ' || p_grupo, 'grupo único');
  end if;
  return r;
end $$;

-- Equipo de una liga, por su nombre
create function pg_temp.equipo(p_liga uuid, p_nombre text) returns uuid
language plpgsql as $$
declare r uuid; n int;
begin
  select count(*), min(e.id::text)::uuid into n, r
    from liga_equipos le join equipos e on e.id = le.equipo_id
   where le.liga_id = p_liga and e.nombre = p_nombre;
  if n <> 1 then
    raise exception 'El equipo «%» no está en ese grupo (liga %)', p_nombre, p_liga;
  end if;
  return r;
end $$;

-- Sede por su nombre
create function pg_temp.sede(p_nombre text) returns uuid
language plpgsql as $$
declare r uuid;
begin
  select id into r from sedes where nombre = p_nombre;
  if r is null then raise exception 'No encuentro la sede «%»', p_nombre; end if;
  return r;
end $$;

-- Un partido de liga. La hora es la de España.
create function pg_temp.partido(p_cat text, p_nivel text, p_grupo text, p_jornada int,
  p_dia date, p_hora time, p_sede text, p_campo text, p_local text, p_visitante text) returns void
language plpgsql as $$
declare l uuid := pg_temp.liga(p_cat, p_nivel, p_grupo);
begin
  insert into partidos (liga_id, fase, jornada, local_id, visitante_id, sede_id, campo, hora)
  values (l, 'liga', p_jornada, pg_temp.equipo(l, p_local), pg_temp.equipo(l, p_visitante),
          pg_temp.sede(p_sede), p_campo, (p_dia + p_hora) at time zone 'Europe/Madrid');
end $$;

-- Un partido de fase final, sin equipos. Se guarda en el grupo A (o en el
-- grupo único si no hay grupos).
create function pg_temp.cruce(p_cat text, p_nivel text, p_fase text, p_jornada int,
  p_dia date, p_hora time, p_sede text, p_campo text) returns void
language plpgsql as $$
declare l uuid;
begin
  select coalesce(
    (select l2.id from ligas l2 join categorias c on c.id = l2.categoria_id
      where l2.torneo_id = '94a7b901-4bae-4337-99a0-fb57c35a398b' and c.nombre = p_cat and l2.nivel_id = p_nivel and l2.grupo = 'A'),
    pg_temp.liga(p_cat, p_nivel, null)) into l;
  insert into partidos (liga_id, fase, jornada, local_id, visitante_id, sede_id, campo, hora)
  values (l, p_fase::fase_partido, p_jornada, null, null,
          pg_temp.sede(p_sede), p_campo, (p_dia + p_hora) at time zone 'Europe/Madrid');
end $$;

-- El grupo B usa la fase final guardada en el grupo A
create function pg_temp.unir_grupos(p_cat text, p_nivel text) returns void
language plpgsql as $$
declare a uuid := pg_temp.liga(p_cat, p_nivel, 'A');
begin
  update ligas set final_en = a
   where id = pg_temp.liga(p_cat, p_nivel, 'B');
end $$;

-- ---------------------------------------------------------------------
-- 4. Los partidos, categoría por categoría (por día y hora)
-- ---------------------------------------------------------------------

-- ════════════════════════════════════════════════════════════════════════════
-- ALEVÍN 1º AÑO · NIVEL INICIACIÓN
-- Sábado 2 de enero · por la mañana · Sede: Bigastro
-- Grupo A (5 equipos): Bigastro CF, Granja de Rocamora CF A, Kelme CF, SCD Intangco, UE Crevillent
-- Grupo B (5 equipos): CF Rafal, EFB Puente Tocinos, Gimnástic CF San Vicent, Granja de Rocamora CF B, Peñaraval CF
-- 20 partidos de liga (de 30 en 30 minutos) + 4 de fase final · Entrega de trofeos: 14:00 h
-- ════════════════════════════════════════════════════════════════════════════

-- ── Liga ──
-- #169 · Partido 1 de 20 · 09:00 · Campo A · Grupo A · Jornada 1
--      Bigastro CF  contra  Granja de Rocamora CF A   («Granja de Rocamora CF – A» en el cartel)
select pg_temp.partido('Alevín 1º año', 'iniciacion', 'A', 1, '2027-01-02', '09:00', 'Bigastro', 'Campo A', 'Bigastro CF', 'Granja de Rocamora CF A');
-- #170 · Partido 2 de 20 · 09:00 · Campo B · Grupo B · Jornada 1
--      CF Rafal  contra  Gimnástic CF San Vicent   («Gimnàstic CF San Vicent» en el cartel)
select pg_temp.partido('Alevín 1º año', 'iniciacion', 'B', 1, '2027-01-02', '09:00', 'Bigastro', 'Campo B', 'CF Rafal', 'Gimnástic CF San Vicent');
-- #171 · Partido 3 de 20 · 09:00 · Campo C · Grupo B · Jornada 1
--      Granja de Rocamora CF B  contra  Peñaraval CF   («Granja de Rocamora CF – B» en el cartel)
select pg_temp.partido('Alevín 1º año', 'iniciacion', 'B', 1, '2027-01-02', '09:00', 'Bigastro', 'Campo C', 'Granja de Rocamora CF B', 'Peñaraval CF');
-- #172 · Partido 4 de 20 · 09:30 · Campo A · Grupo A · Jornada 2
--      Granja de Rocamora CF A  contra  Kelme CF   («Granja de Rocamora CF – A» en el cartel)
select pg_temp.partido('Alevín 1º año', 'iniciacion', 'A', 2, '2027-01-02', '09:30', 'Bigastro', 'Campo A', 'Granja de Rocamora CF A', 'Kelme CF');
-- #173 · Partido 5 de 20 · 09:30 · Campo B · Grupo A · Jornada 1
--      SCD Intangco  contra  UE Crevillent
select pg_temp.partido('Alevín 1º año', 'iniciacion', 'A', 1, '2027-01-02', '09:30', 'Bigastro', 'Campo B', 'SCD Intangco', 'UE Crevillent');
-- #174 · Partido 6 de 20 · 09:30 · Campo C · Grupo B · Jornada 2
--      EFB Puente Tocinos  contra  Granja de Rocamora CF B   («Granja de Rocamora CF – B» en el cartel)
select pg_temp.partido('Alevín 1º año', 'iniciacion', 'B', 2, '2027-01-02', '09:30', 'Bigastro', 'Campo C', 'EFB Puente Tocinos', 'Granja de Rocamora CF B');
-- #175 · Partido 7 de 20 · 10:00 · Campo A · Grupo B · Jornada 2
--      Gimnástic CF San Vicent  contra  Peñaraval CF   («Gimnàstic CF San Vicent» en el cartel)
select pg_temp.partido('Alevín 1º año', 'iniciacion', 'B', 2, '2027-01-02', '10:00', 'Bigastro', 'Campo A', 'Gimnástic CF San Vicent', 'Peñaraval CF');
-- #176 · Partido 8 de 20 · 10:00 · Campo B · Grupo A · Jornada 2
--      UE Crevillent  contra  Bigastro CF
select pg_temp.partido('Alevín 1º año', 'iniciacion', 'A', 2, '2027-01-02', '10:00', 'Bigastro', 'Campo B', 'UE Crevillent', 'Bigastro CF');
-- #177 · Partido 9 de 20 · 10:00 · Campo C · Grupo B · Jornada 3
--      CF Rafal  contra  EFB Puente Tocinos
select pg_temp.partido('Alevín 1º año', 'iniciacion', 'B', 3, '2027-01-02', '10:00', 'Bigastro', 'Campo C', 'CF Rafal', 'EFB Puente Tocinos');
-- #178 · Partido 10 de 20 · 10:30 · Campo A · Grupo A · Jornada 3
--      Granja de Rocamora CF A  contra  SCD Intangco   («Granja de Rocamora CF – A» en el cartel)
select pg_temp.partido('Alevín 1º año', 'iniciacion', 'A', 3, '2027-01-02', '10:30', 'Bigastro', 'Campo A', 'Granja de Rocamora CF A', 'SCD Intangco');
-- #179 · Partido 11 de 20 · 10:30 · Campo B · Grupo A · Jornada 3
--      Bigastro CF  contra  Kelme CF
select pg_temp.partido('Alevín 1º año', 'iniciacion', 'A', 3, '2027-01-02', '10:30', 'Bigastro', 'Campo B', 'Bigastro CF', 'Kelme CF');
-- #180 · Partido 12 de 20 · 10:30 · Campo C · Grupo B · Jornada 4
--      Granja de Rocamora CF B  contra  CF Rafal   («Granja de Rocamora CF – B» en el cartel)
select pg_temp.partido('Alevín 1º año', 'iniciacion', 'B', 4, '2027-01-02', '10:30', 'Bigastro', 'Campo C', 'Granja de Rocamora CF B', 'CF Rafal');
-- #181 · Partido 13 de 20 · 11:00 · Campo A · Grupo B · Jornada 4
--      Peñaraval CF  contra  EFB Puente Tocinos
select pg_temp.partido('Alevín 1º año', 'iniciacion', 'B', 4, '2027-01-02', '11:00', 'Bigastro', 'Campo A', 'Peñaraval CF', 'EFB Puente Tocinos');
-- #182 · Partido 14 de 20 · 11:00 · Campo B · Grupo A · Jornada 4
--      Kelme CF  contra  UE Crevillent
select pg_temp.partido('Alevín 1º año', 'iniciacion', 'A', 4, '2027-01-02', '11:00', 'Bigastro', 'Campo B', 'Kelme CF', 'UE Crevillent');
-- #183 · Partido 15 de 20 · 11:30 · Campo A · Grupo B · Jornada 5
--      Peñaraval CF  contra  CF Rafal
select pg_temp.partido('Alevín 1º año', 'iniciacion', 'B', 5, '2027-01-02', '11:30', 'Bigastro', 'Campo A', 'Peñaraval CF', 'CF Rafal');
-- #184 · Partido 16 de 20 · 11:30 · Campo B · Grupo B · Jornada 3
--      Gimnástic CF San Vicent  contra  Granja de Rocamora CF B   («Gimnàstic CF San Vicent» en el cartel; «Granja de Rocamora CF – B» en el cartel)
select pg_temp.partido('Alevín 1º año', 'iniciacion', 'B', 3, '2027-01-02', '11:30', 'Bigastro', 'Campo B', 'Gimnástic CF San Vicent', 'Granja de Rocamora CF B');
-- #185 · Partido 17 de 20 · 11:30 · Campo C · Grupo A · Jornada 4
--      SCD Intangco  contra  Bigastro CF
select pg_temp.partido('Alevín 1º año', 'iniciacion', 'A', 4, '2027-01-02', '11:30', 'Bigastro', 'Campo C', 'SCD Intangco', 'Bigastro CF');
-- #186 · Partido 18 de 20 · 12:00 · Campo A · Grupo A · Jornada 5
--      UE Crevillent  contra  Granja de Rocamora CF A   («Granja de Rocamora CF – A» en el cartel)
select pg_temp.partido('Alevín 1º año', 'iniciacion', 'A', 5, '2027-01-02', '12:00', 'Bigastro', 'Campo A', 'UE Crevillent', 'Granja de Rocamora CF A');
-- #187 · Partido 19 de 20 · 12:00 · Campo B · Grupo B · Jornada 5
--      EFB Puente Tocinos  contra  Gimnástic CF San Vicent   («Gimnàstic CF San Vicent» en el cartel)
select pg_temp.partido('Alevín 1º año', 'iniciacion', 'B', 5, '2027-01-02', '12:00', 'Bigastro', 'Campo B', 'EFB Puente Tocinos', 'Gimnástic CF San Vicent');
-- #188 · Partido 20 de 20 · 12:00 · Campo C · Grupo A · Jornada 5
--      Kelme CF  contra  SCD Intangco
select pg_temp.partido('Alevín 1º año', 'iniciacion', 'A', 5, '2027-01-02', '12:00', 'Bigastro', 'Campo C', 'Kelme CF', 'SCD Intangco');

-- ── Fase final (los equipos se ponen después, a mano, con «Cambiar equipos»; 
--    la final y el 3er puesto se rellenan solos al acabar las semifinales) ──
-- #189 · 12:45 · Campo A (Bigastro) · Semifinal 1 · 1º A contra 2º B
select pg_temp.cruce('Alevín 1º año', 'iniciacion', 'semifinal', 1, '2027-01-02', '12:45', 'Bigastro', 'Campo A');
-- #190 · 12:45 · Campo B (Bigastro) · Semifinal 2 · 1º B contra 2º A
select pg_temp.cruce('Alevín 1º año', 'iniciacion', 'semifinal', 2, '2027-01-02', '12:45', 'Bigastro', 'Campo B');
-- #191 · 13:15 · Campo A (Bigastro) · 3er y 4º puesto · perdedores de las semifinales
select pg_temp.cruce('Alevín 1º año', 'iniciacion', 'tercer_puesto', 1, '2027-01-02', '13:15', 'Bigastro', 'Campo A');
-- #192 · 13:15 · Campo B (Bigastro) · GRAN FINAL · ganadores de las semifinales
select pg_temp.cruce('Alevín 1º año', 'iniciacion', 'final', 1, '2027-01-02', '13:15', 'Bigastro', 'Campo B');
-- Los dos grupos comparten esta fase final (se guarda en el grupo A y el grupo B apunta a él)
select pg_temp.unir_grupos('Alevín 1º año', 'iniciacion');

-- ════════════════════════════════════════════════════════════════════════════
-- ALEVÍN 1º AÑO · NIVEL MEDIO
-- Sábado 2 de enero · por la mañana · Sede: Albatera
-- Grupo A (4 equipos): Celtic Elche CF, Club Costa City A, Elda Unión CF, Lacross Babel CF
-- Grupo B (4 equipos): Club Costa City B, Novelda Unión CF, Racing Playa San Juan CD, UE Crevillent
-- 12 partidos de liga (de 30 en 30 minutos) + 6 de fase final · Entrega de trofeos: 14:00 h
-- ════════════════════════════════════════════════════════════════════════════

-- ── Liga ──
-- #193 · Partido 1 de 12 · 09:00 · Campo A · Grupo B · Jornada 1
--      Novelda Unión CF  contra  Club Costa City B   («Club Costa City – B» en el cartel)
select pg_temp.partido('Alevín 1º año', 'medio', 'B', 1, '2027-01-02', '09:00', 'Albatera', 'Campo A', 'Novelda Unión CF', 'Club Costa City B');
-- #194 · Partido 2 de 12 · 09:00 · Campo B · Grupo B · Jornada 1
--      Racing Playa San Juan CD  contra  UE Crevillent
select pg_temp.partido('Alevín 1º año', 'medio', 'B', 1, '2027-01-02', '09:00', 'Albatera', 'Campo B', 'Racing Playa San Juan CD', 'UE Crevillent');
-- #195 · Partido 3 de 12 · 09:30 · Campo A · Grupo A · Jornada 1
--      Celtic Elche CF  contra  Club Costa City A   («Club Costa City – A» en el cartel)
select pg_temp.partido('Alevín 1º año', 'medio', 'A', 1, '2027-01-02', '09:30', 'Albatera', 'Campo A', 'Celtic Elche CF', 'Club Costa City A');
-- #196 · Partido 4 de 12 · 09:30 · Campo B · Grupo A · Jornada 1
--      Elda Unión CF  contra  Lacross Babel CF
select pg_temp.partido('Alevín 1º año', 'medio', 'A', 1, '2027-01-02', '09:30', 'Albatera', 'Campo B', 'Elda Unión CF', 'Lacross Babel CF');
-- #197 · Partido 5 de 12 · 10:00 · Campo A · Grupo B · Jornada 2
--      Club Costa City B  contra  Racing Playa San Juan CD   («Club Costa City – B» en el cartel)
select pg_temp.partido('Alevín 1º año', 'medio', 'B', 2, '2027-01-02', '10:00', 'Albatera', 'Campo A', 'Club Costa City B', 'Racing Playa San Juan CD');
-- #198 · Partido 6 de 12 · 10:00 · Campo B · Grupo B · Jornada 2
--      UE Crevillent  contra  Novelda Unión CF
select pg_temp.partido('Alevín 1º año', 'medio', 'B', 2, '2027-01-02', '10:00', 'Albatera', 'Campo B', 'UE Crevillent', 'Novelda Unión CF');
-- #199 · Partido 7 de 12 · 10:30 · Campo A · Grupo A · Jornada 2
--      Celtic Elche CF  contra  Elda Unión CF
select pg_temp.partido('Alevín 1º año', 'medio', 'A', 2, '2027-01-02', '10:30', 'Albatera', 'Campo A', 'Celtic Elche CF', 'Elda Unión CF');
-- #200 · Partido 8 de 12 · 10:30 · Campo B · Grupo A · Jornada 2
--      Club Costa City A  contra  Lacross Babel CF   («Club Costa City – A» en el cartel)
select pg_temp.partido('Alevín 1º año', 'medio', 'A', 2, '2027-01-02', '10:30', 'Albatera', 'Campo B', 'Club Costa City A', 'Lacross Babel CF');
-- #201 · Partido 9 de 12 · 11:00 · Campo A · Grupo B · Jornada 3
--      Novelda Unión CF  contra  Racing Playa San Juan CD
select pg_temp.partido('Alevín 1º año', 'medio', 'B', 3, '2027-01-02', '11:00', 'Albatera', 'Campo A', 'Novelda Unión CF', 'Racing Playa San Juan CD');
-- #202 · Partido 10 de 12 · 11:00 · Campo B · Grupo B · Jornada 3
--      Club Costa City B  contra  UE Crevillent   («Club Costa City – B» en el cartel)
select pg_temp.partido('Alevín 1º año', 'medio', 'B', 3, '2027-01-02', '11:00', 'Albatera', 'Campo B', 'Club Costa City B', 'UE Crevillent');
-- #203 · Partido 11 de 12 · 11:30 · Campo A · Grupo A · Jornada 3
--      Lacross Babel CF  contra  Celtic Elche CF
select pg_temp.partido('Alevín 1º año', 'medio', 'A', 3, '2027-01-02', '11:30', 'Albatera', 'Campo A', 'Lacross Babel CF', 'Celtic Elche CF');
-- #204 · Partido 12 de 12 · 11:30 · Campo B · Grupo A · Jornada 3
--      Club Costa City A  contra  Elda Unión CF   («Club Costa City – A» en el cartel)
select pg_temp.partido('Alevín 1º año', 'medio', 'A', 3, '2027-01-02', '11:30', 'Albatera', 'Campo B', 'Club Costa City A', 'Elda Unión CF');

-- ── Fase final (los equipos se ponen después, a mano, con «Cambiar equipos»; 
--    la final y el 3er puesto se rellenan solos al acabar las semifinales) ──
-- #205 · 12:30 · Campo A (Albatera) · Semifinal 1 · 1º A contra 2º B
select pg_temp.cruce('Alevín 1º año', 'medio', 'semifinal', 1, '2027-01-02', '12:30', 'Albatera', 'Campo A');
-- #206 · 12:30 · Campo B (Albatera) · Semifinal 2 · 1º B contra 2º A
select pg_temp.cruce('Alevín 1º año', 'medio', 'semifinal', 2, '2027-01-02', '12:30', 'Albatera', 'Campo B');
-- #207 · 13:00 · Campo A (Albatera) · Consolación 1 · 3º A contra 4º B
select pg_temp.cruce('Alevín 1º año', 'medio', 'consolacion', 1, '2027-01-02', '13:00', 'Albatera', 'Campo A');
-- #208 · 13:00 · Campo B (Albatera) · Consolación 2 · 3º B contra 4º A
select pg_temp.cruce('Alevín 1º año', 'medio', 'consolacion', 2, '2027-01-02', '13:00', 'Albatera', 'Campo B');
-- #209 · 13:30 · Campo A (Albatera) · 3er y 4º puesto · perdedores de las semifinales
select pg_temp.cruce('Alevín 1º año', 'medio', 'tercer_puesto', 1, '2027-01-02', '13:30', 'Albatera', 'Campo A');
-- #210 · 13:30 · Campo B (Albatera) · GRAN FINAL · ganadores de las semifinales
select pg_temp.cruce('Alevín 1º año', 'medio', 'final', 1, '2027-01-02', '13:30', 'Albatera', 'Campo B');
-- Los dos grupos comparten esta fase final (se guarda en el grupo A y el grupo B apunta a él)
select pg_temp.unir_grupos('Alevín 1º año', 'medio');

-- ════════════════════════════════════════════════════════════════════════════
-- ALEVÍN 1º AÑO · NIVEL ÉLITE
-- Sábado 2 de enero · por la mañana · Sede: Granja de Rocamora
-- Grupo A (5 equipos): CD Polop, Cartagena Promesas Academy, EF Torre Pacheco, Elda Unión CF, FC Cartagena
-- Grupo B (5 equipos): CFO Sant Joan, Elite Football Performance Group, FC Cartagena SAD, Kelme CF, Racing Playa San Juan CD
-- 20 partidos de liga (de 30 en 30 minutos) + 4 de fase final · Entrega de trofeos: 14:00 h
-- ════════════════════════════════════════════════════════════════════════════

-- ── Liga ──
-- #211 · Partido 1 de 20 · 09:00 · Campo A · Grupo B · Jornada 2
--      Kelme CF  contra  Racing Playa San Juan CD
select pg_temp.partido('Alevín 1º año', 'elite', 'B', 2, '2027-01-02', '09:00', 'Granja de Rocamora', 'Campo A', 'Kelme CF', 'Racing Playa San Juan CD');
-- #212 · Partido 2 de 20 · 09:00 · Campo B · Grupo A · Jornada 1
--      EF Torre Pacheco  contra  FC Cartagena   («Cartagena F.C.» en el cartel)
select pg_temp.partido('Alevín 1º año', 'elite', 'A', 1, '2027-01-02', '09:00', 'Granja de Rocamora', 'Campo B', 'EF Torre Pacheco', 'FC Cartagena');
-- #213 · Partido 3 de 20 · 09:00 · Campo C · Grupo B · Jornada 1
--      CFO Sant Joan  contra  FC Cartagena SAD
select pg_temp.partido('Alevín 1º año', 'elite', 'B', 1, '2027-01-02', '09:00', 'Granja de Rocamora', 'Campo C', 'CFO Sant Joan', 'FC Cartagena SAD');
-- #214 · Partido 4 de 20 · 09:30 · Campo A · Grupo B · Jornada 1
--      Racing Playa San Juan CD  contra  Elite Football Performance Group   («Elite Football Perf. Group» en el cartel)
select pg_temp.partido('Alevín 1º año', 'elite', 'B', 1, '2027-01-02', '09:30', 'Granja de Rocamora', 'Campo A', 'Racing Playa San Juan CD', 'Elite Football Performance Group');
-- #215 · Partido 5 de 20 · 09:30 · Campo B · Grupo A · Jornada 2
--      Elda Unión CF  contra  EF Torre Pacheco
select pg_temp.partido('Alevín 1º año', 'elite', 'A', 2, '2027-01-02', '09:30', 'Granja de Rocamora', 'Campo B', 'Elda Unión CF', 'EF Torre Pacheco');
-- #216 · Partido 6 de 20 · 09:30 · Campo C · Grupo A · Jornada 1
--      Cartagena Promesas Academy  contra  CD Polop
select pg_temp.partido('Alevín 1º año', 'elite', 'A', 1, '2027-01-02', '09:30', 'Granja de Rocamora', 'Campo C', 'Cartagena Promesas Academy', 'CD Polop');
-- #217 · Partido 7 de 20 · 10:00 · Campo A · Grupo B · Jornada 2
--      Elite Football Performance Group  contra  CFO Sant Joan   («Elite Football Perf. Group» en el cartel)
select pg_temp.partido('Alevín 1º año', 'elite', 'B', 2, '2027-01-02', '10:00', 'Granja de Rocamora', 'Campo A', 'Elite Football Performance Group', 'CFO Sant Joan');
-- #218 · Partido 8 de 20 · 10:00 · Campo B · Grupo B · Jornada 3
--      FC Cartagena SAD  contra  Kelme CF
select pg_temp.partido('Alevín 1º año', 'elite', 'B', 3, '2027-01-02', '10:00', 'Granja de Rocamora', 'Campo B', 'FC Cartagena SAD', 'Kelme CF');
-- #219 · Partido 9 de 20 · 10:00 · Campo C · Grupo A · Jornada 2
--      FC Cartagena  contra  Cartagena Promesas Academy   («Cartagena F.C.» en el cartel)
select pg_temp.partido('Alevín 1º año', 'elite', 'A', 2, '2027-01-02', '10:00', 'Granja de Rocamora', 'Campo C', 'FC Cartagena', 'Cartagena Promesas Academy');
-- #220 · Partido 10 de 20 · 10:30 · Campo A · Grupo B · Jornada 3
--      CFO Sant Joan  contra  Racing Playa San Juan CD
select pg_temp.partido('Alevín 1º año', 'elite', 'B', 3, '2027-01-02', '10:30', 'Granja de Rocamora', 'Campo A', 'CFO Sant Joan', 'Racing Playa San Juan CD');
-- #221 · Partido 11 de 20 · 10:30 · Campo B · Grupo A · Jornada 3
--      CD Polop  contra  Elda Unión CF
select pg_temp.partido('Alevín 1º año', 'elite', 'A', 3, '2027-01-02', '10:30', 'Granja de Rocamora', 'Campo B', 'CD Polop', 'Elda Unión CF');
-- #222 · Partido 12 de 20 · 11:00 · Campo A · Grupo A · Jornada 3
--      EF Torre Pacheco  contra  Cartagena Promesas Academy
select pg_temp.partido('Alevín 1º año', 'elite', 'A', 3, '2027-01-02', '11:00', 'Granja de Rocamora', 'Campo A', 'EF Torre Pacheco', 'Cartagena Promesas Academy');
-- #223 · Partido 13 de 20 · 11:00 · Campo B · Grupo A · Jornada 4
--      FC Cartagena  contra  CD Polop   («Cartagena F.C.» en el cartel)
select pg_temp.partido('Alevín 1º año', 'elite', 'A', 4, '2027-01-02', '11:00', 'Granja de Rocamora', 'Campo B', 'FC Cartagena', 'CD Polop');
-- #224 · Partido 14 de 20 · 11:00 · Campo C · Grupo B · Jornada 4
--      Elite Football Performance Group  contra  Kelme CF   («Elite Football Perf. Group» en el cartel)
select pg_temp.partido('Alevín 1º año', 'elite', 'B', 4, '2027-01-02', '11:00', 'Granja de Rocamora', 'Campo C', 'Elite Football Performance Group', 'Kelme CF');
-- #225 · Partido 15 de 20 · 11:30 · Campo A · Grupo B · Jornada 4
--      Racing Playa San Juan CD  contra  FC Cartagena SAD
select pg_temp.partido('Alevín 1º año', 'elite', 'B', 4, '2027-01-02', '11:30', 'Granja de Rocamora', 'Campo A', 'Racing Playa San Juan CD', 'FC Cartagena SAD');
-- #226 · Partido 16 de 20 · 11:30 · Campo B · Grupo A · Jornada 5
--      Elda Unión CF  contra  FC Cartagena   («Cartagena F.C.» en el cartel)
select pg_temp.partido('Alevín 1º año', 'elite', 'A', 5, '2027-01-02', '11:30', 'Granja de Rocamora', 'Campo B', 'Elda Unión CF', 'FC Cartagena');
-- #227 · Partido 17 de 20 · 11:30 · Campo C · Grupo B · Jornada 5
--      Kelme CF  contra  CFO Sant Joan
select pg_temp.partido('Alevín 1º año', 'elite', 'B', 5, '2027-01-02', '11:30', 'Granja de Rocamora', 'Campo C', 'Kelme CF', 'CFO Sant Joan');
-- #228 · Partido 18 de 20 · 12:00 · Campo A · Grupo B · Jornada 5
--      FC Cartagena SAD  contra  Elite Football Performance Group   («Elite Football Perf. Group» en el cartel)
select pg_temp.partido('Alevín 1º año', 'elite', 'B', 5, '2027-01-02', '12:00', 'Granja de Rocamora', 'Campo A', 'FC Cartagena SAD', 'Elite Football Performance Group');
-- #229 · Partido 19 de 20 · 12:00 · Campo B · Grupo A · Jornada 4
--      Cartagena Promesas Academy  contra  Elda Unión CF
select pg_temp.partido('Alevín 1º año', 'elite', 'A', 4, '2027-01-02', '12:00', 'Granja de Rocamora', 'Campo B', 'Cartagena Promesas Academy', 'Elda Unión CF');
-- #230 · Partido 20 de 20 · 12:00 · Campo C · Grupo A · Jornada 5
--      CD Polop  contra  EF Torre Pacheco
select pg_temp.partido('Alevín 1º año', 'elite', 'A', 5, '2027-01-02', '12:00', 'Granja de Rocamora', 'Campo C', 'CD Polop', 'EF Torre Pacheco');

-- ── Fase final (los equipos se ponen después, a mano, con «Cambiar equipos»; 
--    la final y el 3er puesto se rellenan solos al acabar las semifinales) ──
-- #231 · 12:45 · Campo A (Granja de Rocamora) · Semifinal 1 · 1º A contra 2º B
select pg_temp.cruce('Alevín 1º año', 'elite', 'semifinal', 1, '2027-01-02', '12:45', 'Granja de Rocamora', 'Campo A');
-- #232 · 12:45 · Campo B (Granja de Rocamora) · Semifinal 2 · 1º B contra 2º A
select pg_temp.cruce('Alevín 1º año', 'elite', 'semifinal', 2, '2027-01-02', '12:45', 'Granja de Rocamora', 'Campo B');
-- #233 · 13:15 · Campo A (Granja de Rocamora) · 3er y 4º puesto · perdedores de las semifinales
select pg_temp.cruce('Alevín 1º año', 'elite', 'tercer_puesto', 1, '2027-01-02', '13:15', 'Granja de Rocamora', 'Campo A');
-- #234 · 13:15 · Campo B (Granja de Rocamora) · GRAN FINAL · ganadores de las semifinales
select pg_temp.cruce('Alevín 1º año', 'elite', 'final', 1, '2027-01-02', '13:15', 'Granja de Rocamora', 'Campo B');
-- Los dos grupos comparten esta fase final (se guarda en el grupo A y el grupo B apunta a él)
select pg_temp.unir_grupos('Alevín 1º año', 'elite');

-- ════════════════════════════════════════════════════════════════════════════
-- ALEVÍN 2º AÑO · NIVEL INICIACIÓN
-- Sábado 2 de enero · por la tarde · Sede: Bigastro
-- Grupo A (5 equipos): CF Rafal, Escuela CAP Ciudad de Murcia, Horus Football Academy, Internacionale Orihuela CD, SCD Intangco
-- Grupo B (5 equipos): Bigastro CF, CF Albatera Sporting, Elite Football Performance Group, Football Cartago, Peñaraval CF
-- 20 partidos de liga (de 30 en 30 minutos) + 4 de fase final · Entrega de trofeos: 21:00 h
-- ════════════════════════════════════════════════════════════════════════════

-- ── Liga ──
-- #235 · Partido 1 de 20 · 16:00 · Campo A · Grupo A · Jornada 1
--      CF Rafal  contra  Escuela CAP Ciudad de Murcia
select pg_temp.partido('Alevín 2º año', 'iniciacion', 'A', 1, '2027-01-02', '16:00', 'Bigastro', 'Campo A', 'CF Rafal', 'Escuela CAP Ciudad de Murcia');
-- #236 · Partido 2 de 20 · 16:00 · Campo B · Grupo B · Jornada 1
--      Bigastro CF  contra  CF Albatera Sporting
select pg_temp.partido('Alevín 2º año', 'iniciacion', 'B', 1, '2027-01-02', '16:00', 'Bigastro', 'Campo B', 'Bigastro CF', 'CF Albatera Sporting');
-- #237 · Partido 3 de 20 · 16:00 · Campo C · Grupo B · Jornada 1
--      Football Cartago  contra  Peñaraval CF
select pg_temp.partido('Alevín 2º año', 'iniciacion', 'B', 1, '2027-01-02', '16:00', 'Bigastro', 'Campo C', 'Football Cartago', 'Peñaraval CF');
-- #238 · Partido 4 de 20 · 16:30 · Campo A · Grupo A · Jornada 2
--      Escuela CAP Ciudad de Murcia  contra  Horus Football Academy
select pg_temp.partido('Alevín 2º año', 'iniciacion', 'A', 2, '2027-01-02', '16:30', 'Bigastro', 'Campo A', 'Escuela CAP Ciudad de Murcia', 'Horus Football Academy');
-- #239 · Partido 5 de 20 · 16:30 · Campo B · Grupo A · Jornada 1
--      Internacionale Orihuela CD  contra  SCD Intangco
select pg_temp.partido('Alevín 2º año', 'iniciacion', 'A', 1, '2027-01-02', '16:30', 'Bigastro', 'Campo B', 'Internacionale Orihuela CD', 'SCD Intangco');
-- #240 · Partido 6 de 20 · 16:30 · Campo C · Grupo B · Jornada 2
--      Elite Football Performance Group  contra  Football Cartago   («Elite Football Perf. Group» en el cartel)
select pg_temp.partido('Alevín 2º año', 'iniciacion', 'B', 2, '2027-01-02', '16:30', 'Bigastro', 'Campo C', 'Elite Football Performance Group', 'Football Cartago');
-- #241 · Partido 7 de 20 · 17:00 · Campo A · Grupo B · Jornada 2
--      CF Albatera Sporting  contra  Peñaraval CF
select pg_temp.partido('Alevín 2º año', 'iniciacion', 'B', 2, '2027-01-02', '17:00', 'Bigastro', 'Campo A', 'CF Albatera Sporting', 'Peñaraval CF');
-- #242 · Partido 8 de 20 · 17:00 · Campo B · Grupo A · Jornada 2
--      SCD Intangco  contra  CF Rafal
select pg_temp.partido('Alevín 2º año', 'iniciacion', 'A', 2, '2027-01-02', '17:00', 'Bigastro', 'Campo B', 'SCD Intangco', 'CF Rafal');
-- #243 · Partido 9 de 20 · 17:00 · Campo C · Grupo B · Jornada 3
--      Bigastro CF  contra  Elite Football Performance Group   («Elite Football Perf. Group» en el cartel)
select pg_temp.partido('Alevín 2º año', 'iniciacion', 'B', 3, '2027-01-02', '17:00', 'Bigastro', 'Campo C', 'Bigastro CF', 'Elite Football Performance Group');
-- #244 · Partido 10 de 20 · 17:30 · Campo A · Grupo A · Jornada 3
--      Escuela CAP Ciudad de Murcia  contra  Internacionale Orihuela CD
select pg_temp.partido('Alevín 2º año', 'iniciacion', 'A', 3, '2027-01-02', '17:30', 'Bigastro', 'Campo A', 'Escuela CAP Ciudad de Murcia', 'Internacionale Orihuela CD');
-- #245 · Partido 11 de 20 · 17:30 · Campo B · Grupo A · Jornada 3
--      CF Rafal  contra  Horus Football Academy
select pg_temp.partido('Alevín 2º año', 'iniciacion', 'A', 3, '2027-01-02', '17:30', 'Bigastro', 'Campo B', 'CF Rafal', 'Horus Football Academy');
-- #246 · Partido 12 de 20 · 17:30 · Campo C · Grupo B · Jornada 4
--      Football Cartago  contra  Bigastro CF
select pg_temp.partido('Alevín 2º año', 'iniciacion', 'B', 4, '2027-01-02', '17:30', 'Bigastro', 'Campo C', 'Football Cartago', 'Bigastro CF');
-- #247 · Partido 13 de 20 · 18:00 · Campo A · Grupo B · Jornada 4
--      Peñaraval CF  contra  Elite Football Performance Group   («Elite Football Perf. Group» en el cartel)
select pg_temp.partido('Alevín 2º año', 'iniciacion', 'B', 4, '2027-01-02', '18:00', 'Bigastro', 'Campo A', 'Peñaraval CF', 'Elite Football Performance Group');
-- #248 · Partido 14 de 20 · 18:00 · Campo B · Grupo A · Jornada 4
--      Horus Football Academy  contra  SCD Intangco
select pg_temp.partido('Alevín 2º año', 'iniciacion', 'A', 4, '2027-01-02', '18:00', 'Bigastro', 'Campo B', 'Horus Football Academy', 'SCD Intangco');
-- #249 · Partido 15 de 20 · 18:30 · Campo A · Grupo B · Jornada 5
--      Peñaraval CF  contra  Bigastro CF
select pg_temp.partido('Alevín 2º año', 'iniciacion', 'B', 5, '2027-01-02', '18:30', 'Bigastro', 'Campo A', 'Peñaraval CF', 'Bigastro CF');
-- #250 · Partido 16 de 20 · 18:30 · Campo B · Grupo B · Jornada 3
--      CF Albatera Sporting  contra  Football Cartago
select pg_temp.partido('Alevín 2º año', 'iniciacion', 'B', 3, '2027-01-02', '18:30', 'Bigastro', 'Campo B', 'CF Albatera Sporting', 'Football Cartago');
-- #251 · Partido 17 de 20 · 18:30 · Campo C · Grupo A · Jornada 4
--      Internacionale Orihuela CD  contra  CF Rafal
select pg_temp.partido('Alevín 2º año', 'iniciacion', 'A', 4, '2027-01-02', '18:30', 'Bigastro', 'Campo C', 'Internacionale Orihuela CD', 'CF Rafal');
-- #252 · Partido 18 de 20 · 19:00 · Campo A · Grupo A · Jornada 5
--      SCD Intangco  contra  Escuela CAP Ciudad de Murcia
select pg_temp.partido('Alevín 2º año', 'iniciacion', 'A', 5, '2027-01-02', '19:00', 'Bigastro', 'Campo A', 'SCD Intangco', 'Escuela CAP Ciudad de Murcia');
-- #253 · Partido 19 de 20 · 19:00 · Campo B · Grupo B · Jornada 5
--      Elite Football Performance Group  contra  CF Albatera Sporting   («Elite Football Perf. Group» en el cartel)
select pg_temp.partido('Alevín 2º año', 'iniciacion', 'B', 5, '2027-01-02', '19:00', 'Bigastro', 'Campo B', 'Elite Football Performance Group', 'CF Albatera Sporting');
-- #254 · Partido 20 de 20 · 19:00 · Campo C · Grupo A · Jornada 5
--      Horus Football Academy  contra  Internacionale Orihuela CD
select pg_temp.partido('Alevín 2º año', 'iniciacion', 'A', 5, '2027-01-02', '19:00', 'Bigastro', 'Campo C', 'Horus Football Academy', 'Internacionale Orihuela CD');

-- ── Fase final (los equipos se ponen después, a mano, con «Cambiar equipos»; 
--    la final y el 3er puesto se rellenan solos al acabar las semifinales) ──
-- #255 · 19:45 · Campo A (Bigastro) · Semifinal 1 · 1º A contra 2º B
select pg_temp.cruce('Alevín 2º año', 'iniciacion', 'semifinal', 1, '2027-01-02', '19:45', 'Bigastro', 'Campo A');
-- #256 · 19:45 · Campo B (Bigastro) · Semifinal 2 · 1º B contra 2º A
select pg_temp.cruce('Alevín 2º año', 'iniciacion', 'semifinal', 2, '2027-01-02', '19:45', 'Bigastro', 'Campo B');
-- #257 · 20:15 · Campo A (Bigastro) · 3er y 4º puesto · perdedores de las semifinales
select pg_temp.cruce('Alevín 2º año', 'iniciacion', 'tercer_puesto', 1, '2027-01-02', '20:15', 'Bigastro', 'Campo A');
-- #258 · 20:15 · Campo B (Bigastro) · GRAN FINAL · ganadores de las semifinales
select pg_temp.cruce('Alevín 2º año', 'iniciacion', 'final', 1, '2027-01-02', '20:15', 'Bigastro', 'Campo B');
-- Los dos grupos comparten esta fase final (se guarda en el grupo A y el grupo B apunta a él)
select pg_temp.unir_grupos('Alevín 2º año', 'iniciacion');

-- ════════════════════════════════════════════════════════════════════════════
-- ALEVÍN 2º AÑO · NIVEL MEDIO
-- Sábado 2 de enero · por la tarde · Sede: Albatera
-- Grupo A (4 equipos): CD Alcoyano, Garra Ilicitana CF, Internacionale Orihuela CD, Racing Playa San Juan CD
-- Grupo B (4 equipos): CFO Sant Joan, Elda Unión CF, Kelme CF, SCD Intangco
-- 12 partidos de liga (de 30 en 30 minutos) + 6 de fase final · Entrega de trofeos: 21:00 h
-- ════════════════════════════════════════════════════════════════════════════

-- ── Liga ──
-- #259 · Partido 1 de 12 · 16:00 · Campo A · Grupo B · Jornada 1
--      CFO Sant Joan  contra  Kelme CF
select pg_temp.partido('Alevín 2º año', 'medio', 'B', 1, '2027-01-02', '16:00', 'Albatera', 'Campo A', 'CFO Sant Joan', 'Kelme CF');
-- #260 · Partido 2 de 12 · 16:00 · Campo B · Grupo B · Jornada 1
--      Elda Unión CF  contra  SCD Intangco
select pg_temp.partido('Alevín 2º año', 'medio', 'B', 1, '2027-01-02', '16:00', 'Albatera', 'Campo B', 'Elda Unión CF', 'SCD Intangco');
-- #261 · Partido 3 de 12 · 16:30 · Campo A · Grupo A · Jornada 1
--      CD Alcoyano  contra  Garra Ilicitana CF
select pg_temp.partido('Alevín 2º año', 'medio', 'A', 1, '2027-01-02', '16:30', 'Albatera', 'Campo A', 'CD Alcoyano', 'Garra Ilicitana CF');
-- #262 · Partido 4 de 12 · 16:30 · Campo B · Grupo A · Jornada 1
--      Internacionale Orihuela CD  contra  Racing Playa San Juan CD
select pg_temp.partido('Alevín 2º año', 'medio', 'A', 1, '2027-01-02', '16:30', 'Albatera', 'Campo B', 'Internacionale Orihuela CD', 'Racing Playa San Juan CD');
-- #263 · Partido 5 de 12 · 17:00 · Campo A · Grupo B · Jornada 2
--      CFO Sant Joan  contra  Elda Unión CF
select pg_temp.partido('Alevín 2º año', 'medio', 'B', 2, '2027-01-02', '17:00', 'Albatera', 'Campo A', 'CFO Sant Joan', 'Elda Unión CF');
-- #264 · Partido 6 de 12 · 17:00 · Campo B · Grupo B · Jornada 2
--      Kelme CF  contra  SCD Intangco
select pg_temp.partido('Alevín 2º año', 'medio', 'B', 2, '2027-01-02', '17:00', 'Albatera', 'Campo B', 'Kelme CF', 'SCD Intangco');
-- #265 · Partido 7 de 12 · 17:30 · Campo A · Grupo A · Jornada 2
--      Garra Ilicitana CF  contra  Racing Playa San Juan CD
select pg_temp.partido('Alevín 2º año', 'medio', 'A', 2, '2027-01-02', '17:30', 'Albatera', 'Campo A', 'Garra Ilicitana CF', 'Racing Playa San Juan CD');
-- #266 · Partido 8 de 12 · 17:30 · Campo B · Grupo A · Jornada 2
--      CD Alcoyano  contra  Internacionale Orihuela CD
select pg_temp.partido('Alevín 2º año', 'medio', 'A', 2, '2027-01-02', '17:30', 'Albatera', 'Campo B', 'CD Alcoyano', 'Internacionale Orihuela CD');
-- #267 · Partido 9 de 12 · 18:00 · Campo A · Grupo B · Jornada 3
--      Elda Unión CF  contra  Kelme CF
select pg_temp.partido('Alevín 2º año', 'medio', 'B', 3, '2027-01-02', '18:00', 'Albatera', 'Campo A', 'Elda Unión CF', 'Kelme CF');
-- #268 · Partido 10 de 12 · 18:00 · Campo B · Grupo B · Jornada 3
--      SCD Intangco  contra  CFO Sant Joan
select pg_temp.partido('Alevín 2º año', 'medio', 'B', 3, '2027-01-02', '18:00', 'Albatera', 'Campo B', 'SCD Intangco', 'CFO Sant Joan');
-- #269 · Partido 11 de 12 · 18:30 · Campo A · Grupo A · Jornada 3
--      Racing Playa San Juan CD  contra  CD Alcoyano
select pg_temp.partido('Alevín 2º año', 'medio', 'A', 3, '2027-01-02', '18:30', 'Albatera', 'Campo A', 'Racing Playa San Juan CD', 'CD Alcoyano');
-- #270 · Partido 12 de 12 · 18:30 · Campo B · Grupo A · Jornada 3
--      Garra Ilicitana CF  contra  Internacionale Orihuela CD
select pg_temp.partido('Alevín 2º año', 'medio', 'A', 3, '2027-01-02', '18:30', 'Albatera', 'Campo B', 'Garra Ilicitana CF', 'Internacionale Orihuela CD');

-- ── Fase final (los equipos se ponen después, a mano, con «Cambiar equipos»; 
--    la final y el 3er puesto se rellenan solos al acabar las semifinales) ──
-- #271 · 19:15 · Campo A (Albatera) · Semifinal 1 · 1º A contra 2º B
select pg_temp.cruce('Alevín 2º año', 'medio', 'semifinal', 1, '2027-01-02', '19:15', 'Albatera', 'Campo A');
-- #272 · 19:15 · Campo B (Albatera) · Semifinal 2 · 1º B contra 2º A
select pg_temp.cruce('Alevín 2º año', 'medio', 'semifinal', 2, '2027-01-02', '19:15', 'Albatera', 'Campo B');
-- #273 · 19:45 · Campo A (Albatera) · Consolación 1 · 3º A contra 4º B
select pg_temp.cruce('Alevín 2º año', 'medio', 'consolacion', 1, '2027-01-02', '19:45', 'Albatera', 'Campo A');
-- #274 · 19:45 · Campo B (Albatera) · Consolación 2 · 3º B contra 4º A
select pg_temp.cruce('Alevín 2º año', 'medio', 'consolacion', 2, '2027-01-02', '19:45', 'Albatera', 'Campo B');
-- #275 · 20:15 · Campo A (Albatera) · 3er y 4º puesto · perdedores de las semifinales
select pg_temp.cruce('Alevín 2º año', 'medio', 'tercer_puesto', 1, '2027-01-02', '20:15', 'Albatera', 'Campo A');
-- #276 · 20:15 · Campo B (Albatera) · GRAN FINAL · ganadores de las semifinales
select pg_temp.cruce('Alevín 2º año', 'medio', 'final', 1, '2027-01-02', '20:15', 'Albatera', 'Campo B');
-- Los dos grupos comparten esta fase final (se guarda en el grupo A y el grupo B apunta a él)
select pg_temp.unir_grupos('Alevín 2º año', 'medio');

-- ════════════════════════════════════════════════════════════════════════════
-- ALEVÍN 2º AÑO · NIVEL ÉLITE
-- Sábado 2 de enero · por la tarde · Sede: Granja de Rocamora
-- Grupo A (5 equipos): Albacete Balompié, Cartagena Promesas Academy, Murcia Team, SCD Intangco, Selección Arsenal
-- Grupo B (5 equipos): Academia Afán, CD El Campello, Celtic Elche CF, Club Costa City, FC Cartagena SAD
-- 20 partidos de liga (de 30 en 30 minutos) + 4 de fase final · Entrega de trofeos: 21:00 h
-- ════════════════════════════════════════════════════════════════════════════

-- ── Liga ──
-- #277 · Partido 1 de 20 · 16:00 · Campo A · Grupo B · Jornada 2
--      Club Costa City  contra  FC Cartagena SAD
select pg_temp.partido('Alevín 2º año', 'elite', 'B', 2, '2027-01-02', '16:00', 'Granja de Rocamora', 'Campo A', 'Club Costa City', 'FC Cartagena SAD');
-- #278 · Partido 2 de 20 · 16:00 · Campo B · Grupo A · Jornada 1
--      Murcia Team  contra  Selección Arsenal
select pg_temp.partido('Alevín 2º año', 'elite', 'A', 1, '2027-01-02', '16:00', 'Granja de Rocamora', 'Campo B', 'Murcia Team', 'Selección Arsenal');
-- #279 · Partido 3 de 20 · 16:00 · Campo C · Grupo B · Jornada 1
--      CD El Campello  contra  Celtic Elche CF
select pg_temp.partido('Alevín 2º año', 'elite', 'B', 1, '2027-01-02', '16:00', 'Granja de Rocamora', 'Campo C', 'CD El Campello', 'Celtic Elche CF');
-- #280 · Partido 4 de 20 · 16:30 · Campo A · Grupo B · Jornada 1
--      FC Cartagena SAD  contra  Academia Afán
select pg_temp.partido('Alevín 2º año', 'elite', 'B', 1, '2027-01-02', '16:30', 'Granja de Rocamora', 'Campo A', 'FC Cartagena SAD', 'Academia Afán');
-- #281 · Partido 5 de 20 · 16:30 · Campo B · Grupo A · Jornada 2
--      SCD Intangco  contra  Murcia Team
select pg_temp.partido('Alevín 2º año', 'elite', 'A', 2, '2027-01-02', '16:30', 'Granja de Rocamora', 'Campo B', 'SCD Intangco', 'Murcia Team');
-- #282 · Partido 6 de 20 · 16:30 · Campo C · Grupo A · Jornada 1
--      Albacete Balompié  contra  Cartagena Promesas Academy
select pg_temp.partido('Alevín 2º año', 'elite', 'A', 1, '2027-01-02', '16:30', 'Granja de Rocamora', 'Campo C', 'Albacete Balompié', 'Cartagena Promesas Academy');
-- #283 · Partido 7 de 20 · 17:00 · Campo A · Grupo B · Jornada 2
--      Academia Afán  contra  CD El Campello
select pg_temp.partido('Alevín 2º año', 'elite', 'B', 2, '2027-01-02', '17:00', 'Granja de Rocamora', 'Campo A', 'Academia Afán', 'CD El Campello');
-- #284 · Partido 8 de 20 · 17:00 · Campo B · Grupo B · Jornada 3
--      Celtic Elche CF  contra  Club Costa City
select pg_temp.partido('Alevín 2º año', 'elite', 'B', 3, '2027-01-02', '17:00', 'Granja de Rocamora', 'Campo B', 'Celtic Elche CF', 'Club Costa City');
-- #285 · Partido 9 de 20 · 17:00 · Campo C · Grupo A · Jornada 2
--      Selección Arsenal  contra  Albacete Balompié
select pg_temp.partido('Alevín 2º año', 'elite', 'A', 2, '2027-01-02', '17:00', 'Granja de Rocamora', 'Campo C', 'Selección Arsenal', 'Albacete Balompié');
-- #286 · Partido 10 de 20 · 17:30 · Campo A · Grupo B · Jornada 3
--      CD El Campello  contra  FC Cartagena SAD
select pg_temp.partido('Alevín 2º año', 'elite', 'B', 3, '2027-01-02', '17:30', 'Granja de Rocamora', 'Campo A', 'CD El Campello', 'FC Cartagena SAD');
-- #287 · Partido 11 de 20 · 17:30 · Campo B · Grupo A · Jornada 3
--      Cartagena Promesas Academy  contra  SCD Intangco
select pg_temp.partido('Alevín 2º año', 'elite', 'A', 3, '2027-01-02', '17:30', 'Granja de Rocamora', 'Campo B', 'Cartagena Promesas Academy', 'SCD Intangco');
-- #288 · Partido 12 de 20 · 18:00 · Campo A · Grupo A · Jornada 3
--      Murcia Team  contra  Albacete Balompié
select pg_temp.partido('Alevín 2º año', 'elite', 'A', 3, '2027-01-02', '18:00', 'Granja de Rocamora', 'Campo A', 'Murcia Team', 'Albacete Balompié');
-- #289 · Partido 13 de 20 · 18:00 · Campo B · Grupo A · Jornada 4
--      Selección Arsenal  contra  Cartagena Promesas Academy
select pg_temp.partido('Alevín 2º año', 'elite', 'A', 4, '2027-01-02', '18:00', 'Granja de Rocamora', 'Campo B', 'Selección Arsenal', 'Cartagena Promesas Academy');
-- #290 · Partido 14 de 20 · 18:00 · Campo C · Grupo B · Jornada 4
--      Academia Afán  contra  Club Costa City
select pg_temp.partido('Alevín 2º año', 'elite', 'B', 4, '2027-01-02', '18:00', 'Granja de Rocamora', 'Campo C', 'Academia Afán', 'Club Costa City');
-- #291 · Partido 15 de 20 · 18:30 · Campo A · Grupo B · Jornada 4
--      FC Cartagena SAD  contra  Celtic Elche CF
select pg_temp.partido('Alevín 2º año', 'elite', 'B', 4, '2027-01-02', '18:30', 'Granja de Rocamora', 'Campo A', 'FC Cartagena SAD', 'Celtic Elche CF');
-- #292 · Partido 16 de 20 · 18:30 · Campo B · Grupo A · Jornada 5
--      SCD Intangco  contra  Selección Arsenal
select pg_temp.partido('Alevín 2º año', 'elite', 'A', 5, '2027-01-02', '18:30', 'Granja de Rocamora', 'Campo B', 'SCD Intangco', 'Selección Arsenal');
-- #293 · Partido 17 de 20 · 18:30 · Campo C · Grupo B · Jornada 5
--      Club Costa City  contra  CD El Campello
select pg_temp.partido('Alevín 2º año', 'elite', 'B', 5, '2027-01-02', '18:30', 'Granja de Rocamora', 'Campo C', 'Club Costa City', 'CD El Campello');
-- #294 · Partido 18 de 20 · 19:00 · Campo A · Grupo B · Jornada 5
--      Celtic Elche CF  contra  Academia Afán
select pg_temp.partido('Alevín 2º año', 'elite', 'B', 5, '2027-01-02', '19:00', 'Granja de Rocamora', 'Campo A', 'Celtic Elche CF', 'Academia Afán');
-- #295 · Partido 19 de 20 · 19:00 · Campo B · Grupo A · Jornada 4
--      Albacete Balompié  contra  SCD Intangco
select pg_temp.partido('Alevín 2º año', 'elite', 'A', 4, '2027-01-02', '19:00', 'Granja de Rocamora', 'Campo B', 'Albacete Balompié', 'SCD Intangco');
-- #296 · Partido 20 de 20 · 19:00 · Campo C · Grupo A · Jornada 5
--      Cartagena Promesas Academy  contra  Murcia Team
select pg_temp.partido('Alevín 2º año', 'elite', 'A', 5, '2027-01-02', '19:00', 'Granja de Rocamora', 'Campo C', 'Cartagena Promesas Academy', 'Murcia Team');

-- ── Fase final (los equipos se ponen después, a mano, con «Cambiar equipos»; 
--    la final y el 3er puesto se rellenan solos al acabar las semifinales) ──
-- #297 · 19:45 · Campo A (Granja de Rocamora) · Semifinal 1 · 1º A contra 2º B
select pg_temp.cruce('Alevín 2º año', 'elite', 'semifinal', 1, '2027-01-02', '19:45', 'Granja de Rocamora', 'Campo A');
-- #298 · 19:45 · Campo B (Granja de Rocamora) · Semifinal 2 · 1º B contra 2º A
select pg_temp.cruce('Alevín 2º año', 'elite', 'semifinal', 2, '2027-01-02', '19:45', 'Granja de Rocamora', 'Campo B');
-- #299 · 20:15 · Campo A (Granja de Rocamora) · 3er y 4º puesto · perdedores de las semifinales
select pg_temp.cruce('Alevín 2º año', 'elite', 'tercer_puesto', 1, '2027-01-02', '20:15', 'Granja de Rocamora', 'Campo A');
-- #300 · 20:15 · Campo B (Granja de Rocamora) · GRAN FINAL · ganadores de las semifinales
select pg_temp.cruce('Alevín 2º año', 'elite', 'final', 1, '2027-01-02', '20:15', 'Granja de Rocamora', 'Campo B');
-- Los dos grupos comparten esta fase final (se guarda en el grupo A y el grupo B apunta a él)
select pg_temp.unir_grupos('Alevín 2º año', 'elite');

-- ════════════════════════════════════════════════════════════════════════════
-- BENJAMÍN 1º AÑO · NIVEL INICIACIÓN
-- Domingo 3 de enero · por la mañana · Sede: Albatera
-- Grupo A (4 equipos): Archena FC, CF Rafal, Triple A Academy, UE Crevillent
-- Grupo B (4 equipos): Atlético Cabezo de Torres, Bigastro CF, CD Alcoyano, Internacionale Orihuela CD
-- 12 partidos de liga (de 30 en 30 minutos) + 6 de fase final · Entrega de trofeos: 14:00 h
-- ════════════════════════════════════════════════════════════════════════════

-- ── Liga ──
-- #301 · Partido 1 de 12 · 09:00 · Campo A · Grupo A · Jornada 1
--      Triple A Academy  contra  UE Crevillent
select pg_temp.partido('Benjamín 1º año', 'iniciacion', 'A', 1, '2027-01-03', '09:00', 'Albatera', 'Campo A', 'Triple A Academy', 'UE Crevillent');
-- #302 · Partido 2 de 12 · 09:00 · Campo B · Grupo A · Jornada 1
--      Archena FC  contra  CF Rafal
select pg_temp.partido('Benjamín 1º año', 'iniciacion', 'A', 1, '2027-01-03', '09:00', 'Albatera', 'Campo B', 'Archena FC', 'CF Rafal');
-- #303 · Partido 3 de 12 · 09:30 · Campo A · Grupo B · Jornada 1
--      Bigastro CF  contra  Internacionale Orihuela CD
select pg_temp.partido('Benjamín 1º año', 'iniciacion', 'B', 1, '2027-01-03', '09:30', 'Albatera', 'Campo A', 'Bigastro CF', 'Internacionale Orihuela CD');
-- #304 · Partido 4 de 12 · 09:30 · Campo B · Grupo B · Jornada 1
--      Atlético Cabezo de Torres  contra  CD Alcoyano
select pg_temp.partido('Benjamín 1º año', 'iniciacion', 'B', 1, '2027-01-03', '09:30', 'Albatera', 'Campo B', 'Atlético Cabezo de Torres', 'CD Alcoyano');
-- #305 · Partido 5 de 12 · 10:00 · Campo A · Grupo A · Jornada 2
--      Archena FC  contra  Triple A Academy
select pg_temp.partido('Benjamín 1º año', 'iniciacion', 'A', 2, '2027-01-03', '10:00', 'Albatera', 'Campo A', 'Archena FC', 'Triple A Academy');
-- #306 · Partido 6 de 12 · 10:00 · Campo B · Grupo A · Jornada 2
--      CF Rafal  contra  UE Crevillent
select pg_temp.partido('Benjamín 1º año', 'iniciacion', 'A', 2, '2027-01-03', '10:00', 'Albatera', 'Campo B', 'CF Rafal', 'UE Crevillent');
-- #307 · Partido 7 de 12 · 10:30 · Campo A · Grupo B · Jornada 2
--      Atlético Cabezo de Torres  contra  Bigastro CF
select pg_temp.partido('Benjamín 1º año', 'iniciacion', 'B', 2, '2027-01-03', '10:30', 'Albatera', 'Campo A', 'Atlético Cabezo de Torres', 'Bigastro CF');
-- #308 · Partido 8 de 12 · 10:30 · Campo B · Grupo B · Jornada 2
--      Internacionale Orihuela CD  contra  CD Alcoyano
select pg_temp.partido('Benjamín 1º año', 'iniciacion', 'B', 2, '2027-01-03', '10:30', 'Albatera', 'Campo B', 'Internacionale Orihuela CD', 'CD Alcoyano');
-- #309 · Partido 9 de 12 · 11:00 · Campo A · Grupo A · Jornada 3
--      UE Crevillent  contra  Archena FC
select pg_temp.partido('Benjamín 1º año', 'iniciacion', 'A', 3, '2027-01-03', '11:00', 'Albatera', 'Campo A', 'UE Crevillent', 'Archena FC');
-- #310 · Partido 10 de 12 · 11:00 · Campo B · Grupo A · Jornada 3
--      CF Rafal  contra  Triple A Academy
select pg_temp.partido('Benjamín 1º año', 'iniciacion', 'A', 3, '2027-01-03', '11:00', 'Albatera', 'Campo B', 'CF Rafal', 'Triple A Academy');
-- #311 · Partido 11 de 12 · 11:30 · Campo A · Grupo B · Jornada 3
--      CD Alcoyano  contra  Bigastro CF
select pg_temp.partido('Benjamín 1º año', 'iniciacion', 'B', 3, '2027-01-03', '11:30', 'Albatera', 'Campo A', 'CD Alcoyano', 'Bigastro CF');
-- #312 · Partido 12 de 12 · 11:30 · Campo B · Grupo B · Jornada 3
--      Internacionale Orihuela CD  contra  Atlético Cabezo de Torres
select pg_temp.partido('Benjamín 1º año', 'iniciacion', 'B', 3, '2027-01-03', '11:30', 'Albatera', 'Campo B', 'Internacionale Orihuela CD', 'Atlético Cabezo de Torres');

-- ── Fase final (los equipos se ponen después, a mano, con «Cambiar equipos»; 
--    la final y el 3er puesto se rellenan solos al acabar las semifinales) ──
-- #313 · 12:30 · Campo A (Albatera) · Semifinal 1 · 1º A contra 2º B
select pg_temp.cruce('Benjamín 1º año', 'iniciacion', 'semifinal', 1, '2027-01-03', '12:30', 'Albatera', 'Campo A');
-- #314 · 12:30 · Campo B (Albatera) · Semifinal 2 · 1º B contra 2º A
select pg_temp.cruce('Benjamín 1º año', 'iniciacion', 'semifinal', 2, '2027-01-03', '12:30', 'Albatera', 'Campo B');
-- #315 · 13:00 · Campo A (Albatera) · Consolación 1 · 3º A contra 4º B
select pg_temp.cruce('Benjamín 1º año', 'iniciacion', 'consolacion', 1, '2027-01-03', '13:00', 'Albatera', 'Campo A');
-- #316 · 13:00 · Campo B (Albatera) · Consolación 2 · 3º B contra 4º A
select pg_temp.cruce('Benjamín 1º año', 'iniciacion', 'consolacion', 2, '2027-01-03', '13:00', 'Albatera', 'Campo B');
-- #317 · 13:30 · Campo A (Albatera) · 3er y 4º puesto · perdedores de las semifinales
select pg_temp.cruce('Benjamín 1º año', 'iniciacion', 'tercer_puesto', 1, '2027-01-03', '13:30', 'Albatera', 'Campo A');
-- #318 · 13:30 · Campo B (Albatera) · GRAN FINAL · ganadores de las semifinales
select pg_temp.cruce('Benjamín 1º año', 'iniciacion', 'final', 1, '2027-01-03', '13:30', 'Albatera', 'Campo B');
-- Los dos grupos comparten esta fase final (se guarda en el grupo A y el grupo B apunta a él)
select pg_temp.unir_grupos('Benjamín 1º año', 'iniciacion');

-- ════════════════════════════════════════════════════════════════════════════
-- BENJAMÍN 1º AÑO · NIVEL ÉLITE
-- Domingo 3 de enero · por la mañana · Sede: Bigastro
-- Grupo A (4 equipos): Club Costa City A, Elite Football Performance Group A, Torrevieja CF, UCAM Murcia CF
-- Grupo B (4 equipos): Academia Afán, Club Costa City B, Fut Academy Six Seven, Interfutur Football Performance Group B
-- 12 partidos de liga (de 30 en 30 minutos) + 6 de fase final · Entrega de trofeos: 14:00 h
-- ════════════════════════════════════════════════════════════════════════════

-- ── Liga ──
-- #319 · Partido 1 de 12 · 09:00 · Campo A · Grupo B · Jornada 1
--      Club Costa City B  contra  Academia Afán   («Club Costa City – B» en el cartel)
select pg_temp.partido('Benjamín 1º año', 'elite', 'B', 1, '2027-01-03', '09:00', 'Bigastro', 'Campo A', 'Club Costa City B', 'Academia Afán');
-- #320 · Partido 2 de 12 · 09:00 · Campo B · Grupo B · Jornada 1
--      Fut Academy Six Seven  contra  Interfutur Football Performance Group B   («Inter. Football Perf. Group-B» en el cartel)
select pg_temp.partido('Benjamín 1º año', 'elite', 'B', 1, '2027-01-03', '09:00', 'Bigastro', 'Campo B', 'Fut Academy Six Seven', 'Interfutur Football Performance Group B');
-- #321 · Partido 3 de 12 · 09:30 · Campo A · Grupo A · Jornada 1
--      Club Costa City A  contra  Elite Football Performance Group A   («Club Costa City – A» en el cartel; «Elite Football Perf. Group-A» en el cartel)
select pg_temp.partido('Benjamín 1º año', 'elite', 'A', 1, '2027-01-03', '09:30', 'Bigastro', 'Campo A', 'Club Costa City A', 'Elite Football Performance Group A');
-- #322 · Partido 4 de 12 · 09:30 · Campo B · Grupo A · Jornada 1
--      Torrevieja CF  contra  UCAM Murcia CF
select pg_temp.partido('Benjamín 1º año', 'elite', 'A', 1, '2027-01-03', '09:30', 'Bigastro', 'Campo B', 'Torrevieja CF', 'UCAM Murcia CF');
-- #323 · Partido 5 de 12 · 10:00 · Campo A · Grupo B · Jornada 2
--      Academia Afán  contra  Fut Academy Six Seven
select pg_temp.partido('Benjamín 1º año', 'elite', 'B', 2, '2027-01-03', '10:00', 'Bigastro', 'Campo A', 'Academia Afán', 'Fut Academy Six Seven');
-- #324 · Partido 6 de 12 · 10:00 · Campo B · Grupo B · Jornada 2
--      Interfutur Football Performance Group B  contra  Club Costa City B   («Inter. Football Perf. Group-B» en el cartel; «Club Costa City – B» en el cartel)
select pg_temp.partido('Benjamín 1º año', 'elite', 'B', 2, '2027-01-03', '10:00', 'Bigastro', 'Campo B', 'Interfutur Football Performance Group B', 'Club Costa City B');
-- #325 · Partido 7 de 12 · 10:30 · Campo A · Grupo A · Jornada 2
--      Club Costa City A  contra  Torrevieja CF   («Club Costa City – A» en el cartel)
select pg_temp.partido('Benjamín 1º año', 'elite', 'A', 2, '2027-01-03', '10:30', 'Bigastro', 'Campo A', 'Club Costa City A', 'Torrevieja CF');
-- #326 · Partido 8 de 12 · 10:30 · Campo B · Grupo A · Jornada 2
--      Elite Football Performance Group A  contra  UCAM Murcia CF   («Elite Football Perf. Group-A» en el cartel)
select pg_temp.partido('Benjamín 1º año', 'elite', 'A', 2, '2027-01-03', '10:30', 'Bigastro', 'Campo B', 'Elite Football Performance Group A', 'UCAM Murcia CF');
-- #327 · Partido 9 de 12 · 11:00 · Campo A · Grupo B · Jornada 3
--      Club Costa City B  contra  Fut Academy Six Seven   («Club Costa City – B» en el cartel)
select pg_temp.partido('Benjamín 1º año', 'elite', 'B', 3, '2027-01-03', '11:00', 'Bigastro', 'Campo A', 'Club Costa City B', 'Fut Academy Six Seven');
-- #328 · Partido 10 de 12 · 11:00 · Campo B · Grupo B · Jornada 3
--      Academia Afán  contra  Interfutur Football Performance Group B   («Inter. Football Perf. Group-B» en el cartel)
select pg_temp.partido('Benjamín 1º año', 'elite', 'B', 3, '2027-01-03', '11:00', 'Bigastro', 'Campo B', 'Academia Afán', 'Interfutur Football Performance Group B');
-- #329 · Partido 11 de 12 · 11:30 · Campo A · Grupo A · Jornada 3
--      UCAM Murcia CF  contra  Club Costa City A   («Club Costa City – A» en el cartel)
select pg_temp.partido('Benjamín 1º año', 'elite', 'A', 3, '2027-01-03', '11:30', 'Bigastro', 'Campo A', 'UCAM Murcia CF', 'Club Costa City A');
-- #330 · Partido 12 de 12 · 11:30 · Campo B · Grupo A · Jornada 3
--      Elite Football Performance Group A  contra  Torrevieja CF   («Elite Football Perf. Group-A» en el cartel)
select pg_temp.partido('Benjamín 1º año', 'elite', 'A', 3, '2027-01-03', '11:30', 'Bigastro', 'Campo B', 'Elite Football Performance Group A', 'Torrevieja CF');

-- ── Fase final (los equipos se ponen después, a mano, con «Cambiar equipos»; 
--    la final y el 3er puesto se rellenan solos al acabar las semifinales) ──
-- #331 · 12:30 · Campo A (Bigastro) · Semifinal 1 · 1º A contra 2º B
select pg_temp.cruce('Benjamín 1º año', 'elite', 'semifinal', 1, '2027-01-03', '12:30', 'Bigastro', 'Campo A');
-- #332 · 12:30 · Campo B (Bigastro) · Semifinal 2 · 1º B contra 2º A
select pg_temp.cruce('Benjamín 1º año', 'elite', 'semifinal', 2, '2027-01-03', '12:30', 'Bigastro', 'Campo B');
-- #333 · 13:00 · Campo A (Bigastro) · Consolación 1 · 3º A contra 4º B
select pg_temp.cruce('Benjamín 1º año', 'elite', 'consolacion', 1, '2027-01-03', '13:00', 'Bigastro', 'Campo A');
-- #334 · 13:00 · Campo B (Bigastro) · Consolación 2 · 3º B contra 4º A
select pg_temp.cruce('Benjamín 1º año', 'elite', 'consolacion', 2, '2027-01-03', '13:00', 'Bigastro', 'Campo B');
-- #335 · 13:30 · Campo A (Bigastro) · 3er y 4º puesto · perdedores de las semifinales
select pg_temp.cruce('Benjamín 1º año', 'elite', 'tercer_puesto', 1, '2027-01-03', '13:30', 'Bigastro', 'Campo A');
-- #336 · 13:30 · Campo B (Bigastro) · GRAN FINAL · ganadores de las semifinales
select pg_temp.cruce('Benjamín 1º año', 'elite', 'final', 1, '2027-01-03', '13:30', 'Bigastro', 'Campo B');
-- Los dos grupos comparten esta fase final (se guarda en el grupo A y el grupo B apunta a él)
select pg_temp.unir_grupos('Benjamín 1º año', 'elite');

-- ════════════════════════════════════════════════════════════════════════════
-- BENJAMÍN 2º AÑO · NIVEL INICIACIÓN
-- Domingo 3 de enero · por la tarde · Sede: Albatera
-- Grupo A (4 equipos): Bigastro CF, EDM Almoradí, Granja de Rocamora CF, Hércules CF
-- Grupo B (4 equipos): Atlético Torreño CF, Celtic Elche CF, Futurtec Academy, Lacross Babel CF
-- 12 partidos de liga (de 30 en 30 minutos) + 6 de fase final · Entrega de trofeos: 21:00 h
-- OJO: En el cartel pone «Celtic Elche CCF» (con dos C); en la web es «Celtic Elche CF».
-- ════════════════════════════════════════════════════════════════════════════

-- ── Liga ──
-- #337 · Partido 1 de 12 · 16:00 · Campo A · Grupo A · Jornada 1
--      Bigastro CF  contra  EDM Almoradí
select pg_temp.partido('Benjamín 2º año', 'iniciacion', 'A', 1, '2027-01-03', '16:00', 'Albatera', 'Campo A', 'Bigastro CF', 'EDM Almoradí');
-- #338 · Partido 2 de 12 · 16:00 · Campo B · Grupo A · Jornada 1
--      Granja de Rocamora CF  contra  Hércules CF
select pg_temp.partido('Benjamín 2º año', 'iniciacion', 'A', 1, '2027-01-03', '16:00', 'Albatera', 'Campo B', 'Granja de Rocamora CF', 'Hércules CF');
-- #339 · Partido 3 de 12 · 16:30 · Campo A · Grupo B · Jornada 1
--      Atlético Torreño CF  contra  Futurtec Academy
select pg_temp.partido('Benjamín 2º año', 'iniciacion', 'B', 1, '2027-01-03', '16:30', 'Albatera', 'Campo A', 'Atlético Torreño CF', 'Futurtec Academy');
-- #340 · Partido 4 de 12 · 16:30 · Campo B · Grupo B · Jornada 1
--      Celtic Elche CF  contra  Lacross Babel CF
select pg_temp.partido('Benjamín 2º año', 'iniciacion', 'B', 1, '2027-01-03', '16:30', 'Albatera', 'Campo B', 'Celtic Elche CF', 'Lacross Babel CF');
-- #341 · Partido 5 de 12 · 17:00 · Campo A · Grupo A · Jornada 2
--      EDM Almoradí  contra  Hércules CF
select pg_temp.partido('Benjamín 2º año', 'iniciacion', 'A', 2, '2027-01-03', '17:00', 'Albatera', 'Campo A', 'EDM Almoradí', 'Hércules CF');
-- #342 · Partido 6 de 12 · 17:00 · Campo B · Grupo A · Jornada 2
--      Bigastro CF  contra  Granja de Rocamora CF
select pg_temp.partido('Benjamín 2º año', 'iniciacion', 'A', 2, '2027-01-03', '17:00', 'Albatera', 'Campo B', 'Bigastro CF', 'Granja de Rocamora CF');
-- #343 · Partido 7 de 12 · 17:30 · Campo A · Grupo B · Jornada 2
--      Atlético Torreño CF  contra  Celtic Elche CF
select pg_temp.partido('Benjamín 2º año', 'iniciacion', 'B', 2, '2027-01-03', '17:30', 'Albatera', 'Campo A', 'Atlético Torreño CF', 'Celtic Elche CF');
-- #344 · Partido 8 de 12 · 17:30 · Campo B · Grupo B · Jornada 2
--      Futurtec Academy  contra  Lacross Babel CF
select pg_temp.partido('Benjamín 2º año', 'iniciacion', 'B', 2, '2027-01-03', '17:30', 'Albatera', 'Campo B', 'Futurtec Academy', 'Lacross Babel CF');
-- #345 · Partido 9 de 12 · 18:00 · Campo A · Grupo A · Jornada 3
--      Hércules CF  contra  Bigastro CF
select pg_temp.partido('Benjamín 2º año', 'iniciacion', 'A', 3, '2027-01-03', '18:00', 'Albatera', 'Campo A', 'Hércules CF', 'Bigastro CF');
-- #346 · Partido 10 de 12 · 18:00 · Campo B · Grupo A · Jornada 3
--      EDM Almoradí  contra  Granja de Rocamora CF
select pg_temp.partido('Benjamín 2º año', 'iniciacion', 'A', 3, '2027-01-03', '18:00', 'Albatera', 'Campo B', 'EDM Almoradí', 'Granja de Rocamora CF');
-- #347 · Partido 11 de 12 · 18:30 · Campo A · Grupo B · Jornada 3
--      Celtic Elche CF  contra  Futurtec Academy
select pg_temp.partido('Benjamín 2º año', 'iniciacion', 'B', 3, '2027-01-03', '18:30', 'Albatera', 'Campo A', 'Celtic Elche CF', 'Futurtec Academy');
-- #348 · Partido 12 de 12 · 18:30 · Campo B · Grupo B · Jornada 3
--      Lacross Babel CF  contra  Atlético Torreño CF
select pg_temp.partido('Benjamín 2º año', 'iniciacion', 'B', 3, '2027-01-03', '18:30', 'Albatera', 'Campo B', 'Lacross Babel CF', 'Atlético Torreño CF');

-- ── Fase final (los equipos se ponen después, a mano, con «Cambiar equipos»; 
--    la final y el 3er puesto se rellenan solos al acabar las semifinales) ──
-- #349 · 19:15 · Campo A (Albatera) · Semifinal 1 · 1º A contra 2º B
select pg_temp.cruce('Benjamín 2º año', 'iniciacion', 'semifinal', 1, '2027-01-03', '19:15', 'Albatera', 'Campo A');
-- #350 · 19:15 · Campo B (Albatera) · Semifinal 2 · 1º B contra 2º A
select pg_temp.cruce('Benjamín 2º año', 'iniciacion', 'semifinal', 2, '2027-01-03', '19:15', 'Albatera', 'Campo B');
-- #351 · 19:45 · Campo A (Albatera) · Consolación 1 · 3º A contra 4º B
select pg_temp.cruce('Benjamín 2º año', 'iniciacion', 'consolacion', 1, '2027-01-03', '19:45', 'Albatera', 'Campo A');
-- #352 · 19:45 · Campo B (Albatera) · Consolación 2 · 3º B contra 4º A
select pg_temp.cruce('Benjamín 2º año', 'iniciacion', 'consolacion', 2, '2027-01-03', '19:45', 'Albatera', 'Campo B');
-- #353 · 20:15 · Campo A (Albatera) · 3er y 4º puesto · perdedores de las semifinales
select pg_temp.cruce('Benjamín 2º año', 'iniciacion', 'tercer_puesto', 1, '2027-01-03', '20:15', 'Albatera', 'Campo A');
-- #354 · 20:15 · Campo B (Albatera) · GRAN FINAL · ganadores de las semifinales
select pg_temp.cruce('Benjamín 2º año', 'iniciacion', 'final', 1, '2027-01-03', '20:15', 'Albatera', 'Campo B');
-- Los dos grupos comparten esta fase final (se guarda en el grupo A y el grupo B apunta a él)
select pg_temp.unir_grupos('Benjamín 2º año', 'iniciacion');

-- ════════════════════════════════════════════════════════════════════════════
-- BENJAMÍN 2º AÑO · NIVEL ÉLITE
-- Domingo 3 de enero · por la tarde · Sede: Bigastro
-- Grupo A (5 equipos): Academia Afán, Catral Castrum CF, Club Costa City, Lacross Babel CF, Peñaraval CF
-- Grupo B (5 equipos): Albacete Balompié, Elda Unión CF, Elite Football Performance Group, Kelme CF, Racing Akra CF
-- 20 partidos de liga (de 30 en 30 minutos) + 4 de fase final · Entrega de trofeos: 21:00 h
-- ════════════════════════════════════════════════════════════════════════════

-- ── Liga ──
-- #355 · Partido 1 de 20 · 16:00 · Campo A · Grupo B · Jornada 2
--      Kelme CF  contra  Racing Akra CF
select pg_temp.partido('Benjamín 2º año', 'elite', 'B', 2, '2027-01-03', '16:00', 'Bigastro', 'Campo A', 'Kelme CF', 'Racing Akra CF');
-- #356 · Partido 2 de 20 · 16:00 · Campo B · Grupo A · Jornada 1
--      Club Costa City  contra  Peñaraval CF
select pg_temp.partido('Benjamín 2º año', 'elite', 'A', 1, '2027-01-03', '16:00', 'Bigastro', 'Campo B', 'Club Costa City', 'Peñaraval CF');
-- #357 · Partido 3 de 20 · 16:00 · Campo C · Grupo B · Jornada 1
--      Albacete Balompié  contra  Elda Unión CF
select pg_temp.partido('Benjamín 2º año', 'elite', 'B', 1, '2027-01-03', '16:00', 'Bigastro', 'Campo C', 'Albacete Balompié', 'Elda Unión CF');
-- #358 · Partido 4 de 20 · 16:30 · Campo A · Grupo B · Jornada 1
--      Racing Akra CF  contra  Elite Football Performance Group   («Elite Football Perf. Group» en el cartel)
select pg_temp.partido('Benjamín 2º año', 'elite', 'B', 1, '2027-01-03', '16:30', 'Bigastro', 'Campo A', 'Racing Akra CF', 'Elite Football Performance Group');
-- #359 · Partido 5 de 20 · 16:30 · Campo B · Grupo A · Jornada 2
--      Lacross Babel CF  contra  Club Costa City
select pg_temp.partido('Benjamín 2º año', 'elite', 'A', 2, '2027-01-03', '16:30', 'Bigastro', 'Campo B', 'Lacross Babel CF', 'Club Costa City');
-- #360 · Partido 6 de 20 · 16:30 · Campo C · Grupo A · Jornada 1
--      Academia Afán  contra  Catral Castrum CF
select pg_temp.partido('Benjamín 2º año', 'elite', 'A', 1, '2027-01-03', '16:30', 'Bigastro', 'Campo C', 'Academia Afán', 'Catral Castrum CF');
-- #361 · Partido 7 de 20 · 17:00 · Campo A · Grupo B · Jornada 2
--      Elite Football Performance Group  contra  Albacete Balompié   («Elite Football Perf. Group» en el cartel)
select pg_temp.partido('Benjamín 2º año', 'elite', 'B', 2, '2027-01-03', '17:00', 'Bigastro', 'Campo A', 'Elite Football Performance Group', 'Albacete Balompié');
-- #362 · Partido 8 de 20 · 17:00 · Campo B · Grupo B · Jornada 3
--      Elda Unión CF  contra  Kelme CF
select pg_temp.partido('Benjamín 2º año', 'elite', 'B', 3, '2027-01-03', '17:00', 'Bigastro', 'Campo B', 'Elda Unión CF', 'Kelme CF');
-- #363 · Partido 9 de 20 · 17:00 · Campo C · Grupo A · Jornada 2
--      Peñaraval CF  contra  Academia Afán
select pg_temp.partido('Benjamín 2º año', 'elite', 'A', 2, '2027-01-03', '17:00', 'Bigastro', 'Campo C', 'Peñaraval CF', 'Academia Afán');
-- #364 · Partido 10 de 20 · 17:30 · Campo A · Grupo B · Jornada 3
--      Albacete Balompié  contra  Racing Akra CF
select pg_temp.partido('Benjamín 2º año', 'elite', 'B', 3, '2027-01-03', '17:30', 'Bigastro', 'Campo A', 'Albacete Balompié', 'Racing Akra CF');
-- #365 · Partido 11 de 20 · 17:30 · Campo B · Grupo A · Jornada 3
--      Catral Castrum CF  contra  Lacross Babel CF
select pg_temp.partido('Benjamín 2º año', 'elite', 'A', 3, '2027-01-03', '17:30', 'Bigastro', 'Campo B', 'Catral Castrum CF', 'Lacross Babel CF');
-- #366 · Partido 12 de 20 · 18:00 · Campo A · Grupo A · Jornada 3
--      Club Costa City  contra  Academia Afán
select pg_temp.partido('Benjamín 2º año', 'elite', 'A', 3, '2027-01-03', '18:00', 'Bigastro', 'Campo A', 'Club Costa City', 'Academia Afán');
-- #367 · Partido 13 de 20 · 18:00 · Campo B · Grupo A · Jornada 4
--      Peñaraval CF  contra  Catral Castrum CF
select pg_temp.partido('Benjamín 2º año', 'elite', 'A', 4, '2027-01-03', '18:00', 'Bigastro', 'Campo B', 'Peñaraval CF', 'Catral Castrum CF');
-- #368 · Partido 14 de 20 · 18:00 · Campo C · Grupo B · Jornada 4
--      Elite Football Performance Group  contra  Kelme CF   («Elite Football Perf. Group» en el cartel)
select pg_temp.partido('Benjamín 2º año', 'elite', 'B', 4, '2027-01-03', '18:00', 'Bigastro', 'Campo C', 'Elite Football Performance Group', 'Kelme CF');
-- #369 · Partido 15 de 20 · 18:30 · Campo A · Grupo B · Jornada 4
--      Racing Akra CF  contra  Elda Unión CF
select pg_temp.partido('Benjamín 2º año', 'elite', 'B', 4, '2027-01-03', '18:30', 'Bigastro', 'Campo A', 'Racing Akra CF', 'Elda Unión CF');
-- #370 · Partido 16 de 20 · 18:30 · Campo B · Grupo A · Jornada 5
--      Lacross Babel CF  contra  Peñaraval CF
select pg_temp.partido('Benjamín 2º año', 'elite', 'A', 5, '2027-01-03', '18:30', 'Bigastro', 'Campo B', 'Lacross Babel CF', 'Peñaraval CF');
-- #371 · Partido 17 de 20 · 18:30 · Campo C · Grupo B · Jornada 5
--      Kelme CF  contra  Albacete Balompié
select pg_temp.partido('Benjamín 2º año', 'elite', 'B', 5, '2027-01-03', '18:30', 'Bigastro', 'Campo C', 'Kelme CF', 'Albacete Balompié');
-- #372 · Partido 18 de 20 · 19:00 · Campo A · Grupo B · Jornada 5
--      Elda Unión CF  contra  Elite Football Performance Group   («Elite Football Perf. Group» en el cartel)
select pg_temp.partido('Benjamín 2º año', 'elite', 'B', 5, '2027-01-03', '19:00', 'Bigastro', 'Campo A', 'Elda Unión CF', 'Elite Football Performance Group');
-- #373 · Partido 19 de 20 · 19:00 · Campo B · Grupo A · Jornada 4
--      Academia Afán  contra  Lacross Babel CF
select pg_temp.partido('Benjamín 2º año', 'elite', 'A', 4, '2027-01-03', '19:00', 'Bigastro', 'Campo B', 'Academia Afán', 'Lacross Babel CF');
-- #374 · Partido 20 de 20 · 19:00 · Campo C · Grupo A · Jornada 5
--      Catral Castrum CF  contra  Club Costa City
select pg_temp.partido('Benjamín 2º año', 'elite', 'A', 5, '2027-01-03', '19:00', 'Bigastro', 'Campo C', 'Catral Castrum CF', 'Club Costa City');

-- ── Fase final (los equipos se ponen después, a mano, con «Cambiar equipos»; 
--    la final y el 3er puesto se rellenan solos al acabar las semifinales) ──
-- #375 · 19:45 · Campo A (Bigastro) · Semifinal 1 · 1º A contra 2º B
select pg_temp.cruce('Benjamín 2º año', 'elite', 'semifinal', 1, '2027-01-03', '19:45', 'Bigastro', 'Campo A');
-- #376 · 19:45 · Campo B (Bigastro) · Semifinal 2 · 1º B contra 2º A
select pg_temp.cruce('Benjamín 2º año', 'elite', 'semifinal', 2, '2027-01-03', '19:45', 'Bigastro', 'Campo B');
-- #377 · 20:15 · Campo A (Bigastro) · 3er y 4º puesto · perdedores de las semifinales
select pg_temp.cruce('Benjamín 2º año', 'elite', 'tercer_puesto', 1, '2027-01-03', '20:15', 'Bigastro', 'Campo A');
-- #378 · 20:15 · Campo B (Bigastro) · GRAN FINAL · ganadores de las semifinales
select pg_temp.cruce('Benjamín 2º año', 'elite', 'final', 1, '2027-01-03', '20:15', 'Bigastro', 'Campo B');
-- Los dos grupos comparten esta fase final (se guarda en el grupo A y el grupo B apunta a él)
select pg_temp.unir_grupos('Benjamín 2º año', 'elite');

-- ════════════════════════════════════════════════════════════════════════════
-- INFANTIL F11 · NIVEL MEDIO - ÉLITE
-- Domingo 3 de enero · todo el día
-- Campo A del cartel = Granja de Rocamora · Grupo A
-- Campo B del cartel = Rafal · Grupo B
-- Fase final, semifinales y trofeos en Rafal
-- Grupo A (5 equipos): CFS El Progreso, EF Los Alcázares, Garra Ilicitana CF, Kelme CF, SCD Intangco
-- Grupo B (5 equipos): CF Albatera Sporting, CF Rafal, EF Santa Ana, Elda Unión CF, Maped Academy
-- 20 partidos de liga (de 45 en 45 minutos) · comida 15:00 – 16:00 + 4 de fase final · Entrega de trofeos: 21:00 h
-- ════════════════════════════════════════════════════════════════════════════

-- ── Liga ──
-- #379 · Partido 1 de 20 · 09:00 · Campo A (Granja de Rocamora) · Grupo A · Jornada 1
--      Garra Ilicitana CF  contra  SCD Intangco
select pg_temp.partido('Infantil F11', 'medio_elite', 'A', 1, '2027-01-03', '09:00', 'Granja de Rocamora', 'Campo A', 'Garra Ilicitana CF', 'SCD Intangco');
-- #380 · Partido 2 de 20 · 09:00 · Campo B (Rafal) · Grupo B · Jornada 1
--      CF Albatera Sporting  contra  CF Rafal
select pg_temp.partido('Infantil F11', 'medio_elite', 'B', 1, '2027-01-03', '09:00', 'Rafal', 'Campo B', 'CF Albatera Sporting', 'CF Rafal');
-- #381 · Partido 3 de 20 · 09:45 · Campo A (Granja de Rocamora) · Grupo A · Jornada 1
--      Kelme CF  contra  CFS El Progreso
select pg_temp.partido('Infantil F11', 'medio_elite', 'A', 1, '2027-01-03', '09:45', 'Granja de Rocamora', 'Campo A', 'Kelme CF', 'CFS El Progreso');
-- #382 · Partido 4 de 20 · 09:45 · Campo B (Rafal) · Grupo B · Jornada 1
--      Elda Unión CF  contra  EF Santa Ana   («EF Santa Ana – Cartagena» en el cartel)
select pg_temp.partido('Infantil F11', 'medio_elite', 'B', 1, '2027-01-03', '09:45', 'Rafal', 'Campo B', 'Elda Unión CF', 'EF Santa Ana');
-- #383 · Partido 5 de 20 · 10:30 · Campo A (Granja de Rocamora) · Grupo A · Jornada 2
--      SCD Intangco  contra  EF Los Alcázares
select pg_temp.partido('Infantil F11', 'medio_elite', 'A', 2, '2027-01-03', '10:30', 'Granja de Rocamora', 'Campo A', 'SCD Intangco', 'EF Los Alcázares');
-- #384 · Partido 6 de 20 · 10:30 · Campo B (Rafal) · Grupo B · Jornada 2
--      CF Albatera Sporting  contra  Maped Academy
select pg_temp.partido('Infantil F11', 'medio_elite', 'B', 2, '2027-01-03', '10:30', 'Rafal', 'Campo B', 'CF Albatera Sporting', 'Maped Academy');
-- #385 · Partido 7 de 20 · 11:15 · Campo A (Granja de Rocamora) · Grupo A · Jornada 2
--      Garra Ilicitana CF  contra  Kelme CF
select pg_temp.partido('Infantil F11', 'medio_elite', 'A', 2, '2027-01-03', '11:15', 'Granja de Rocamora', 'Campo A', 'Garra Ilicitana CF', 'Kelme CF');
-- #386 · Partido 8 de 20 · 11:15 · Campo B (Rafal) · Grupo B · Jornada 2
--      CF Rafal  contra  Elda Unión CF
select pg_temp.partido('Infantil F11', 'medio_elite', 'B', 2, '2027-01-03', '11:15', 'Rafal', 'Campo B', 'CF Rafal', 'Elda Unión CF');
-- #387 · Partido 9 de 20 · 12:00 · Campo A (Granja de Rocamora) · Grupo A · Jornada 3
--      CFS El Progreso  contra  EF Los Alcázares
select pg_temp.partido('Infantil F11', 'medio_elite', 'A', 3, '2027-01-03', '12:00', 'Granja de Rocamora', 'Campo A', 'CFS El Progreso', 'EF Los Alcázares');
-- #388 · Partido 10 de 20 · 12:00 · Campo B (Rafal) · Grupo B · Jornada 3
--      Maped Academy  contra  EF Santa Ana   («EF Santa Ana – Cartagena» en el cartel)
select pg_temp.partido('Infantil F11', 'medio_elite', 'B', 3, '2027-01-03', '12:00', 'Rafal', 'Campo B', 'Maped Academy', 'EF Santa Ana');
-- #389 · Partido 11 de 20 · 12:45 · Campo A (Granja de Rocamora) · Grupo A · Jornada 3
--      Kelme CF  contra  SCD Intangco
select pg_temp.partido('Infantil F11', 'medio_elite', 'A', 3, '2027-01-03', '12:45', 'Granja de Rocamora', 'Campo A', 'Kelme CF', 'SCD Intangco');
-- #390 · Partido 12 de 20 · 12:45 · Campo B (Rafal) · Grupo B · Jornada 3
--      Elda Unión CF  contra  CF Albatera Sporting
select pg_temp.partido('Infantil F11', 'medio_elite', 'B', 3, '2027-01-03', '12:45', 'Rafal', 'Campo B', 'Elda Unión CF', 'CF Albatera Sporting');
-- #391 · Partido 13 de 20 · 13:30 · Campo A (Granja de Rocamora) · Grupo A · Jornada 4
--      CFS El Progreso  contra  Garra Ilicitana CF
select pg_temp.partido('Infantil F11', 'medio_elite', 'A', 4, '2027-01-03', '13:30', 'Granja de Rocamora', 'Campo A', 'CFS El Progreso', 'Garra Ilicitana CF');
-- #392 · Partido 14 de 20 · 13:30 · Campo B (Rafal) · Grupo B · Jornada 4
--      EF Santa Ana  contra  CF Rafal   («EF Santa Ana – Cartagena» en el cartel)
select pg_temp.partido('Infantil F11', 'medio_elite', 'B', 4, '2027-01-03', '13:30', 'Rafal', 'Campo B', 'EF Santa Ana', 'CF Rafal');
-- #393 · Partido 15 de 20 · 14:15 · Campo A (Granja de Rocamora) · Grupo A · Jornada 4
--      EF Los Alcázares  contra  Kelme CF
select pg_temp.partido('Infantil F11', 'medio_elite', 'A', 4, '2027-01-03', '14:15', 'Granja de Rocamora', 'Campo A', 'EF Los Alcázares', 'Kelme CF');
-- #394 · Partido 16 de 20 · 14:15 · Campo B (Rafal) · Grupo B · Jornada 4
--      Maped Academy  contra  Elda Unión CF
select pg_temp.partido('Infantil F11', 'medio_elite', 'B', 4, '2027-01-03', '14:15', 'Rafal', 'Campo B', 'Maped Academy', 'Elda Unión CF');
-- #395 · Partido 17 de 20 · 16:00 · Campo A (Granja de Rocamora) · Grupo A · Jornada 5
--      SCD Intangco  contra  CFS El Progreso
select pg_temp.partido('Infantil F11', 'medio_elite', 'A', 5, '2027-01-03', '16:00', 'Granja de Rocamora', 'Campo A', 'SCD Intangco', 'CFS El Progreso');
-- #396 · Partido 18 de 20 · 16:00 · Campo B (Rafal) · Grupo B · Jornada 5
--      EF Santa Ana  contra  CF Albatera Sporting   («EF Santa Ana – Cartagena» en el cartel)
select pg_temp.partido('Infantil F11', 'medio_elite', 'B', 5, '2027-01-03', '16:00', 'Rafal', 'Campo B', 'EF Santa Ana', 'CF Albatera Sporting');
-- #397 · Partido 19 de 20 · 16:45 · Campo A (Granja de Rocamora) · Grupo A · Jornada 5
--      EF Los Alcázares  contra  Garra Ilicitana CF
select pg_temp.partido('Infantil F11', 'medio_elite', 'A', 5, '2027-01-03', '16:45', 'Granja de Rocamora', 'Campo A', 'EF Los Alcázares', 'Garra Ilicitana CF');
-- #398 · Partido 20 de 20 · 16:45 · Campo B (Rafal) · Grupo B · Jornada 5
--      CF Rafal  contra  Maped Academy
select pg_temp.partido('Infantil F11', 'medio_elite', 'B', 5, '2027-01-03', '16:45', 'Rafal', 'Campo B', 'CF Rafal', 'Maped Academy');

-- ── Fase final (los equipos se ponen después, a mano, con «Cambiar equipos»; 
--    la final y el 3er puesto se rellenan solos al acabar las semifinales) ──
-- #399 · 18:30 · Campo A (Rafal) · Semifinal 1 · 1º A contra 2º B
select pg_temp.cruce('Infantil F11', 'medio_elite', 'semifinal', 1, '2027-01-03', '18:30', 'Rafal', 'Campo A');
-- #400 · 19:15 · Campo A (Rafal) · Semifinal 2 · 1º B contra 2º A
select pg_temp.cruce('Infantil F11', 'medio_elite', 'semifinal', 2, '2027-01-03', '19:15', 'Rafal', 'Campo A');
-- #401 · 20:00 · Campo A (Rafal) · 3er y 4º puesto (a penaltis) · perdedores de las semifinales
select pg_temp.cruce('Infantil F11', 'medio_elite', 'tercer_puesto', 1, '2027-01-03', '20:00', 'Rafal', 'Campo A');
-- #402 · 20:15 · Campo A (Rafal) · GRAN FINAL · ganadores de las semifinales
select pg_temp.cruce('Infantil F11', 'medio_elite', 'final', 1, '2027-01-03', '20:15', 'Rafal', 'Campo A');
-- Los dos grupos comparten esta fase final (se guarda en el grupo A y el grupo B apunta a él)
select pg_temp.unir_grupos('Infantil F11', 'medio_elite');

commit;

-- ---------------------------------------------------------------------
-- 5. Resumen: cuántos partidos hay ahora de cada categoría en estos días
--    (tiene que salir 180 de liga y 54 de fase final)
-- ---------------------------------------------------------------------
select c.nombre as categoria, l.nivel_id as nivel, coalesce(l.grupo, '-') as grupo,
       count(*) filter (where p.fase = 'liga') as liga,
       count(*) filter (where p.fase <> 'liga') as fase_final,
       to_char(min(p.hora) at time zone 'Europe/Madrid', 'DD/MM HH24:MI') as primero,
       to_char(max(p.hora) at time zone 'Europe/Madrid', 'DD/MM HH24:MI') as ultimo
  from partidos p
  join ligas l on l.id = p.liga_id
  join categorias c on c.id = l.categoria_id
 where l.torneo_id = '94a7b901-4bae-4337-99a0-fb57c35a398b'
   and (p.hora at time zone 'Europe/Madrid')::date in ('2027-01-02', '2027-01-03')
 group by c.nombre, c.orden, l.nivel_id, l.grupo
 order by c.orden, l.nivel_id, l.grupo;
