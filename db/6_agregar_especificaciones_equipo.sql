-- Migración: especificaciones de PC y laptop (procesador, RAM, discos)
-- Ejecutar en el SQL Editor de Supabase. No toca datos existentes.

alter table public.equipo
  add column if not exists especificaciones text;

create or replace function public.crear_orden_completa(
  p_cliente   jsonb,
  p_orden     jsonb,
  p_equipo    jsonb,
  p_servicios jsonb
)
returns integer
language plpgsql
security invoker
set search_path = public
as $$
declare
  v_cliente_id integer := nullif(p_cliente->>'id', '')::integer;
  v_orden_id   integer;
  v_adelanto   numeric(10,2) := coalesce((p_orden->>'adelanto')::numeric, 0);
begin
  if p_orden is null or p_equipo is null or p_cliente is null then
    raise exception 'crear_orden_completa necesita cliente, orden y equipo';
  end if;

  -- 1. El cliente: se actualiza si ya existía, se crea si no.
  if v_cliente_id is null then
    insert into cliente (nombre, apellido, dni, telefono, email)
    values (
      p_cliente->>'nombre',
      p_cliente->>'apellido',
      nullif(p_cliente->>'dni', ''),
      coalesce(nullif(p_cliente->>'telefono', ''), 'sin telefono'),
      nullif(p_cliente->>'email', '')
    )
    returning id into v_cliente_id;
  else
    update cliente
       set nombre   = coalesce(nullif(p_cliente->>'nombre', ''), nombre),
           apellido = coalesce(nullif(p_cliente->>'apellido', ''), apellido),
           dni      = coalesce(nullif(p_cliente->>'dni', ''), dni),
           telefono = coalesce(nullif(p_cliente->>'telefono', ''), telefono),
           email    = coalesce(nullif(p_cliente->>'email', ''), email)
     where id = v_cliente_id;
  end if;

  -- 2. La orden. Los importes los pone el disparador, no lo que mande la app.
  insert into orden (
    cliente_id, tecnico_id, estado, prioridad,
    descuento, contrasena_equipo, fecha_prometida, observaciones
  )
  values (
    v_cliente_id,
    (p_orden->>'tecnico_id')::integer,
    coalesce(p_orden->>'estado', 'pendiente'),
    coalesce(p_orden->>'prioridad', 'normal'),
    coalesce((p_orden->>'descuento')::numeric, 0),
    nullif(p_orden->>'contrasena_equipo', ''),
    nullif(p_orden->>'fecha_prometida', '')::date,
    nullif(p_orden->>'observaciones', '')
  )
  returning id into v_orden_id;

  -- 3. El equipo que se recibe.
  insert into equipo (
    orden_id, tipo, marca, modelo, numero_serie,
    desperfecto, descripcion_general, accesorios, especificaciones
  )
  values (
    v_orden_id,
    coalesce(p_equipo->>'tipo', 'otro'),
    nullif(p_equipo->>'marca', ''),
    nullif(p_equipo->>'modelo', ''),
    nullif(p_equipo->>'numero_serie', ''),
    nullif(p_equipo->>'desperfecto', ''),
    nullif(p_equipo->>'descripcion_general', ''),
    nullif(p_equipo->>'accesorios', ''),
    nullif(p_equipo->>'especificaciones', '')
  );

  -- 4. Las líneas de servicio, si las hay. Al insertarlas se recalcula el
  --    total de la orden, que es lo que valida el adelanto del paso siguiente.
  insert into orden_servicio (orden_id, servicio_id, cantidad, precio_unitario)
  select
    v_orden_id,
    (elem->>'servicio_id')::integer,
    coalesce((elem->>'cantidad')::integer, 1),
    (elem->>'precio_unitario')::numeric
  from jsonb_array_elements(coalesce(p_servicios, '[]'::jsonb)) as elem;

  -- 5. El adelanto, registrado como el primer pago. Si supera el total, el
  --    disparador de pagos aborta toda la transacción.
  if v_adelanto > 0 then
    insert into pago (orden_id, monto, metodo, nota)
    values (
      v_orden_id,
      v_adelanto,
      coalesce(nullif(p_orden->>'metodo_adelanto', ''), 'efectivo'),
      'Adelanto inicial al crear la orden'
    );
  end if;

  return v_orden_id;
end $$;

revoke execute on function public.crear_orden_completa(jsonb, jsonb, jsonb, jsonb) from public;
grant execute on function public.crear_orden_completa(jsonb, jsonb, jsonb, jsonb) to authenticated;
