-- =====================================================================
-- 28_1 · Horarios del sábado 26 y domingo 27 de diciembre · IV Torneo Navideño 26-27
--
-- Parte 1 de 2. La parte 2 (28_2) tiene el sábado 2 y el domingo 3 de enero.
--
-- Copiados de los 8 carteles de esos días. Crea 131 partidos de liga y
-- 37 de fase final (semifinales, consolación, 3er puesto y final):
-- 168 en total.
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
--   · Prebenjamín 1º Medio es un grupo único de 6: no tiene semifinales. La
--     final (1º–2º), el 3er puesto (3º–4º) y el 5º–6º (guardado como
--     «Consolación 1») se rellenan a mano al acabar la liga.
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
--   Sábado 26 dic   Benjamín 1º año · Medio                   20 de liga + 4 de fase final
--   Sábado 26 dic   Benjamín 2º año · Medio                   20 de liga + 4 de fase final
--   Sábado 26 dic   Infantil F11 · Iniciación - Medio         20 de liga + 4 de fase final
--   Domingo 27 dic  Prebenjamín 1º año · Iniciación           12 de liga + 6 de fase final
--   Domingo 27 dic  Prebenjamín 1º año · Medio                15 de liga + 3 de fase final
--   Domingo 27 dic  Prebenjamín 2º año · Iniciación           12 de liga + 6 de fase final
--   Domingo 27 dic  Prebenjamín 2º año · Medio                20 de liga + 4 de fase final
--   Domingo 27 dic  Prebenjamín 2º año · Élite                12 de liga + 6 de fase final
-- =====================================================================

-- PARA BORRARLOS (solo si hay que volver a ejecutar este SQL; quita los
-- dos guiones de cada línea, ejecútalo solo y luego ejecuta el SQL entero):
-- update ligas set final_en = null where torneo_id = '94a7b901-4bae-4337-99a0-fb57c35a398b' and final_en in (select liga_id from partidos where (hora at time zone 'Europe/Madrid')::date in ('2026-12-26', '2026-12-27'));
-- delete from partidos where liga_id in (select id from ligas where torneo_id = '94a7b901-4bae-4337-99a0-fb57c35a398b') and (hora at time zone 'Europe/Madrid')::date in ('2026-12-26', '2026-12-27');

begin;

-- ---------------------------------------------------------------------
-- 1. Comprobar que aún no hay partidos del torneo en estos días
-- ---------------------------------------------------------------------
do $$
begin
  if exists (select 1 from partidos p join ligas l on l.id = p.liga_id
              where l.torneo_id = '94a7b901-4bae-4337-99a0-fb57c35a398b'
                and (p.hora at time zone 'Europe/Madrid')::date in ('2026-12-26', '2026-12-27')) then
    raise exception 'Ya hay partidos del IV Torneo Navideño en estos días (Sábado 26 dic, Domingo 27 dic). Bórralos antes (bloque PARA BORRARLOS).';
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
-- BENJAMÍN 1º AÑO · NIVEL MEDIO
-- Sábado 26 de diciembre · por la mañana · Sede: Rafal
-- Grupo A (5 equipos): Celtic Elche CF, Elda Unión CF, Garra Ilicitana CF, Ranero CF, SCD Intangco
-- Grupo B (5 equipos): Club Deportivo Cox, Kelme CF, La Alberca FC, Novelda Unión CF, Racing Playa San Juan CD
-- 20 partidos de liga (de 30 en 30 minutos) + 4 de fase final · Entrega de trofeos: 14:00 h
-- ════════════════════════════════════════════════════════════════════════════

-- ── Liga ──
-- #001 · Partido 1 de 20 · 09:00 · Campo A · Grupo B · Jornada 2
--      Novelda Unión CF  contra  Racing Playa San Juan CD
select pg_temp.partido('Benjamín 1º año', 'medio', 'B', 2, '2026-12-26', '09:00', 'Rafal', 'Campo A', 'Novelda Unión CF', 'Racing Playa San Juan CD');
-- #002 · Partido 2 de 20 · 09:00 · Campo B · Grupo A · Jornada 1
--      Garra Ilicitana CF  contra  SCD Intangco
select pg_temp.partido('Benjamín 1º año', 'medio', 'A', 1, '2026-12-26', '09:00', 'Rafal', 'Campo B', 'Garra Ilicitana CF', 'SCD Intangco');
-- #003 · Partido 3 de 20 · 09:00 · Campo C · Grupo B · Jornada 1
--      La Alberca FC  contra  Club Deportivo Cox
select pg_temp.partido('Benjamín 1º año', 'medio', 'B', 1, '2026-12-26', '09:00', 'Rafal', 'Campo C', 'La Alberca FC', 'Club Deportivo Cox');
-- #004 · Partido 4 de 20 · 09:30 · Campo A · Grupo B · Jornada 1
--      Racing Playa San Juan CD  contra  Kelme CF
select pg_temp.partido('Benjamín 1º año', 'medio', 'B', 1, '2026-12-26', '09:30', 'Rafal', 'Campo A', 'Racing Playa San Juan CD', 'Kelme CF');
-- #005 · Partido 5 de 20 · 09:30 · Campo B · Grupo A · Jornada 2
--      Ranero CF  contra  Garra Ilicitana CF
select pg_temp.partido('Benjamín 1º año', 'medio', 'A', 2, '2026-12-26', '09:30', 'Rafal', 'Campo B', 'Ranero CF', 'Garra Ilicitana CF');
-- #006 · Partido 6 de 20 · 09:30 · Campo C · Grupo A · Jornada 1
--      Celtic Elche CF  contra  Elda Unión CF
select pg_temp.partido('Benjamín 1º año', 'medio', 'A', 1, '2026-12-26', '09:30', 'Rafal', 'Campo C', 'Celtic Elche CF', 'Elda Unión CF');
-- #007 · Partido 7 de 20 · 10:00 · Campo A · Grupo B · Jornada 2
--      Kelme CF  contra  La Alberca FC
select pg_temp.partido('Benjamín 1º año', 'medio', 'B', 2, '2026-12-26', '10:00', 'Rafal', 'Campo A', 'Kelme CF', 'La Alberca FC');
-- #008 · Partido 8 de 20 · 10:00 · Campo B · Grupo B · Jornada 3
--      Club Deportivo Cox  contra  Novelda Unión CF
select pg_temp.partido('Benjamín 1º año', 'medio', 'B', 3, '2026-12-26', '10:00', 'Rafal', 'Campo B', 'Club Deportivo Cox', 'Novelda Unión CF');
-- #009 · Partido 9 de 20 · 10:00 · Campo C · Grupo A · Jornada 2
--      SCD Intangco  contra  Celtic Elche CF
select pg_temp.partido('Benjamín 1º año', 'medio', 'A', 2, '2026-12-26', '10:00', 'Rafal', 'Campo C', 'SCD Intangco', 'Celtic Elche CF');
-- #010 · Partido 10 de 20 · 10:30 · Campo A · Grupo B · Jornada 3
--      La Alberca FC  contra  Racing Playa San Juan CD
select pg_temp.partido('Benjamín 1º año', 'medio', 'B', 3, '2026-12-26', '10:30', 'Rafal', 'Campo A', 'La Alberca FC', 'Racing Playa San Juan CD');
-- #011 · Partido 11 de 20 · 10:30 · Campo B · Grupo A · Jornada 3
--      Elda Unión CF  contra  Ranero CF
select pg_temp.partido('Benjamín 1º año', 'medio', 'A', 3, '2026-12-26', '10:30', 'Rafal', 'Campo B', 'Elda Unión CF', 'Ranero CF');
-- #012 · Partido 12 de 20 · 11:00 · Campo A · Grupo A · Jornada 3
--      Garra Ilicitana CF  contra  Celtic Elche CF
select pg_temp.partido('Benjamín 1º año', 'medio', 'A', 3, '2026-12-26', '11:00', 'Rafal', 'Campo A', 'Garra Ilicitana CF', 'Celtic Elche CF');
-- #013 · Partido 13 de 20 · 11:00 · Campo B · Grupo A · Jornada 4
--      SCD Intangco  contra  Elda Unión CF
select pg_temp.partido('Benjamín 1º año', 'medio', 'A', 4, '2026-12-26', '11:00', 'Rafal', 'Campo B', 'SCD Intangco', 'Elda Unión CF');
-- #014 · Partido 14 de 20 · 11:00 · Campo C · Grupo B · Jornada 4
--      Kelme CF  contra  Novelda Unión CF
select pg_temp.partido('Benjamín 1º año', 'medio', 'B', 4, '2026-12-26', '11:00', 'Rafal', 'Campo C', 'Kelme CF', 'Novelda Unión CF');
-- #015 · Partido 15 de 20 · 11:30 · Campo A · Grupo B · Jornada 4
--      Racing Playa San Juan CD  contra  Club Deportivo Cox
select pg_temp.partido('Benjamín 1º año', 'medio', 'B', 4, '2026-12-26', '11:30', 'Rafal', 'Campo A', 'Racing Playa San Juan CD', 'Club Deportivo Cox');
-- #016 · Partido 16 de 20 · 11:30 · Campo B · Grupo A · Jornada 5
--      Ranero CF  contra  SCD Intangco
select pg_temp.partido('Benjamín 1º año', 'medio', 'A', 5, '2026-12-26', '11:30', 'Rafal', 'Campo B', 'Ranero CF', 'SCD Intangco');
-- #017 · Partido 17 de 20 · 11:30 · Campo C · Grupo B · Jornada 5
--      Novelda Unión CF  contra  La Alberca FC
select pg_temp.partido('Benjamín 1º año', 'medio', 'B', 5, '2026-12-26', '11:30', 'Rafal', 'Campo C', 'Novelda Unión CF', 'La Alberca FC');
-- #018 · Partido 18 de 20 · 12:00 · Campo A · Grupo B · Jornada 5
--      Club Deportivo Cox  contra  Kelme CF
select pg_temp.partido('Benjamín 1º año', 'medio', 'B', 5, '2026-12-26', '12:00', 'Rafal', 'Campo A', 'Club Deportivo Cox', 'Kelme CF');
-- #019 · Partido 19 de 20 · 12:00 · Campo B · Grupo A · Jornada 4
--      Celtic Elche CF  contra  Ranero CF
select pg_temp.partido('Benjamín 1º año', 'medio', 'A', 4, '2026-12-26', '12:00', 'Rafal', 'Campo B', 'Celtic Elche CF', 'Ranero CF');
-- #020 · Partido 20 de 20 · 12:00 · Campo C · Grupo A · Jornada 5
--      Elda Unión CF  contra  Garra Ilicitana CF
select pg_temp.partido('Benjamín 1º año', 'medio', 'A', 5, '2026-12-26', '12:00', 'Rafal', 'Campo C', 'Elda Unión CF', 'Garra Ilicitana CF');

-- ── Fase final (los equipos se ponen después, a mano, con «Cambiar equipos»; 
--    la final y el 3er puesto se rellenan solos al acabar las semifinales) ──
-- #021 · 12:50 · Campo A (Rafal) · Semifinal 1 · 1º A contra 2º B
select pg_temp.cruce('Benjamín 1º año', 'medio', 'semifinal', 1, '2026-12-26', '12:50', 'Rafal', 'Campo A');
-- #022 · 12:50 · Campo B (Rafal) · Semifinal 2 · 1º B contra 2º A
select pg_temp.cruce('Benjamín 1º año', 'medio', 'semifinal', 2, '2026-12-26', '12:50', 'Rafal', 'Campo B');
-- #023 · 13:30 · Campo A (Rafal) · 3er y 4º puesto · perdedores de las semifinales
select pg_temp.cruce('Benjamín 1º año', 'medio', 'tercer_puesto', 1, '2026-12-26', '13:30', 'Rafal', 'Campo A');
-- #024 · 13:30 · Campo B (Rafal) · GRAN FINAL · ganadores de las semifinales
select pg_temp.cruce('Benjamín 1º año', 'medio', 'final', 1, '2026-12-26', '13:30', 'Rafal', 'Campo B');
-- Los dos grupos comparten esta fase final (se guarda en el grupo A y el grupo B apunta a él)
select pg_temp.unir_grupos('Benjamín 1º año', 'medio');

-- ════════════════════════════════════════════════════════════════════════════
-- BENJAMÍN 2º AÑO · NIVEL MEDIO
-- Sábado 26 de diciembre · por la tarde · Sede: Rafal
-- Grupo A (5 equipos): Bigastro CF, CF Albatera Sporting, Cartagena Promesas Academy, Kelme CF, Peñaraval CF
-- Grupo B (5 equipos): CD Dolores, CF Rafal, Club Costa City, Internacionale Orihuela CD, SCD Intangco
-- 20 partidos de liga (de 30 en 30 minutos) + 4 de fase final · Entrega de trofeos: 21:00 h
-- ════════════════════════════════════════════════════════════════════════════

-- ── Liga ──
-- #025 · Partido 1 de 20 · 16:00 · Campo A · Grupo B · Jornada 2
--      Internacionale Orihuela CD  contra  SCD Intangco
select pg_temp.partido('Benjamín 2º año', 'medio', 'B', 2, '2026-12-26', '16:00', 'Rafal', 'Campo A', 'Internacionale Orihuela CD', 'SCD Intangco');
-- #026 · Partido 2 de 20 · 16:00 · Campo B · Grupo A · Jornada 1
--      CF Albatera Sporting  contra  Peñaraval CF
select pg_temp.partido('Benjamín 2º año', 'medio', 'A', 1, '2026-12-26', '16:00', 'Rafal', 'Campo B', 'CF Albatera Sporting', 'Peñaraval CF');
-- #027 · Partido 3 de 20 · 16:00 · Campo C · Grupo B · Jornada 1
--      CD Dolores  contra  CF Rafal
select pg_temp.partido('Benjamín 2º año', 'medio', 'B', 1, '2026-12-26', '16:00', 'Rafal', 'Campo C', 'CD Dolores', 'CF Rafal');
-- #028 · Partido 4 de 20 · 16:30 · Campo A · Grupo B · Jornada 1
--      SCD Intangco  contra  Club Costa City
select pg_temp.partido('Benjamín 2º año', 'medio', 'B', 1, '2026-12-26', '16:30', 'Rafal', 'Campo A', 'SCD Intangco', 'Club Costa City');
-- #029 · Partido 5 de 20 · 16:30 · Campo B · Grupo A · Jornada 2
--      Kelme CF  contra  CF Albatera Sporting
select pg_temp.partido('Benjamín 2º año', 'medio', 'A', 2, '2026-12-26', '16:30', 'Rafal', 'Campo B', 'Kelme CF', 'CF Albatera Sporting');
-- #030 · Partido 6 de 20 · 16:30 · Campo C · Grupo A · Jornada 1
--      Bigastro CF  contra  Cartagena Promesas Academy
select pg_temp.partido('Benjamín 2º año', 'medio', 'A', 1, '2026-12-26', '16:30', 'Rafal', 'Campo C', 'Bigastro CF', 'Cartagena Promesas Academy');
-- #031 · Partido 7 de 20 · 17:00 · Campo A · Grupo B · Jornada 2
--      Club Costa City  contra  CD Dolores
select pg_temp.partido('Benjamín 2º año', 'medio', 'B', 2, '2026-12-26', '17:00', 'Rafal', 'Campo A', 'Club Costa City', 'CD Dolores');
-- #032 · Partido 8 de 20 · 17:00 · Campo B · Grupo B · Jornada 3
--      CF Rafal  contra  Internacionale Orihuela CD
select pg_temp.partido('Benjamín 2º año', 'medio', 'B', 3, '2026-12-26', '17:00', 'Rafal', 'Campo B', 'CF Rafal', 'Internacionale Orihuela CD');
-- #033 · Partido 9 de 20 · 17:00 · Campo C · Grupo A · Jornada 2
--      Peñaraval CF  contra  Bigastro CF
select pg_temp.partido('Benjamín 2º año', 'medio', 'A', 2, '2026-12-26', '17:00', 'Rafal', 'Campo C', 'Peñaraval CF', 'Bigastro CF');
-- #034 · Partido 10 de 20 · 17:30 · Campo A · Grupo B · Jornada 3
--      CD Dolores  contra  SCD Intangco
select pg_temp.partido('Benjamín 2º año', 'medio', 'B', 3, '2026-12-26', '17:30', 'Rafal', 'Campo A', 'CD Dolores', 'SCD Intangco');
-- #035 · Partido 11 de 20 · 17:30 · Campo B · Grupo A · Jornada 3
--      Cartagena Promesas Academy  contra  Kelme CF
select pg_temp.partido('Benjamín 2º año', 'medio', 'A', 3, '2026-12-26', '17:30', 'Rafal', 'Campo B', 'Cartagena Promesas Academy', 'Kelme CF');
-- #036 · Partido 12 de 20 · 18:00 · Campo A · Grupo A · Jornada 3
--      CF Albatera Sporting  contra  Bigastro CF
select pg_temp.partido('Benjamín 2º año', 'medio', 'A', 3, '2026-12-26', '18:00', 'Rafal', 'Campo A', 'CF Albatera Sporting', 'Bigastro CF');
-- #037 · Partido 13 de 20 · 18:00 · Campo B · Grupo A · Jornada 4
--      Peñaraval CF  contra  Cartagena Promesas Academy
select pg_temp.partido('Benjamín 2º año', 'medio', 'A', 4, '2026-12-26', '18:00', 'Rafal', 'Campo B', 'Peñaraval CF', 'Cartagena Promesas Academy');
-- #038 · Partido 14 de 20 · 18:00 · Campo C · Grupo B · Jornada 4
--      Club Costa City  contra  Internacionale Orihuela CD
select pg_temp.partido('Benjamín 2º año', 'medio', 'B', 4, '2026-12-26', '18:00', 'Rafal', 'Campo C', 'Club Costa City', 'Internacionale Orihuela CD');
-- #039 · Partido 15 de 20 · 18:30 · Campo A · Grupo B · Jornada 4
--      SCD Intangco  contra  CF Rafal
select pg_temp.partido('Benjamín 2º año', 'medio', 'B', 4, '2026-12-26', '18:30', 'Rafal', 'Campo A', 'SCD Intangco', 'CF Rafal');
-- #040 · Partido 16 de 20 · 18:30 · Campo B · Grupo A · Jornada 5
--      Kelme CF  contra  Peñaraval CF
select pg_temp.partido('Benjamín 2º año', 'medio', 'A', 5, '2026-12-26', '18:30', 'Rafal', 'Campo B', 'Kelme CF', 'Peñaraval CF');
-- #041 · Partido 17 de 20 · 18:30 · Campo C · Grupo B · Jornada 5
--      Internacionale Orihuela CD  contra  CD Dolores
select pg_temp.partido('Benjamín 2º año', 'medio', 'B', 5, '2026-12-26', '18:30', 'Rafal', 'Campo C', 'Internacionale Orihuela CD', 'CD Dolores');
-- #042 · Partido 18 de 20 · 19:00 · Campo A · Grupo B · Jornada 5
--      CF Rafal  contra  Club Costa City
select pg_temp.partido('Benjamín 2º año', 'medio', 'B', 5, '2026-12-26', '19:00', 'Rafal', 'Campo A', 'CF Rafal', 'Club Costa City');
-- #043 · Partido 19 de 20 · 19:00 · Campo B · Grupo A · Jornada 4
--      Bigastro CF  contra  Kelme CF
select pg_temp.partido('Benjamín 2º año', 'medio', 'A', 4, '2026-12-26', '19:00', 'Rafal', 'Campo B', 'Bigastro CF', 'Kelme CF');
-- #044 · Partido 20 de 20 · 19:00 · Campo C · Grupo A · Jornada 5
--      Cartagena Promesas Academy  contra  CF Albatera Sporting
select pg_temp.partido('Benjamín 2º año', 'medio', 'A', 5, '2026-12-26', '19:00', 'Rafal', 'Campo C', 'Cartagena Promesas Academy', 'CF Albatera Sporting');

-- ── Fase final (los equipos se ponen después, a mano, con «Cambiar equipos»; 
--    la final y el 3er puesto se rellenan solos al acabar las semifinales) ──
-- #045 · 19:50 · Campo A (Rafal) · Semifinal 1 · 1º A contra 2º B
select pg_temp.cruce('Benjamín 2º año', 'medio', 'semifinal', 1, '2026-12-26', '19:50', 'Rafal', 'Campo A');
-- #046 · 19:50 · Campo B (Rafal) · Semifinal 2 · 1º B contra 2º A
select pg_temp.cruce('Benjamín 2º año', 'medio', 'semifinal', 2, '2026-12-26', '19:50', 'Rafal', 'Campo B');
-- #047 · 20:30 · Campo A (Rafal) · 3er y 4º puesto · perdedores de las semifinales
select pg_temp.cruce('Benjamín 2º año', 'medio', 'tercer_puesto', 1, '2026-12-26', '20:30', 'Rafal', 'Campo A');
-- #048 · 20:30 · Campo B (Rafal) · GRAN FINAL · ganadores de las semifinales
select pg_temp.cruce('Benjamín 2º año', 'medio', 'final', 1, '2026-12-26', '20:30', 'Rafal', 'Campo B');
-- Los dos grupos comparten esta fase final (se guarda en el grupo A y el grupo B apunta a él)
select pg_temp.unir_grupos('Benjamín 2º año', 'medio');

-- ════════════════════════════════════════════════════════════════════════════
-- INFANTIL F11 · NIVEL INICIACIÓN - MEDIO
-- Sábado 26 de diciembre · todo el día
-- Campo A del cartel = Albatera · Grupo A
-- Campo B del cartel = Granja de Rocamora · Grupo B
-- Fase final, semifinales y trofeos en Albatera
-- Grupo A (5 equipos): CF Albatera Sporting, CF Rafal, Celtic Elche CF, Interfutur Football Performance Group B, Promesas Elche
-- Grupo B (5 equipos): Elite Football Performance Group A, Granja de Rocamora CF, Ovejos FC, SCD Intangco, Sporting Saladar
-- 20 partidos de liga (de 45 en 45 minutos) · comida 15:00 – 16:00 + 4 de fase final · Entrega de trofeos: 21:00 h
-- ════════════════════════════════════════════════════════════════════════════

-- ── Liga ──
-- #049 · Partido 1 de 20 · 09:00 · Campo A (Albatera) · Grupo A · Jornada 1
--      Celtic Elche CF  contra  CF Albatera Sporting
select pg_temp.partido('Infantil F11', 'iniciacion_medio', 'A', 1, '2026-12-26', '09:00', 'Albatera', 'Campo A', 'Celtic Elche CF', 'CF Albatera Sporting');
-- #050 · Partido 2 de 20 · 09:00 · Campo B (Granja de Rocamora) · Grupo B · Jornada 1
--      Ovejos FC  contra  Granja de Rocamora CF
select pg_temp.partido('Infantil F11', 'iniciacion_medio', 'B', 1, '2026-12-26', '09:00', 'Granja de Rocamora', 'Campo B', 'Ovejos FC', 'Granja de Rocamora CF');
-- #051 · Partido 3 de 20 · 09:45 · Campo A (Albatera) · Grupo A · Jornada 1
--      CF Rafal  contra  Promesas Elche
select pg_temp.partido('Infantil F11', 'iniciacion_medio', 'A', 1, '2026-12-26', '09:45', 'Albatera', 'Campo A', 'CF Rafal', 'Promesas Elche');
-- #052 · Partido 4 de 20 · 09:45 · Campo B (Granja de Rocamora) · Grupo B · Jornada 1
--      SCD Intangco  contra  Sporting Saladar
select pg_temp.partido('Infantil F11', 'iniciacion_medio', 'B', 1, '2026-12-26', '09:45', 'Granja de Rocamora', 'Campo B', 'SCD Intangco', 'Sporting Saladar');
-- #053 · Partido 5 de 20 · 10:30 · Campo A (Albatera) · Grupo A · Jornada 2
--      CF Albatera Sporting  contra  Interfutur Football Performance Group B   («Inter. Football Perf. Group-B» en el cartel)
select pg_temp.partido('Infantil F11', 'iniciacion_medio', 'A', 2, '2026-12-26', '10:30', 'Albatera', 'Campo A', 'CF Albatera Sporting', 'Interfutur Football Performance Group B');
-- #054 · Partido 6 de 20 · 10:30 · Campo B (Granja de Rocamora) · Grupo B · Jornada 2
--      Ovejos FC  contra  Elite Football Performance Group A   («Elite Football Perf. Group-A» en el cartel)
select pg_temp.partido('Infantil F11', 'iniciacion_medio', 'B', 2, '2026-12-26', '10:30', 'Granja de Rocamora', 'Campo B', 'Ovejos FC', 'Elite Football Performance Group A');
-- #055 · Partido 7 de 20 · 11:15 · Campo A (Albatera) · Grupo A · Jornada 2
--      Celtic Elche CF  contra  CF Rafal
select pg_temp.partido('Infantil F11', 'iniciacion_medio', 'A', 2, '2026-12-26', '11:15', 'Albatera', 'Campo A', 'Celtic Elche CF', 'CF Rafal');
-- #056 · Partido 8 de 20 · 11:15 · Campo B (Granja de Rocamora) · Grupo B · Jornada 2
--      Granja de Rocamora CF  contra  SCD Intangco
select pg_temp.partido('Infantil F11', 'iniciacion_medio', 'B', 2, '2026-12-26', '11:15', 'Granja de Rocamora', 'Campo B', 'Granja de Rocamora CF', 'SCD Intangco');
-- #057 · Partido 9 de 20 · 12:00 · Campo A (Albatera) · Grupo A · Jornada 3
--      Interfutur Football Performance Group B  contra  Promesas Elche   («Inter. Football Perf. Group-B» en el cartel)
select pg_temp.partido('Infantil F11', 'iniciacion_medio', 'A', 3, '2026-12-26', '12:00', 'Albatera', 'Campo A', 'Interfutur Football Performance Group B', 'Promesas Elche');
-- #058 · Partido 10 de 20 · 12:00 · Campo B (Granja de Rocamora) · Grupo B · Jornada 3
--      Elite Football Performance Group A  contra  Sporting Saladar   («Elite Football Perf. Group-A» en el cartel)
select pg_temp.partido('Infantil F11', 'iniciacion_medio', 'B', 3, '2026-12-26', '12:00', 'Granja de Rocamora', 'Campo B', 'Elite Football Performance Group A', 'Sporting Saladar');
-- #059 · Partido 11 de 20 · 12:45 · Campo A (Albatera) · Grupo A · Jornada 3
--      CF Albatera Sporting  contra  CF Rafal
select pg_temp.partido('Infantil F11', 'iniciacion_medio', 'A', 3, '2026-12-26', '12:45', 'Albatera', 'Campo A', 'CF Albatera Sporting', 'CF Rafal');
-- #060 · Partido 12 de 20 · 12:45 · Campo B (Granja de Rocamora) · Grupo B · Jornada 3
--      SCD Intangco  contra  Ovejos FC
select pg_temp.partido('Infantil F11', 'iniciacion_medio', 'B', 3, '2026-12-26', '12:45', 'Granja de Rocamora', 'Campo B', 'SCD Intangco', 'Ovejos FC');
-- #061 · Partido 13 de 20 · 13:30 · Campo A (Albatera) · Grupo A · Jornada 4
--      Promesas Elche  contra  Celtic Elche CF
select pg_temp.partido('Infantil F11', 'iniciacion_medio', 'A', 4, '2026-12-26', '13:30', 'Albatera', 'Campo A', 'Promesas Elche', 'Celtic Elche CF');
-- #062 · Partido 14 de 20 · 13:30 · Campo B (Granja de Rocamora) · Grupo B · Jornada 4
--      Sporting Saladar  contra  Granja de Rocamora CF
select pg_temp.partido('Infantil F11', 'iniciacion_medio', 'B', 4, '2026-12-26', '13:30', 'Granja de Rocamora', 'Campo B', 'Sporting Saladar', 'Granja de Rocamora CF');
-- #063 · Partido 15 de 20 · 14:15 · Campo A (Albatera) · Grupo A · Jornada 4
--      CF Rafal  contra  Interfutur Football Performance Group B   («Inter. Football Perf. Group-B» en el cartel)
select pg_temp.partido('Infantil F11', 'iniciacion_medio', 'A', 4, '2026-12-26', '14:15', 'Albatera', 'Campo A', 'CF Rafal', 'Interfutur Football Performance Group B');
-- #064 · Partido 16 de 20 · 14:15 · Campo B (Granja de Rocamora) · Grupo B · Jornada 4
--      Elite Football Performance Group A  contra  SCD Intangco   («Elite Football Perf. Group-A» en el cartel)
select pg_temp.partido('Infantil F11', 'iniciacion_medio', 'B', 4, '2026-12-26', '14:15', 'Granja de Rocamora', 'Campo B', 'Elite Football Performance Group A', 'SCD Intangco');
-- #065 · Partido 17 de 20 · 16:00 · Campo A (Albatera) · Grupo A · Jornada 5
--      Promesas Elche  contra  CF Albatera Sporting
select pg_temp.partido('Infantil F11', 'iniciacion_medio', 'A', 5, '2026-12-26', '16:00', 'Albatera', 'Campo A', 'Promesas Elche', 'CF Albatera Sporting');
-- #066 · Partido 18 de 20 · 16:00 · Campo B (Granja de Rocamora) · Grupo B · Jornada 5
--      Sporting Saladar  contra  Ovejos FC
select pg_temp.partido('Infantil F11', 'iniciacion_medio', 'B', 5, '2026-12-26', '16:00', 'Granja de Rocamora', 'Campo B', 'Sporting Saladar', 'Ovejos FC');
-- #067 · Partido 19 de 20 · 16:45 · Campo A (Albatera) · Grupo A · Jornada 5
--      Interfutur Football Performance Group B  contra  Celtic Elche CF   («Inter. Football Perf. Group-B» en el cartel)
select pg_temp.partido('Infantil F11', 'iniciacion_medio', 'A', 5, '2026-12-26', '16:45', 'Albatera', 'Campo A', 'Interfutur Football Performance Group B', 'Celtic Elche CF');
-- #068 · Partido 20 de 20 · 16:45 · Campo B (Granja de Rocamora) · Grupo B · Jornada 5
--      Granja de Rocamora CF  contra  Elite Football Performance Group A   («Elite Football Perf. Group-A» en el cartel)
select pg_temp.partido('Infantil F11', 'iniciacion_medio', 'B', 5, '2026-12-26', '16:45', 'Granja de Rocamora', 'Campo B', 'Granja de Rocamora CF', 'Elite Football Performance Group A');

-- ── Fase final (los equipos se ponen después, a mano, con «Cambiar equipos»; 
--    la final y el 3er puesto se rellenan solos al acabar las semifinales) ──
-- #069 · 18:30 · Campo A (Albatera) · Semifinal 1 · 1º A contra 2º B
select pg_temp.cruce('Infantil F11', 'iniciacion_medio', 'semifinal', 1, '2026-12-26', '18:30', 'Albatera', 'Campo A');
-- #070 · 19:15 · Campo A (Albatera) · Semifinal 2 · 1º B contra 2º A
select pg_temp.cruce('Infantil F11', 'iniciacion_medio', 'semifinal', 2, '2026-12-26', '19:15', 'Albatera', 'Campo A');
-- #071 · 20:00 · Campo A (Albatera) · 3er y 4º puesto (a penaltis) · perdedores de las semifinales
select pg_temp.cruce('Infantil F11', 'iniciacion_medio', 'tercer_puesto', 1, '2026-12-26', '20:00', 'Albatera', 'Campo A');
-- #072 · 20:15 · Campo A (Albatera) · GRAN FINAL · ganadores de las semifinales
select pg_temp.cruce('Infantil F11', 'iniciacion_medio', 'final', 1, '2026-12-26', '20:15', 'Albatera', 'Campo A');
-- Los dos grupos comparten esta fase final (se guarda en el grupo A y el grupo B apunta a él)
select pg_temp.unir_grupos('Infantil F11', 'iniciacion_medio');

-- ════════════════════════════════════════════════════════════════════════════
-- PREBENJAMÍN 1º AÑO · NIVEL INICIACIÓN
-- Domingo 27 de diciembre · por la mañana · Sede: Rafal
-- Grupo A (4 equipos): CD Alcoyano, CD Minerva - Alumbres, Elite Football Performance Group, Selección Atlético de Madrid
-- Grupo B (4 equipos): CD Dolores, CF Rafal, Club Deportivo Lumbreras, Juventus Elx
-- 12 partidos de liga (de 30 en 30 minutos) + 6 de fase final · Entrega de trofeos: 14:00 h
-- ════════════════════════════════════════════════════════════════════════════

-- ── Liga ──
-- #073 · Partido 1 de 12 · 09:00 · Campo A · Grupo B · Jornada 1
--      CF Rafal  contra  CD Dolores
select pg_temp.partido('Prebenjamín 1º año', 'iniciacion', 'B', 1, '2026-12-27', '09:00', 'Rafal', 'Campo A', 'CF Rafal', 'CD Dolores');
-- #074 · Partido 2 de 12 · 09:00 · Campo B · Grupo B · Jornada 1
--      Club Deportivo Lumbreras  contra  Juventus Elx
select pg_temp.partido('Prebenjamín 1º año', 'iniciacion', 'B', 1, '2026-12-27', '09:00', 'Rafal', 'Campo B', 'Club Deportivo Lumbreras', 'Juventus Elx');
-- #075 · Partido 3 de 12 · 09:30 · Campo A · Grupo A · Jornada 1
--      CD Alcoyano  contra  CD Minerva - Alumbres   («CD Minerva-Alumbres» en el cartel)
select pg_temp.partido('Prebenjamín 1º año', 'iniciacion', 'A', 1, '2026-12-27', '09:30', 'Rafal', 'Campo A', 'CD Alcoyano', 'CD Minerva - Alumbres');
-- #076 · Partido 4 de 12 · 09:30 · Campo B · Grupo A · Jornada 1
--      Elite Football Performance Group  contra  Selección Atlético de Madrid   («Elite Football Perf. Group» en el cartel; «Selección Atl. de Madrid» en el cartel)
select pg_temp.partido('Prebenjamín 1º año', 'iniciacion', 'A', 1, '2026-12-27', '09:30', 'Rafal', 'Campo B', 'Elite Football Performance Group', 'Selección Atlético de Madrid');
-- #077 · Partido 5 de 12 · 10:00 · Campo A · Grupo B · Jornada 2
--      CD Dolores  contra  Club Deportivo Lumbreras
select pg_temp.partido('Prebenjamín 1º año', 'iniciacion', 'B', 2, '2026-12-27', '10:00', 'Rafal', 'Campo A', 'CD Dolores', 'Club Deportivo Lumbreras');
-- #078 · Partido 6 de 12 · 10:00 · Campo B · Grupo B · Jornada 2
--      Juventus Elx  contra  CF Rafal
select pg_temp.partido('Prebenjamín 1º año', 'iniciacion', 'B', 2, '2026-12-27', '10:00', 'Rafal', 'Campo B', 'Juventus Elx', 'CF Rafal');
-- #079 · Partido 7 de 12 · 10:30 · Campo A · Grupo A · Jornada 2
--      CD Alcoyano  contra  Elite Football Performance Group   («Elite Football Perf. Group» en el cartel)
select pg_temp.partido('Prebenjamín 1º año', 'iniciacion', 'A', 2, '2026-12-27', '10:30', 'Rafal', 'Campo A', 'CD Alcoyano', 'Elite Football Performance Group');
-- #080 · Partido 8 de 12 · 10:30 · Campo B · Grupo A · Jornada 2
--      CD Minerva - Alumbres  contra  Selección Atlético de Madrid   («CD Minerva-Alumbres» en el cartel; «Selección Atl. de Madrid» en el cartel)
select pg_temp.partido('Prebenjamín 1º año', 'iniciacion', 'A', 2, '2026-12-27', '10:30', 'Rafal', 'Campo B', 'CD Minerva - Alumbres', 'Selección Atlético de Madrid');
-- #081 · Partido 9 de 12 · 11:00 · Campo A · Grupo B · Jornada 3
--      CF Rafal  contra  Club Deportivo Lumbreras
select pg_temp.partido('Prebenjamín 1º año', 'iniciacion', 'B', 3, '2026-12-27', '11:00', 'Rafal', 'Campo A', 'CF Rafal', 'Club Deportivo Lumbreras');
-- #082 · Partido 10 de 12 · 11:00 · Campo B · Grupo B · Jornada 3
--      CD Dolores  contra  Juventus Elx
select pg_temp.partido('Prebenjamín 1º año', 'iniciacion', 'B', 3, '2026-12-27', '11:00', 'Rafal', 'Campo B', 'CD Dolores', 'Juventus Elx');
-- #083 · Partido 11 de 12 · 11:30 · Campo A · Grupo A · Jornada 3
--      Selección Atlético de Madrid  contra  CD Alcoyano   («Selección Atl. de Madrid» en el cartel)
select pg_temp.partido('Prebenjamín 1º año', 'iniciacion', 'A', 3, '2026-12-27', '11:30', 'Rafal', 'Campo A', 'Selección Atlético de Madrid', 'CD Alcoyano');
-- #084 · Partido 12 de 12 · 11:30 · Campo B · Grupo A · Jornada 3
--      CD Minerva - Alumbres  contra  Elite Football Performance Group   («CD Minerva-Alumbres» en el cartel; «Elite Football Perf. Group» en el cartel)
select pg_temp.partido('Prebenjamín 1º año', 'iniciacion', 'A', 3, '2026-12-27', '11:30', 'Rafal', 'Campo B', 'CD Minerva - Alumbres', 'Elite Football Performance Group');

-- ── Fase final (los equipos se ponen después, a mano, con «Cambiar equipos»; 
--    la final y el 3er puesto se rellenan solos al acabar las semifinales) ──
-- #085 · 12:15 · Campo A (Rafal) · Semifinal 1 · 1º A contra 2º B
select pg_temp.cruce('Prebenjamín 1º año', 'iniciacion', 'semifinal', 1, '2026-12-27', '12:15', 'Rafal', 'Campo A');
-- #086 · 12:15 · Campo B (Rafal) · Semifinal 2 · 1º B contra 2º A
select pg_temp.cruce('Prebenjamín 1º año', 'iniciacion', 'semifinal', 2, '2026-12-27', '12:15', 'Rafal', 'Campo B');
-- #087 · 12:45 · Campo A (Rafal) · Consolación 1 · 3º A contra 4º B
select pg_temp.cruce('Prebenjamín 1º año', 'iniciacion', 'consolacion', 1, '2026-12-27', '12:45', 'Rafal', 'Campo A');
-- #088 · 12:45 · Campo B (Rafal) · Consolación 2 · 3º B contra 4º A
select pg_temp.cruce('Prebenjamín 1º año', 'iniciacion', 'consolacion', 2, '2026-12-27', '12:45', 'Rafal', 'Campo B');
-- #089 · 13:15 · Campo A (Rafal) · 3er y 4º puesto · perdedores de las semifinales
select pg_temp.cruce('Prebenjamín 1º año', 'iniciacion', 'tercer_puesto', 1, '2026-12-27', '13:15', 'Rafal', 'Campo A');
-- #090 · 13:15 · Campo B (Rafal) · GRAN FINAL · ganadores de las semifinales
select pg_temp.cruce('Prebenjamín 1º año', 'iniciacion', 'final', 1, '2026-12-27', '13:15', 'Rafal', 'Campo B');
-- Los dos grupos comparten esta fase final (se guarda en el grupo A y el grupo B apunta a él)
select pg_temp.unir_grupos('Prebenjamín 1º año', 'iniciacion');

-- ════════════════════════════════════════════════════════════════════════════
-- PREBENJAMÍN 1º AÑO · NIVEL MEDIO
-- Domingo 27 de diciembre · por la mañana · Sede: Bigastro
-- Grupo único (6 equipos): Bigastro CF, CF Muleño, Racing Santa Barbara, Real Murcia CF, Selección Murciana, UCAM Murcia CF
-- 15 partidos de liga (de 30 en 30 minutos) + 3 de fase final · Entrega de trofeos: 14:15 h
-- ════════════════════════════════════════════════════════════════════════════

-- ── Liga ──
-- #091 · Partido 1 de 15 · 09:00 · Campo A · Grupo único · Jornada 1
--      Bigastro CF  contra  Selección Murciana
select pg_temp.partido('Prebenjamín 1º año', 'medio', null, 1, '2026-12-27', '09:00', 'Bigastro', 'Campo A', 'Bigastro CF', 'Selección Murciana');
-- #092 · Partido 2 de 15 · 09:00 · Campo B · Grupo único · Jornada 1
--      UCAM Murcia CF  contra  Real Murcia CF
select pg_temp.partido('Prebenjamín 1º año', 'medio', null, 1, '2026-12-27', '09:00', 'Bigastro', 'Campo B', 'UCAM Murcia CF', 'Real Murcia CF');
-- #093 · Partido 3 de 15 · 09:30 · Campo A · Grupo único · Jornada 1
--      Racing Santa Barbara  contra  CF Muleño   («Racing Santa Bárbara» en el cartel)
select pg_temp.partido('Prebenjamín 1º año', 'medio', null, 1, '2026-12-27', '09:30', 'Bigastro', 'Campo A', 'Racing Santa Barbara', 'CF Muleño');
-- #094 · Partido 4 de 15 · 10:00 · Campo A · Grupo único · Jornada 3
--      Real Murcia CF  contra  Bigastro CF
select pg_temp.partido('Prebenjamín 1º año', 'medio', null, 3, '2026-12-27', '10:00', 'Bigastro', 'Campo A', 'Real Murcia CF', 'Bigastro CF');
-- #095 · Partido 5 de 15 · 10:00 · Campo B · Grupo único · Jornada 4
--      Selección Murciana  contra  UCAM Murcia CF
select pg_temp.partido('Prebenjamín 1º año', 'medio', null, 4, '2026-12-27', '10:00', 'Bigastro', 'Campo B', 'Selección Murciana', 'UCAM Murcia CF');
-- #096 · Partido 6 de 15 · 10:30 · Campo A · Grupo único · Jornada 2
--      Racing Santa Barbara  contra  Real Murcia CF   («Racing Santa Bárbara» en el cartel)
select pg_temp.partido('Prebenjamín 1º año', 'medio', null, 2, '2026-12-27', '10:30', 'Bigastro', 'Campo A', 'Racing Santa Barbara', 'Real Murcia CF');
-- #097 · Partido 7 de 15 · 10:30 · Campo B · Grupo único · Jornada 2
--      CF Muleño  contra  Selección Murciana
select pg_temp.partido('Prebenjamín 1º año', 'medio', null, 2, '2026-12-27', '10:30', 'Bigastro', 'Campo B', 'CF Muleño', 'Selección Murciana');
-- #098 · Partido 8 de 15 · 11:00 · Campo A · Grupo único · Jornada 2
--      Bigastro CF  contra  UCAM Murcia CF
select pg_temp.partido('Prebenjamín 1º año', 'medio', null, 2, '2026-12-27', '11:00', 'Bigastro', 'Campo A', 'Bigastro CF', 'UCAM Murcia CF');
-- #099 · Partido 9 de 15 · 11:30 · Campo A · Grupo único · Jornada 3
--      Selección Murciana  contra  Racing Santa Barbara   («Racing Santa Bárbara» en el cartel)
select pg_temp.partido('Prebenjamín 1º año', 'medio', null, 3, '2026-12-27', '11:30', 'Bigastro', 'Campo A', 'Selección Murciana', 'Racing Santa Barbara');
-- #100 · Partido 10 de 15 · 11:30 · Campo B · Grupo único · Jornada 4
--      Real Murcia CF  contra  CF Muleño
select pg_temp.partido('Prebenjamín 1º año', 'medio', null, 4, '2026-12-27', '11:30', 'Bigastro', 'Campo B', 'Real Murcia CF', 'CF Muleño');
-- #101 · Partido 11 de 15 · 12:00 · Campo A · Grupo único · Jornada 4
--      Racing Santa Barbara  contra  Bigastro CF   («Racing Santa Bárbara» en el cartel)
select pg_temp.partido('Prebenjamín 1º año', 'medio', null, 4, '2026-12-27', '12:00', 'Bigastro', 'Campo A', 'Racing Santa Barbara', 'Bigastro CF');
-- #102 · Partido 12 de 15 · 12:00 · Campo B · Grupo único · Jornada 3
--      CF Muleño  contra  UCAM Murcia CF
select pg_temp.partido('Prebenjamín 1º año', 'medio', null, 3, '2026-12-27', '12:00', 'Bigastro', 'Campo B', 'CF Muleño', 'UCAM Murcia CF');
-- #103 · Partido 13 de 15 · 12:30 · Campo A · Grupo único · Jornada 5
--      Selección Murciana  contra  Real Murcia CF
select pg_temp.partido('Prebenjamín 1º año', 'medio', null, 5, '2026-12-27', '12:30', 'Bigastro', 'Campo A', 'Selección Murciana', 'Real Murcia CF');
-- #104 · Partido 14 de 15 · 13:00 · Campo A · Grupo único · Jornada 5
--      Bigastro CF  contra  CF Muleño
select pg_temp.partido('Prebenjamín 1º año', 'medio', null, 5, '2026-12-27', '13:00', 'Bigastro', 'Campo A', 'Bigastro CF', 'CF Muleño');
-- #105 · Partido 15 de 15 · 13:00 · Campo B · Grupo único · Jornada 5
--      UCAM Murcia CF  contra  Racing Santa Barbara   («Racing Santa Bárbara» en el cartel)
select pg_temp.partido('Prebenjamín 1º año', 'medio', null, 5, '2026-12-27', '13:00', 'Bigastro', 'Campo B', 'UCAM Murcia CF', 'Racing Santa Barbara');

-- ── Fase final (los equipos se ponen después, a mano, con «Cambiar equipos»; 
--    sin semifinales: todos los cruces se rellenan a mano al acabar la liga) ──
-- #106 · 13:45 · Campo A (Bigastro) · GRAN FINAL · 1º contra 2º de la liga
select pg_temp.cruce('Prebenjamín 1º año', 'medio', 'final', 1, '2026-12-27', '13:45', 'Bigastro', 'Campo A');
-- #107 · 13:45 · Campo B (Bigastro) · 3er y 4º puesto · 3º contra 4º de la liga
select pg_temp.cruce('Prebenjamín 1º año', 'medio', 'tercer_puesto', 1, '2026-12-27', '13:45', 'Bigastro', 'Campo B');
-- #108 · 13:45 · Campo C (Bigastro) · 5º y 6º puesto · 5º contra 6º de la liga
select pg_temp.cruce('Prebenjamín 1º año', 'medio', 'consolacion', 1, '2026-12-27', '13:45', 'Bigastro', 'Campo C');

-- ════════════════════════════════════════════════════════════════════════════
-- PREBENJAMÍN 2º AÑO · NIVEL INICIACIÓN
-- Domingo 27 de diciembre · por la tarde · Sede: Rafal
-- Grupo A (4 equipos): CF Benidorm Foietes, CF Rafal, CFO Sant Joan, Club Costa City Tigers
-- Grupo B (4 equipos): Bigastro CF, CF Albatera Sporting, Club Costa City, Triple A Academy
-- 12 partidos de liga (de 30 en 30 minutos) + 6 de fase final · Entrega de trofeos: 20:45 h
-- ════════════════════════════════════════════════════════════════════════════

-- ── Liga ──
-- #109 · Partido 1 de 12 · 16:00 · Campo A · Grupo B · Jornada 1
--      Bigastro CF  contra  Club Costa City
select pg_temp.partido('Prebenjamín 2º año', 'iniciacion', 'B', 1, '2026-12-27', '16:00', 'Rafal', 'Campo A', 'Bigastro CF', 'Club Costa City');
-- #110 · Partido 2 de 12 · 16:00 · Campo B · Grupo B · Jornada 1
--      CF Albatera Sporting  contra  Triple A Academy
select pg_temp.partido('Prebenjamín 2º año', 'iniciacion', 'B', 1, '2026-12-27', '16:00', 'Rafal', 'Campo B', 'CF Albatera Sporting', 'Triple A Academy');
-- #111 · Partido 3 de 12 · 16:30 · Campo A · Grupo A · Jornada 1
--      CF Benidorm Foietes  contra  CF Rafal
select pg_temp.partido('Prebenjamín 2º año', 'iniciacion', 'A', 1, '2026-12-27', '16:30', 'Rafal', 'Campo A', 'CF Benidorm Foietes', 'CF Rafal');
-- #112 · Partido 4 de 12 · 16:30 · Campo B · Grupo A · Jornada 1
--      CFO Sant Joan  contra  Club Costa City Tigers
select pg_temp.partido('Prebenjamín 2º año', 'iniciacion', 'A', 1, '2026-12-27', '16:30', 'Rafal', 'Campo B', 'CFO Sant Joan', 'Club Costa City Tigers');
-- #113 · Partido 5 de 12 · 17:00 · Campo A · Grupo B · Jornada 2
--      Bigastro CF  contra  CF Albatera Sporting
select pg_temp.partido('Prebenjamín 2º año', 'iniciacion', 'B', 2, '2026-12-27', '17:00', 'Rafal', 'Campo A', 'Bigastro CF', 'CF Albatera Sporting');
-- #114 · Partido 6 de 12 · 17:00 · Campo B · Grupo B · Jornada 2
--      Club Costa City  contra  Triple A Academy
select pg_temp.partido('Prebenjamín 2º año', 'iniciacion', 'B', 2, '2026-12-27', '17:00', 'Rafal', 'Campo B', 'Club Costa City', 'Triple A Academy');
-- #115 · Partido 7 de 12 · 17:30 · Campo A · Grupo A · Jornada 2
--      CF Rafal  contra  Club Costa City Tigers
select pg_temp.partido('Prebenjamín 2º año', 'iniciacion', 'A', 2, '2026-12-27', '17:30', 'Rafal', 'Campo A', 'CF Rafal', 'Club Costa City Tigers');
-- #116 · Partido 8 de 12 · 17:30 · Campo B · Grupo A · Jornada 2
--      CF Benidorm Foietes  contra  CFO Sant Joan
select pg_temp.partido('Prebenjamín 2º año', 'iniciacion', 'A', 2, '2026-12-27', '17:30', 'Rafal', 'Campo B', 'CF Benidorm Foietes', 'CFO Sant Joan');
-- #117 · Partido 9 de 12 · 18:00 · Campo A · Grupo B · Jornada 3
--      CF Albatera Sporting  contra  Club Costa City
select pg_temp.partido('Prebenjamín 2º año', 'iniciacion', 'B', 3, '2026-12-27', '18:00', 'Rafal', 'Campo A', 'CF Albatera Sporting', 'Club Costa City');
-- #118 · Partido 10 de 12 · 18:00 · Campo B · Grupo B · Jornada 3
--      Triple A Academy  contra  Bigastro CF
select pg_temp.partido('Prebenjamín 2º año', 'iniciacion', 'B', 3, '2026-12-27', '18:00', 'Rafal', 'Campo B', 'Triple A Academy', 'Bigastro CF');
-- #119 · Partido 11 de 12 · 18:30 · Campo A · Grupo A · Jornada 3
--      Club Costa City Tigers  contra  CF Benidorm Foietes
select pg_temp.partido('Prebenjamín 2º año', 'iniciacion', 'A', 3, '2026-12-27', '18:30', 'Rafal', 'Campo A', 'Club Costa City Tigers', 'CF Benidorm Foietes');
-- #120 · Partido 12 de 12 · 18:30 · Campo B · Grupo A · Jornada 3
--      CF Rafal  contra  CFO Sant Joan
select pg_temp.partido('Prebenjamín 2º año', 'iniciacion', 'A', 3, '2026-12-27', '18:30', 'Rafal', 'Campo B', 'CF Rafal', 'CFO Sant Joan');

-- ── Fase final (los equipos se ponen después, a mano, con «Cambiar equipos»; 
--    la final y el 3er puesto se rellenan solos al acabar las semifinales) ──
-- #121 · 19:15 · Campo A (Rafal) · Semifinal 1 · 1º A contra 2º B
select pg_temp.cruce('Prebenjamín 2º año', 'iniciacion', 'semifinal', 1, '2026-12-27', '19:15', 'Rafal', 'Campo A');
-- #122 · 19:15 · Campo B (Rafal) · Semifinal 2 · 1º B contra 2º A
select pg_temp.cruce('Prebenjamín 2º año', 'iniciacion', 'semifinal', 2, '2026-12-27', '19:15', 'Rafal', 'Campo B');
-- #123 · 19:45 · Campo A (Rafal) · Consolación 1 · 3º A contra 4º B
select pg_temp.cruce('Prebenjamín 2º año', 'iniciacion', 'consolacion', 1, '2026-12-27', '19:45', 'Rafal', 'Campo A');
-- #124 · 19:45 · Campo B (Rafal) · Consolación 2 · 3º B contra 4º A
select pg_temp.cruce('Prebenjamín 2º año', 'iniciacion', 'consolacion', 2, '2026-12-27', '19:45', 'Rafal', 'Campo B');
-- #125 · 20:15 · Campo A (Rafal) · 3er y 4º puesto · perdedores de las semifinales
select pg_temp.cruce('Prebenjamín 2º año', 'iniciacion', 'tercer_puesto', 1, '2026-12-27', '20:15', 'Rafal', 'Campo A');
-- #126 · 20:15 · Campo B (Rafal) · GRAN FINAL · ganadores de las semifinales
select pg_temp.cruce('Prebenjamín 2º año', 'iniciacion', 'final', 1, '2026-12-27', '20:15', 'Rafal', 'Campo B');
-- Los dos grupos comparten esta fase final (se guarda en el grupo A y el grupo B apunta a él)
select pg_temp.unir_grupos('Prebenjamín 2º año', 'iniciacion');

-- ════════════════════════════════════════════════════════════════════════════
-- PREBENJAMÍN 2º AÑO · NIVEL MEDIO
-- Domingo 27 de diciembre · por la tarde · Sede: Granja de Rocamora
-- Grupo A (5 equipos): Elite Football Performance Group, Lorca CFB, Peñaraval CF, Racing Playa San Juan CD, Sporting Santa Pola
-- Grupo B (5 equipos): Academia Afán, CF Promesas Torrevieja, Elda Unión CF, Granja de Rocamora CF, Zafiro CDC
-- 20 partidos de liga (de 30 en 30 minutos) + 4 de fase final · Entrega de trofeos: 21:00 h
-- ════════════════════════════════════════════════════════════════════════════

-- ── Liga ──
-- #127 · Partido 1 de 20 · 16:00 · Campo A · Grupo B · Jornada 2
--      Granja de Rocamora CF  contra  Zafiro CDC
select pg_temp.partido('Prebenjamín 2º año', 'medio', 'B', 2, '2026-12-27', '16:00', 'Granja de Rocamora', 'Campo A', 'Granja de Rocamora CF', 'Zafiro CDC');
-- #128 · Partido 2 de 20 · 16:00 · Campo B · Grupo A · Jornada 1
--      Peñaraval CF  contra  Sporting Santa Pola
select pg_temp.partido('Prebenjamín 2º año', 'medio', 'A', 1, '2026-12-27', '16:00', 'Granja de Rocamora', 'Campo B', 'Peñaraval CF', 'Sporting Santa Pola');
-- #129 · Partido 3 de 20 · 16:00 · Campo C · Grupo B · Jornada 1
--      Academia Afán  contra  CF Promesas Torrevieja
select pg_temp.partido('Prebenjamín 2º año', 'medio', 'B', 1, '2026-12-27', '16:00', 'Granja de Rocamora', 'Campo C', 'Academia Afán', 'CF Promesas Torrevieja');
-- #130 · Partido 4 de 20 · 16:30 · Campo A · Grupo B · Jornada 1
--      Zafiro CDC  contra  Elda Unión CF
select pg_temp.partido('Prebenjamín 2º año', 'medio', 'B', 1, '2026-12-27', '16:30', 'Granja de Rocamora', 'Campo A', 'Zafiro CDC', 'Elda Unión CF');
-- #131 · Partido 5 de 20 · 16:30 · Campo B · Grupo A · Jornada 2
--      Racing Playa San Juan CD  contra  Peñaraval CF
select pg_temp.partido('Prebenjamín 2º año', 'medio', 'A', 2, '2026-12-27', '16:30', 'Granja de Rocamora', 'Campo B', 'Racing Playa San Juan CD', 'Peñaraval CF');
-- #132 · Partido 6 de 20 · 16:30 · Campo C · Grupo A · Jornada 1
--      Elite Football Performance Group  contra  Lorca CFB   («Elite Football Perf. Group» en el cartel)
select pg_temp.partido('Prebenjamín 2º año', 'medio', 'A', 1, '2026-12-27', '16:30', 'Granja de Rocamora', 'Campo C', 'Elite Football Performance Group', 'Lorca CFB');
-- #133 · Partido 7 de 20 · 17:00 · Campo A · Grupo B · Jornada 2
--      Elda Unión CF  contra  Academia Afán
select pg_temp.partido('Prebenjamín 2º año', 'medio', 'B', 2, '2026-12-27', '17:00', 'Granja de Rocamora', 'Campo A', 'Elda Unión CF', 'Academia Afán');
-- #134 · Partido 8 de 20 · 17:00 · Campo B · Grupo B · Jornada 3
--      CF Promesas Torrevieja  contra  Granja de Rocamora CF
select pg_temp.partido('Prebenjamín 2º año', 'medio', 'B', 3, '2026-12-27', '17:00', 'Granja de Rocamora', 'Campo B', 'CF Promesas Torrevieja', 'Granja de Rocamora CF');
-- #135 · Partido 9 de 20 · 17:00 · Campo C · Grupo A · Jornada 2
--      Sporting Santa Pola  contra  Elite Football Performance Group   («Elite Football Perf. Group» en el cartel)
select pg_temp.partido('Prebenjamín 2º año', 'medio', 'A', 2, '2026-12-27', '17:00', 'Granja de Rocamora', 'Campo C', 'Sporting Santa Pola', 'Elite Football Performance Group');
-- #136 · Partido 10 de 20 · 17:30 · Campo A · Grupo B · Jornada 3
--      Academia Afán  contra  Zafiro CDC
select pg_temp.partido('Prebenjamín 2º año', 'medio', 'B', 3, '2026-12-27', '17:30', 'Granja de Rocamora', 'Campo A', 'Academia Afán', 'Zafiro CDC');
-- #137 · Partido 11 de 20 · 17:30 · Campo B · Grupo A · Jornada 3
--      Lorca CFB  contra  Racing Playa San Juan CD
select pg_temp.partido('Prebenjamín 2º año', 'medio', 'A', 3, '2026-12-27', '17:30', 'Granja de Rocamora', 'Campo B', 'Lorca CFB', 'Racing Playa San Juan CD');
-- #138 · Partido 12 de 20 · 18:00 · Campo A · Grupo A · Jornada 3
--      Peñaraval CF  contra  Elite Football Performance Group   («Elite Football Perf. Group» en el cartel)
select pg_temp.partido('Prebenjamín 2º año', 'medio', 'A', 3, '2026-12-27', '18:00', 'Granja de Rocamora', 'Campo A', 'Peñaraval CF', 'Elite Football Performance Group');
-- #139 · Partido 13 de 20 · 18:00 · Campo B · Grupo A · Jornada 4
--      Sporting Santa Pola  contra  Lorca CFB
select pg_temp.partido('Prebenjamín 2º año', 'medio', 'A', 4, '2026-12-27', '18:00', 'Granja de Rocamora', 'Campo B', 'Sporting Santa Pola', 'Lorca CFB');
-- #140 · Partido 14 de 20 · 18:00 · Campo C · Grupo B · Jornada 4
--      Elda Unión CF  contra  Granja de Rocamora CF
select pg_temp.partido('Prebenjamín 2º año', 'medio', 'B', 4, '2026-12-27', '18:00', 'Granja de Rocamora', 'Campo C', 'Elda Unión CF', 'Granja de Rocamora CF');
-- #141 · Partido 15 de 20 · 18:30 · Campo A · Grupo B · Jornada 4
--      Zafiro CDC  contra  CF Promesas Torrevieja
select pg_temp.partido('Prebenjamín 2º año', 'medio', 'B', 4, '2026-12-27', '18:30', 'Granja de Rocamora', 'Campo A', 'Zafiro CDC', 'CF Promesas Torrevieja');
-- #142 · Partido 16 de 20 · 18:30 · Campo B · Grupo A · Jornada 5
--      Racing Playa San Juan CD  contra  Sporting Santa Pola
select pg_temp.partido('Prebenjamín 2º año', 'medio', 'A', 5, '2026-12-27', '18:30', 'Granja de Rocamora', 'Campo B', 'Racing Playa San Juan CD', 'Sporting Santa Pola');
-- #143 · Partido 17 de 20 · 18:30 · Campo C · Grupo B · Jornada 5
--      Granja de Rocamora CF  contra  Academia Afán
select pg_temp.partido('Prebenjamín 2º año', 'medio', 'B', 5, '2026-12-27', '18:30', 'Granja de Rocamora', 'Campo C', 'Granja de Rocamora CF', 'Academia Afán');
-- #144 · Partido 18 de 20 · 19:00 · Campo A · Grupo B · Jornada 5
--      CF Promesas Torrevieja  contra  Elda Unión CF
select pg_temp.partido('Prebenjamín 2º año', 'medio', 'B', 5, '2026-12-27', '19:00', 'Granja de Rocamora', 'Campo A', 'CF Promesas Torrevieja', 'Elda Unión CF');
-- #145 · Partido 19 de 20 · 19:00 · Campo B · Grupo A · Jornada 4
--      Elite Football Performance Group  contra  Racing Playa San Juan CD   («Elite Football Perf. Group» en el cartel)
select pg_temp.partido('Prebenjamín 2º año', 'medio', 'A', 4, '2026-12-27', '19:00', 'Granja de Rocamora', 'Campo B', 'Elite Football Performance Group', 'Racing Playa San Juan CD');
-- #146 · Partido 20 de 20 · 19:00 · Campo C · Grupo A · Jornada 5
--      Lorca CFB  contra  Peñaraval CF
select pg_temp.partido('Prebenjamín 2º año', 'medio', 'A', 5, '2026-12-27', '19:00', 'Granja de Rocamora', 'Campo C', 'Lorca CFB', 'Peñaraval CF');

-- ── Fase final (los equipos se ponen después, a mano, con «Cambiar equipos»; 
--    la final y el 3er puesto se rellenan solos al acabar las semifinales) ──
-- #147 · 19:50 · Campo A (Granja de Rocamora) · Semifinal 1 · 1º A contra 2º B
select pg_temp.cruce('Prebenjamín 2º año', 'medio', 'semifinal', 1, '2026-12-27', '19:50', 'Granja de Rocamora', 'Campo A');
-- #148 · 19:50 · Campo B (Granja de Rocamora) · Semifinal 2 · 1º B contra 2º A
select pg_temp.cruce('Prebenjamín 2º año', 'medio', 'semifinal', 2, '2026-12-27', '19:50', 'Granja de Rocamora', 'Campo B');
-- #149 · 20:30 · Campo A (Granja de Rocamora) · 3er y 4º puesto · perdedores de las semifinales
select pg_temp.cruce('Prebenjamín 2º año', 'medio', 'tercer_puesto', 1, '2026-12-27', '20:30', 'Granja de Rocamora', 'Campo A');
-- #150 · 20:30 · Campo B (Granja de Rocamora) · GRAN FINAL · ganadores de las semifinales
select pg_temp.cruce('Prebenjamín 2º año', 'medio', 'final', 1, '2026-12-27', '20:30', 'Granja de Rocamora', 'Campo B');
-- Los dos grupos comparten esta fase final (se guarda en el grupo A y el grupo B apunta a él)
select pg_temp.unir_grupos('Prebenjamín 2º año', 'medio');

-- ════════════════════════════════════════════════════════════════════════════
-- PREBENJAMÍN 2º AÑO · NIVEL ÉLITE
-- Domingo 27 de diciembre · por la tarde · Sede: Bigastro
-- Grupo A (4 equipos): Futurtec Academy, Ranero CF, Selección Arsenal, Selección Murciana
-- Grupo B (4 equipos): Hércules CF, Kelme CF, Real Murcia CF, UCAM Murcia CF
-- 12 partidos de liga (de 30 en 30 minutos) + 6 de fase final · Entrega de trofeos: 20:45 h
-- ════════════════════════════════════════════════════════════════════════════

-- ── Liga ──
-- #151 · Partido 1 de 12 · 16:00 · Campo A · Grupo B · Jornada 1
--      Hércules CF  contra  Real Murcia CF
select pg_temp.partido('Prebenjamín 2º año', 'elite', 'B', 1, '2026-12-27', '16:00', 'Bigastro', 'Campo A', 'Hércules CF', 'Real Murcia CF');
-- #152 · Partido 2 de 12 · 16:00 · Campo B · Grupo B · Jornada 1
--      Kelme CF  contra  UCAM Murcia CF
select pg_temp.partido('Prebenjamín 2º año', 'elite', 'B', 1, '2026-12-27', '16:00', 'Bigastro', 'Campo B', 'Kelme CF', 'UCAM Murcia CF');
-- #153 · Partido 3 de 12 · 16:30 · Campo A · Grupo A · Jornada 1
--      Futurtec Academy  contra  Ranero CF
select pg_temp.partido('Prebenjamín 2º año', 'elite', 'A', 1, '2026-12-27', '16:30', 'Bigastro', 'Campo A', 'Futurtec Academy', 'Ranero CF');
-- #154 · Partido 4 de 12 · 16:30 · Campo B · Grupo A · Jornada 1
--      Selección Arsenal  contra  Selección Murciana
select pg_temp.partido('Prebenjamín 2º año', 'elite', 'A', 1, '2026-12-27', '16:30', 'Bigastro', 'Campo B', 'Selección Arsenal', 'Selección Murciana');
-- #155 · Partido 5 de 12 · 17:00 · Campo A · Grupo B · Jornada 2
--      Hércules CF  contra  Kelme CF
select pg_temp.partido('Prebenjamín 2º año', 'elite', 'B', 2, '2026-12-27', '17:00', 'Bigastro', 'Campo A', 'Hércules CF', 'Kelme CF');
-- #156 · Partido 6 de 12 · 17:00 · Campo B · Grupo B · Jornada 2
--      Real Murcia CF  contra  UCAM Murcia CF
select pg_temp.partido('Prebenjamín 2º año', 'elite', 'B', 2, '2026-12-27', '17:00', 'Bigastro', 'Campo B', 'Real Murcia CF', 'UCAM Murcia CF');
-- #157 · Partido 7 de 12 · 17:30 · Campo A · Grupo A · Jornada 2
--      Ranero CF  contra  Selección Murciana
select pg_temp.partido('Prebenjamín 2º año', 'elite', 'A', 2, '2026-12-27', '17:30', 'Bigastro', 'Campo A', 'Ranero CF', 'Selección Murciana');
-- #158 · Partido 8 de 12 · 17:30 · Campo B · Grupo A · Jornada 2
--      Futurtec Academy  contra  Selección Arsenal
select pg_temp.partido('Prebenjamín 2º año', 'elite', 'A', 2, '2026-12-27', '17:30', 'Bigastro', 'Campo B', 'Futurtec Academy', 'Selección Arsenal');
-- #159 · Partido 9 de 12 · 18:00 · Campo A · Grupo B · Jornada 3
--      Kelme CF  contra  Real Murcia CF
select pg_temp.partido('Prebenjamín 2º año', 'elite', 'B', 3, '2026-12-27', '18:00', 'Bigastro', 'Campo A', 'Kelme CF', 'Real Murcia CF');
-- #160 · Partido 10 de 12 · 18:00 · Campo B · Grupo B · Jornada 3
--      UCAM Murcia CF  contra  Hércules CF
select pg_temp.partido('Prebenjamín 2º año', 'elite', 'B', 3, '2026-12-27', '18:00', 'Bigastro', 'Campo B', 'UCAM Murcia CF', 'Hércules CF');
-- #161 · Partido 11 de 12 · 18:30 · Campo A · Grupo A · Jornada 3
--      Selección Murciana  contra  Futurtec Academy
select pg_temp.partido('Prebenjamín 2º año', 'elite', 'A', 3, '2026-12-27', '18:30', 'Bigastro', 'Campo A', 'Selección Murciana', 'Futurtec Academy');
-- #162 · Partido 12 de 12 · 18:30 · Campo B · Grupo A · Jornada 3
--      Ranero CF  contra  Selección Arsenal
select pg_temp.partido('Prebenjamín 2º año', 'elite', 'A', 3, '2026-12-27', '18:30', 'Bigastro', 'Campo B', 'Ranero CF', 'Selección Arsenal');

-- ── Fase final (los equipos se ponen después, a mano, con «Cambiar equipos»; 
--    la final y el 3er puesto se rellenan solos al acabar las semifinales) ──
-- #163 · 19:15 · Campo A (Bigastro) · Semifinal 1 · 1º A contra 2º B
select pg_temp.cruce('Prebenjamín 2º año', 'elite', 'semifinal', 1, '2026-12-27', '19:15', 'Bigastro', 'Campo A');
-- #164 · 19:15 · Campo B (Bigastro) · Semifinal 2 · 1º B contra 2º A
select pg_temp.cruce('Prebenjamín 2º año', 'elite', 'semifinal', 2, '2026-12-27', '19:15', 'Bigastro', 'Campo B');
-- #165 · 19:45 · Campo A (Bigastro) · Consolación 1 · 3º A contra 4º B
select pg_temp.cruce('Prebenjamín 2º año', 'elite', 'consolacion', 1, '2026-12-27', '19:45', 'Bigastro', 'Campo A');
-- #166 · 19:45 · Campo B (Bigastro) · Consolación 2 · 3º B contra 4º A
select pg_temp.cruce('Prebenjamín 2º año', 'elite', 'consolacion', 2, '2026-12-27', '19:45', 'Bigastro', 'Campo B');
-- #167 · 20:15 · Campo A (Bigastro) · 3er y 4º puesto · perdedores de las semifinales
select pg_temp.cruce('Prebenjamín 2º año', 'elite', 'tercer_puesto', 1, '2026-12-27', '20:15', 'Bigastro', 'Campo A');
-- #168 · 20:15 · Campo B (Bigastro) · GRAN FINAL · ganadores de las semifinales
select pg_temp.cruce('Prebenjamín 2º año', 'elite', 'final', 1, '2026-12-27', '20:15', 'Bigastro', 'Campo B');
-- Los dos grupos comparten esta fase final (se guarda en el grupo A y el grupo B apunta a él)
select pg_temp.unir_grupos('Prebenjamín 2º año', 'elite');

commit;

-- ---------------------------------------------------------------------
-- 5. Resumen: cuántos partidos hay ahora de cada categoría en estos días
--    (tiene que salir 131 de liga y 37 de fase final)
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
   and (p.hora at time zone 'Europe/Madrid')::date in ('2026-12-26', '2026-12-27')
 group by c.nombre, c.orden, l.nivel_id, l.grupo
 order by c.orden, l.nivel_id, l.grupo;
