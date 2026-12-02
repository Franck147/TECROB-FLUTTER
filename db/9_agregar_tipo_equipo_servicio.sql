-- Migración: asociar un servicio del catálogo a un tipo de equipo (opcional)
-- Ejecutar en el SQL Editor de Supabase. No toca datos existentes.

alter table public.servicio_catalogo
  add column if not exists tipo_equipo text;

notify pgrst, 'reload schema';
