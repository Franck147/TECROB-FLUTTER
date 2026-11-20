-- Migración: las funciones de los disparadores no se llaman por la API
-- Ejecutar en el SQL Editor de Supabase. No toca datos.
--
-- Son SECURITY DEFINER y Supabase da EXECUTE a anon y authenticated sobre
-- toda función nueva, así que quedaban expuestas en /rest/v1/rpc/. Sólo
-- las usan los disparadores, y Postgres no revisa EXECUTE al disparar uno
-- (sólo al crearlo), de modo que quitarlo no cambia nada en la app.

revoke execute on function public.asignar_numero_orden()        from public, anon, authenticated;
revoke execute on function public.orden_recalcular_importes()   from public, anon, authenticated;
revoke execute on function public.tocar_orden()                 from public, anon, authenticated;
revoke execute on function public.validar_pago()                from public, anon, authenticated;
revoke execute on function public.registrar_historial_estado()  from public, anon, authenticated;
