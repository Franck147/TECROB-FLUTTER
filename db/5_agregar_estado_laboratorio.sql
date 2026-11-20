-- Migración: Agregar el estado 'laboratorio' a la columna orden.estado
-- Ejecutar en el SQL Editor de Supabase

ALTER TABLE public.orden 
  DROP CONSTRAINT IF EXISTS orden_estado_check;

ALTER TABLE public.orden 
  ADD CONSTRAINT orden_estado_check 
  CHECK (estado IN (
    'pendiente', 
    'diagnostico', 
    'en_progreso', 
    'listo', 
    'entregado', 
    'cancelado', 
    'laboratorio', 
    'sin_reparacion'
  ));
