-- Migración: el estado de una orden sólo avanza
-- Ejecutar en el SQL Editor de Supabase. No toca datos existentes.
--
-- Recorrido: pendiente → diagnostico → en_progreso / laboratorio → listo →
-- entregado.
--   * Se pueden saltar pasos hacia adelante (recibido → listo).
--   * en_progreso y laboratorio están a la par: se puede ir y volver del
--     laboratorio sin que cuente como retroceso.
--   * Sólo una orden 'listo' pasa a 'entregado'.
--   * 'cancelado' y 'sin_reparacion' cierran la orden desde cualquier estado
--     abierto.
--   * 'entregado', 'cancelado' y 'sin_reparacion' ya no cambian.
-- Es la misma regla que StatusHelper.puedeCambiar en la app.
--
-- El editor SQL y la clave de servicio no traen usuario (auth.uid() es
-- null) y no pasan por esta regla, como en db/8: así un administrador puede
-- corregir a mano una orden cerrada por error.

create or replace function public.validar_cambio_estado()
returns trigger language plpgsql set search_path = public as $$
declare
  v_desde integer;
  v_hacia integer;
begin
  if new.estado is not distinct from old.estado or auth.uid() is null then
    return new;
  end if;

  if old.estado in ('entregado', 'cancelado', 'sin_reparacion') then
    raise exception 'La orden % está cerrada (%): su estado ya no se puede cambiar',
      coalesce(old.numero_orden, old.id::text), old.estado
      using errcode = 'check_violation';
  end if;

  if new.estado in ('cancelado', 'sin_reparacion') then
    return new;
  end if;

  if new.estado = 'entregado' then
    if old.estado = 'listo' then
      return new;
    end if;
    raise exception 'Sólo una orden lista se puede entregar (la orden % está en %)',
      coalesce(old.numero_orden, old.id::text), old.estado
      using errcode = 'check_violation';
  end if;

  v_desde := case old.estado
    when 'pendiente'   then 0
    when 'diagnostico' then 1
    when 'en_progreso' then 2
    when 'laboratorio' then 2
    when 'listo'       then 3
  end;
  v_hacia := case new.estado
    when 'pendiente'   then 0
    when 'diagnostico' then 1
    when 'en_progreso' then 2
    when 'laboratorio' then 2
    when 'listo'       then 3
  end;

  -- Avanza, o se mueve entre reparación y laboratorio (misma etapa).
  if v_desde is null or v_hacia > v_desde
     or (v_hacia = v_desde and old.estado in ('en_progreso', 'laboratorio')) then
    return new;
  end if;

  raise exception 'No se puede volver de % a %: el estado de la orden sólo avanza',
    old.estado, new.estado
    using errcode = 'check_violation';
end $$;

-- Sólo la usa el disparador (ver db/7).
revoke execute on function public.validar_cambio_estado() from public, anon, authenticated;

drop trigger if exists trg_orden_validar_estado on public.orden;
create trigger trg_orden_validar_estado
  before update of estado on public.orden
  for each row execute function public.validar_cambio_estado();
