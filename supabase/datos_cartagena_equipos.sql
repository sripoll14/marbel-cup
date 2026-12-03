-- =====================================================================
-- Marbel Football Cup Cartagena 2026 · arreglo de equipos
--
-- El script de partidos creó algunos clubes con un nombre algo distinto
-- al que ya había en la web, así que salían repetidos y sin escudo:
--   · «E.F. Santa Ana Cartagena»  → es «E.F. Santa Ana - Cartagena»
--   · «Ranero C.F.»               → es «Ranero Club de Fútbol»
--   · «Real Murcia A» y «… B»     → pasan a ser «Real Murcia C.F. A» y «… B»
--                                    (equipos del club Real Murcia C.F., con su escudo)
-- Aquí se pasan sus partidos, grupos e inscripciones al club bueno y se
-- borra el repetido. También pone el escudo a Dream Soccer Academy,
-- Lorca C.F.B. y Deportiva Minera (van dentro de la app).
--
-- No envía notificaciones. Se puede ejecutar más de una vez.
-- =====================================================================

-- Pasa todo lo de un equipo (p_de) a otro (p_a) y borra el primero
create or replace function pg_temp.fusionar(p_de text, p_a text) returns text
language plpgsql as $$
declare d uuid; a uuid;
begin
  select id into d from public.equipos where nombre = p_de;
  select id into a from public.equipos where nombre = p_a;
  if d is null then return p_de || ': ya estaba arreglado'; end if;
  if a is null then return p_de || ': NO encuentro «' || p_a || '», lo dejo como está'; end if;
  if d = a then return p_de || ': nada que hacer'; end if;

  update public.partidos set local_id = a where local_id = d;
  update public.partidos set visitante_id = a where visitante_id = d;

  insert into public.liga_equipos (liga_id, equipo_id, orden_manual)
    select liga_id, a, orden_manual from public.liga_equipos where equipo_id = d
    on conflict do nothing;
  delete from public.liga_equipos where equipo_id = d;

  insert into public.torneo_equipos (torneo_id, equipo_id)
    select torneo_id, a from public.torneo_equipos where equipo_id = d
    on conflict do nothing;
  delete from public.torneo_equipos where equipo_id = d;

  update public.goles set equipo_id = a where equipo_id = d;
  update public.perfiles set equipo_id = a where equipo_id = d;
  update public.predicciones p set equipo_id = a
   where equipo_id = d and not exists (
     select 1 from public.predicciones q
      where q.usuario_id = p.usuario_id and q.liga_id = p.liga_id and q.tipo = p.tipo and q.equipo_id = a);
  delete from public.predicciones where equipo_id = d;

  update public.equipos set club_id = a where club_id = d;   -- por si tenía equipos B, C…
  delete from public.equipos where id = d;
  return p_de || ' → ' || p_a;
end $$;

-- Equipo de un club con su letra (lo crea si no existe)
create or replace function pg_temp.equipo_del_club(p_club text, p_letra text) returns text
language plpgsql as $$
declare c uuid;
begin
  if exists (select 1 from public.equipos where nombre = p_club || ' ' || p_letra) then
    return p_club || ' ' || p_letra;
  end if;
  select id into c from public.equipos where nombre = p_club and club_id is null;
  if c is null then return null; end if;
  insert into public.equipos (club_id, letra, nombre) values (c, p_letra, p_club || ' ' || p_letra);
  return p_club || ' ' || p_letra;
end $$;

select pg_temp.fusionar('E.F. Santa Ana Cartagena', 'E.F. Santa Ana - Cartagena') as hecho
union all
select pg_temp.fusionar('Ranero C.F.', 'Ranero Club de Fútbol')
union all
-- Primero el A: en la base de datos es un equipo «del club» Real Murcia B
select pg_temp.fusionar('Real Murcia A', coalesce(pg_temp.equipo_del_club('Real Murcia C.F.', 'A'), 'Real Murcia C.F. A'))
union all
select pg_temp.fusionar('Real Murcia B', coalesce(pg_temp.equipo_del_club('Real Murcia C.F.', 'B'), 'Real Murcia C.F. B'));

-- Escudos nuevos (solo si no tienen ya uno)
update public.equipos e set escudo_url = 'assets/images/escudos/' || v.archivo
  from (values
    ('Dream Soccer Academy', 'dream-soccer-academy.jpg'),
    ('Lorca C.F.B.',         'lorca-cfb.jpg'),
    ('Deportiva Minera',     'deportiva-minera.jpg')
  ) v(nombre, archivo)
 where e.nombre = v.nombre and e.club_id is null and e.escudo_url is null;

-- Cómo queda: los 13 equipos de Cartagena (sin_escudo = solo Catral Castrum)
select e.nombre, e.escudo_url is null as sin_escudo
  from public.equipos e
  join public.torneo_equipos te on te.equipo_id = e.id
  join public.torneos t on t.id = te.torneo_id
 where t.nombre ilike 'Marbel Football Cup Cartagena%'
 order by e.nombre;
