-- Migración: sólo un administrador cambia el técnico de una orden
-- Ejecutar en el SQL Editor de Supabase. No toca datos.
--
-- 1. es_administrador(): como es_tecnico_activo(), pero exige rol
--    'administrador'. SECURITY DEFINER por la misma razón: lee tecnico sin
--    pasar por su RLS.
-- 2. Un disparador rechaza el cambio de orden.tecnico_id si quien lo hace no
--    es administrador.
-- 3. La tabla tecnico sólo la escribe un administrador. Si cualquier técnico
--    pudiera editarla, podría darse el rol de administrador y saltarse (2).
--
-- El editor SQL y la clave de servicio no traen usuario (auth.uid() es
-- null) y no pasan por estas reglas: el primer administrador se sigue
-- creando desde ahí con db/3_tecnicos.sql.

create or replace function public.es_administrador()
returns boolean language sql stable security definer set search_path = public as $$
  select exists (
    select 1
      from tecnico
     where auth_user_id = auth.uid()
       and activo
       and rol = 'administrador'
  )
$$;

revoke execute on function public.es_administrador() from public, anon;
grant execute on function public.es_administrador() to authenticated;

create or replace function public.validar_cambio_tecnico()
returns trigger language plpgsql set search_path = public as $$
begin
  if new.tecnico_id is distinct from old.tecnico_id
     and auth.uid() is not null
     and not public.es_administrador() then
    raise exception 'Solo un administrador puede cambiar el técnico de una orden'
      using errcode = '42501';
  end if;
  return new;
end $$;

revoke execute on function public.validar_cambio_tecnico() from public, anon, authenticated;

drop trigger if exists trg_orden_cambio_tecnico on public.orden;
create trigger trg_orden_cambio_tecnico
  before update of tecnico_id on public.orden
  for each row execute function public.validar_cambio_tecnico();

-- La tabla tecnico: todos los técnicos activos la leen, sólo el
-- administrador la escribe.
drop policy if exists tecnico_de_tecnicos on public.tecnico;
drop policy if exists tecnico_lectura on public.tecnico;
drop policy if exists tecnico_escritura_admin on public.tecnico;

create policy tecnico_lectura on public.tecnico
  for select to authenticated
  using (public.es_tecnico_activo());

create policy tecnico_escritura_admin on public.tecnico
  for all to authenticated
  using (public.es_administrador())
  with check (public.es_administrador());
