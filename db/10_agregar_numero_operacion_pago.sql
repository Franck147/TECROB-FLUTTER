-- Migración: número de operación de Yape / Plin en cada pago
-- Ejecutar en el SQL Editor de Supabase. No toca datos existentes.
--
-- La app pide el N° de operación cuando el método es Yape o Plin, para poder
-- ubicar el movimiento en el aplicativo si el cliente reclama. Se guarda
-- limpio (sin espacios ni guiones, en mayúsculas).
--
-- No se exige en la base para Yape/Plin: el adelanto que entra al crear la
-- orden (crear_orden_completa) todavía no lo trae, y los pagos anteriores a
-- esta migración tampoco. La obligación la pone la pantalla de cobro.
--
-- El pago mixto (p. ej. efectivo + Yape) no necesita cambios: son dos filas
-- de pago insertadas en una misma sentencia, y el disparador validar_pago ya
-- suma la primera al revisar la segunda.

alter table public.pago
  add column if not exists numero_operacion text;

-- Sólo letras y números, de 4 a 20 caracteres. NOT VALID: no revisa filas
-- viejas, sólo las nuevas o las que se editen.
alter table public.pago
  drop constraint if exists pago_numero_operacion_formato;

alter table public.pago
  add constraint pago_numero_operacion_formato
  check (numero_operacion is null or numero_operacion ~ '^[A-Z0-9]{4,20}$')
  not valid;

-- Para buscar un pago por su número de operación.
create index if not exists idx_pago_numero_operacion
  on public.pago(numero_operacion)
  where numero_operacion is not null;

notify pgrst, 'reload schema';
