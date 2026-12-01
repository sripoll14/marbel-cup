-- =====================================================================
-- 18 · Los equipos de un club con cualquier texto, no solo una letra
-- Ej.: «Granja de Rocamora CF Azul», «… Alevín 2», «… B».
-- Se escribe tal cual (sin pasarlo a mayúsculas), hasta 20 caracteres.
-- Se puede ejecutar más de una vez. Necesita el 17.
-- =====================================================================

alter table public.equipos drop constraint if exists equipos_letra_valida;
alter table public.equipos add constraint equipos_letra_valida
  check (letra is null or char_length(letra) between 1 and 20);

create or replace function public.equipos_nombre() returns trigger
language plpgsql as $$
declare c record;
begin
  -- Un equipo de un equipo: se cuelga del club de verdad
  if new.club_id is not null then
    select id, club_id into c from public.equipos where id = new.club_id;
    if c.club_id is not null then new.club_id := c.club_id; end if;
    if new.club_id = new.id then new.club_id := null; end if;
  end if;

  if new.club_id is not null then
    select nombre_base, escudo_url, localidad into c from public.equipos where id = new.club_id;
    new.nombre_base := c.nombre_base;
    new.escudo_url  := c.escudo_url;
    new.localidad   := c.localidad;
  elsif new.nombre_base is null
     or (tg_op = 'UPDATE' and new.nombre is distinct from old.nombre
         and new.nombre_base is not distinct from old.nombre_base) then
    new.nombre_base := new.nombre;
  end if;

  -- Tal cual se escribe (sin espacios de sobra); vacío = sin nada
  new.letra := nullif(regexp_replace(trim(coalesce(new.letra, '')), '\s+', ' ', 'g'), '');
  new.nombre := trim(new.nombre_base) || coalesce(' ' || new.letra, '');
  return new;
end $$;

select 'sql_18' as paso, true as hecho;
