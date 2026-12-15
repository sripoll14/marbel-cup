-- =====================================================================
-- 24 · Propietaria: una administradora por encima de las demás
--   · Nadie más que ella puede cambiar SUS roles o su sede, ni borrarle el perfil.
--   · Solo ella puede dar o quitar el rol de Administración a cualquiera.
--   · Las demás personas administradoras siguen dando y quitando Mesa de sede
--     y Comunicación como hasta ahora.
--   · Quién es propietaria solo se cambia aquí, desde el SQL Editor.
-- Se puede ejecutar más de una vez.
--
-- ANTES DE EJECUTARLO: cambia el email de la línea marcada con <<<
-- por el de TU cuenta de la web (con la que entras en el panel).
-- =====================================================================

alter table public.perfiles add column if not exists propietaria boolean not null default false;

update public.perfiles set propietaria = true
 where lower(email) = lower('TU_EMAIL@gmail.com');   -- <<< tu email

-- ¿La persona conectada es la propietaria?
create or replace function public.soy_propietaria() returns boolean
language sql stable security definer set search_path = public as $$
  select coalesce((select propietaria from perfiles where id = auth.uid()), false)
$$;
grant execute on function public.soy_propietaria() to authenticated;

-- Nadie cambia a mano lo que no le toca (roles y sede: administración;
-- Administración y la propietaria: solo la propietaria; alias, veto y
-- bloqueo: solo con sus funciones)
create or replace function public.proteger_perfil() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is not null then
    -- Quién es propietaria: solo desde el SQL Editor
    if new.propietaria is distinct from old.propietaria then
      raise exception 'Eso solo se puede cambiar desde Supabase';
    end if;
    if mi_rol() <> 'admin' and not soy_propietaria()
       and (new.rol is distinct from old.rol
         or new.roles is distinct from old.roles
         or new.sede_id is distinct from old.sede_id) then
      raise exception 'Solo administración puede cambiar roles y sedes';
    end if;
    -- Los permisos de la propietaria solo los cambia ella
    if old.propietaria and not soy_propietaria()
       and (new.rol is distinct from old.rol
         or new.roles is distinct from old.roles
         or new.sede_id is distinct from old.sede_id) then
      raise exception 'Los permisos de la propietaria solo los puede cambiar ella';
    end if;
    -- Dar o quitar Administración: solo la propietaria
    if not soy_propietaria()
       and (coalesce('admin' = any(new.roles), false) is distinct from coalesce('admin' = any(old.roles), false)
         or (new.rol = 'admin') is distinct from (old.rol = 'admin')) then
      raise exception 'Solo la propietaria puede dar o quitar el rol de Administración';
    end if;
    if coalesce(current_setting('marbel.sistema', true), '') <> '1'
       and (new.alias is distinct from old.alias
         or new.alias_vetado_en is distinct from old.alias_vetado_en
         or new.comentarios_bloqueado is distinct from old.comentarios_bloqueado) then
      raise exception 'Eso solo se puede cambiar desde la app (alias) o desde el panel (veto y bloqueo)';
    end if;
  end if;
  return new;
end $$;

-- Nadie (salvo ella misma) puede borrar el perfil de la propietaria
create or replace function public.proteger_propietaria_borrar() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if old.propietaria and auth.uid() is not null and auth.uid() <> old.id then
    raise exception 'La cuenta de la propietaria no se puede borrar';
  end if;
  return old;
end $$;
drop trigger if exists proteger_propietaria_borrar on public.perfiles;
create trigger proteger_propietaria_borrar before delete on public.perfiles
  for each row execute function public.proteger_propietaria_borrar();

-- Comprobación: tiene que salir tu cuenta con propietaria = true
select nombre, apellidos, email, roles, propietaria from public.perfiles where propietaria;
