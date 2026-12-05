-- Migración: ajustes del ticket y los stickers, editables por el administrador
-- Ejecutar en el SQL Editor de Supabase. No toca datos existentes.
--
-- Una fila por grupo de ajustes, con su valor en JSON. La app usa la clave
-- 'ticket': encabezado (razón social, RUC, dirección, celular, correo, logo),
-- términos y condiciones, mensaje final, firma y tamaño de los stickers.
-- Lo que falte en el JSON la app lo completa con sus valores de fábrica, así
-- que no hace falta insertar nada: la primera vez que el administrador
-- guarde se crea la fila.
--
-- La leen todos los técnicos activos (todos imprimen tickets); sólo un
-- administrador la escribe.

create table if not exists public.ajustes_taller (
  clave       text primary key,
  valor       jsonb not null default '{}'::jsonb,
  updated_at  timestamptz not null default now()
);

create or replace function public.ajustes_taller_tocar()
returns trigger language plpgsql set search_path = public as $$
begin
  new.updated_at := now();
  return new;
end $$;

revoke execute on function public.ajustes_taller_tocar() from public, anon, authenticated;

drop trigger if exists trg_ajustes_taller_tocar on public.ajustes_taller;
create trigger trg_ajustes_taller_tocar
  before insert or update on public.ajustes_taller
  for each row execute function public.ajustes_taller_tocar();

alter table public.ajustes_taller enable row level security;

drop policy if exists ajustes_taller_lectura on public.ajustes_taller;
drop policy if exists ajustes_taller_escritura_admin on public.ajustes_taller;

create policy ajustes_taller_lectura on public.ajustes_taller
  for select to authenticated
  using (public.es_tecnico_activo());

create policy ajustes_taller_escritura_admin on public.ajustes_taller
  for all to authenticated
  using (public.es_administrador())
  with check (public.es_administrador());

grant select, insert, update, delete on public.ajustes_taller to authenticated;

notify pgrst, 'reload schema';
