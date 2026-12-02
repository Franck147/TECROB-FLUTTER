import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/offline/operacion_pendiente.dart';
import '../../core/offline/servicio_offline.dart';
import '../models/item_orden_model.dart';
import '../models/orden_model.dart';
import '../models/pago_model.dart';
import '../models/servicio_catalogo_model.dart';

class OrdenRepository {
  final SupabaseClient _supabase;
  final ServicioOffline _offline;

  /// Sin [offline] la copia vive sólo en memoria; la app le pasa el de toda
  /// la app.
  OrdenRepository(SupabaseClient supabase, [ServicioOffline? offline])
      : _supabase = supabase,
        _offline = offline ?? ServicioOffline(supabase: supabase);

  static const String _selectQueryCompleta = '''
    *,
    cliente:cliente_id (*),
    equipo (*),
    tecnico:tecnico_id (*),
    orden_servicio (*, servicio_catalogo:servicio_id (*)),
    pago (*),
    historial_estado (*)
  ''';

  /// Las órdenes guardadas en el equipo, tal como llegaron del servidor (con
  /// los cambios hechos sin conexión ya aplicados).
  Future<List<Map<String, dynamic>>?> _copiaDeOrdenes() async {
    final copia = await _offline.leerCopia(CopiaLocal.ordenes);
    if (copia is! List) return null;
    return [for (final o in copia) if (o is Map) Map<String, dynamic>.from(o)];
  }

  Future<List<OrdenModel>> listarOrdenes({
    String? estado,
    int? limit,
  }) {
    return _offline.leer(
      remoto: () async {
        var query = _supabase.from('orden').select(_selectQueryCompleta);

        if (estado != null && estado.isNotEmpty) {
          query = query.eq('estado', estado);
        }

        final orderQuery = query.order('created_at', ascending: false);
        final List<dynamic> response = limit != null
            ? await orderQuery.limit(limit).retry(enabled: false)
            : await orderQuery.retry(enabled: false);

        // Sólo la lista completa sirve de copia: una filtrada la recortaría.
        if ((estado == null || estado.isEmpty) && limit == null) {
          await _offline.guardarCopia(CopiaLocal.ordenes, response);
        }
        return response
            .map((json) => OrdenModel.fromJson(json as Map<String, dynamic>))
            .toList();
      },
      local: () async {
        final copia = await _copiaDeOrdenes();
        if (copia == null) return null;
        var ordenes = copia.map(OrdenModel.fromJson);
        if (estado != null && estado.isNotEmpty) {
          ordenes = ordenes.where((o) => o.estado == estado);
        }
        if (limit != null) ordenes = ordenes.take(limit);
        return ordenes.toList();
      },
    );
  }

  /// La orden con ese número ("ORD-0021"), para abrirla al escanear su QR.
  Future<OrdenModel?> obtenerOrdenPorNumero(String numeroOrden) {
    return _buscarUna(
      filtrar: (q) => q.eq('numero_orden', numeroOrden),
      coincide: (o) => o['numero_orden'] == numeroOrden,
    );
  }

  Future<OrdenModel?> obtenerOrdenPorId(int id) {
    return _buscarUna(
      filtrar: (q) => q.eq('id', id),
      coincide: (o) => o['id'] == id,
    );
  }

  Future<OrdenModel?> _buscarUna({
    required PostgrestFilterBuilder<PostgrestList> Function(
            PostgrestFilterBuilder<PostgrestList> query)
        filtrar,
    required bool Function(Map<String, dynamic> orden) coincide,
  }) async {
    final json = await _offline.leer<Map<String, dynamic>?>(
      remoto: () async {
        final response = await filtrar(
          _supabase.from('orden').select(_selectQueryCompleta),
        ).maybeSingle().retry(enabled: false);
        if (response != null) await _offline.actualizarOrdenEnCopia(response);
        return response;
      },
      local: () async {
        final copia = await _copiaDeOrdenes();
        if (copia == null) return null;
        for (final o in copia) {
          if (coincide(o)) return o;
        }
        // Hay copia pero la orden no está en ella.
        throw const _NoEstaEnLaCopia();
      },
    ).catchError((Object _) => null, test: (e) => e is _NoEstaEnLaCopia);

    return json == null ? null : OrdenModel.fromJson(json);
  }

  /// Crea cliente, orden, equipo, servicios y adelanto en una sola transacción.
  ///
  /// El cliente entra en la misma llamada a propósito: cuando se guardaba antes
  /// desde la app, un fallo al crear la orden dejaba el cliente suelto en la
  /// base.
  ///
  /// Necesita internet: el número de orden lo pone el servidor.
  Future<OrdenModel> crearOrdenCompleta({
    required Map<String, dynamic> datosCliente,
    required Map<String, dynamic> datosOrden,
    required Map<String, dynamic> datosEquipo,
    required List<ServicioCatalogoModel> servicios,
  }) async {
    // Las líneas de servicio viajan como lista; la función calcula el subtotal
    // a partir de ellas. 'subtotal' no se manda: en orden_servicio la genera la
    // propia base a partir de cantidad y precio_unitario.
    final serviciosPayload = servicios
        .map((s) => {
              'servicio_id': s.id,
              'cantidad': 1,
              'precio_unitario': s.precioBase,
            })
        .toList();

    final resultado = await _offline.soloEnLinea(
      () => _supabase.rpc(
        'crear_orden_completa',
        params: {
          'p_cliente': datosCliente,
          'p_orden': datosOrden,
          'p_equipo': datosEquipo,
          'p_servicios': serviciosPayload,
        },
      ),
    );

    final int ordenId = resultado is int
        ? resultado
        : int.parse(resultado.toString());

    // Retornar la orden completa cargada con sus relaciones
    final ordenCompleta = await obtenerOrdenPorId(ordenId);
    if (ordenCompleta == null) {
      throw StateError('La orden #$ordenId se creó pero no se pudo recargar.');
    }
    return ordenCompleta;
  }

  /// Actualiza los servicios cotizados de una orden existente.
  ///
  /// Conserva los servicios ya presentes (respetando su precio unitario
  /// histórico), elimina los desmarcados e inserta los nuevos. Los disparadores
  /// de la base recalculan subtotal, total y saldo pendiente automáticamente.
  Future<void> actualizarServiciosOrden(
    int ordenId,
    List<ItemOrdenModel> actuales,
    List<ServicioCatalogoModel> seleccionados,
  ) async {
    final idsSeleccionados = seleccionados.map((s) => s.id).toSet();
    final idsActuales = actuales.map((i) => i.servicioId).whereType<int>().toSet();

    final idsAEliminar = [
      for (final item in actuales)
        if (item.servicioId == null || !idsSeleccionados.contains(item.servicioId)) item.id,
    ];
    final nuevos = [
      for (final servicio in seleccionados)
        if (!idsActuales.contains(servicio.id))
          {
            'orden_id': ordenId,
            'servicio_id': servicio.id,
            'cantidad': 1,
            'precio_unitario': servicio.precioBase,
          },
    ];

    await _offline.soloEnLinea(() async {
      if (idsAEliminar.isNotEmpty) {
        await _supabase.from('orden_servicio').delete().inFilter('id', idsAEliminar);
      }
      if (nuevos.isNotEmpty) {
        await _supabase.from('orden_servicio').insert(nuevos);
      }
    });
  }

  /// Cambia el estado de la orden.
  ///
  /// El historial y la fecha de actualización los escribe la base con sus
  /// propios disparadores, para que ninguna ruta de escritura pueda saltárselos.
  /// [estadoPrevio] sirve para detectar, al subir un cambio hecho sin
  /// conexión, si otra persona movió la orden mientras tanto.
  Future<Guardado> actualizarEstado(
    int ordenId,
    String nuevoEstado, {
    String? estadoPrevio,
    String? numeroOrden,
  }) {
    return _offline.guardar(OperacionPendiente.estadoOrden(
      ordenId: ordenId,
      estado: nuevoEstado,
      estadoPrevio: estadoPrevio,
      numeroOrden: numeroOrden,
    ));
  }

  /// Corrige los datos comerciales de una orden ya creada: prioridad, plazo,
  /// descuento y observaciones. Los importes los recalcula la base.
  Future<Guardado> actualizarOrden(
    int ordenId,
    Map<String, dynamic> cambios, {
    String? numeroOrden,
  }) async {
    if (cambios.isEmpty) return Guardado.enServidor;

    return _offline.guardar(OperacionPendiente.editarOrden(
      ordenId: ordenId,
      cambios: cambios,
      numeroOrden: numeroOrden,
    ));
  }

  Future<Guardado> registrarPago({
    required int ordenId,
    required double monto,
    required String metodo,
    String? nota,
    String? numeroOperacion,
    String? numeroOrden,
  }) {
    return _offline.guardar(OperacionPendiente.pago(
      ordenId: ordenId,
      monto: monto,
      metodo: metodo,
      nota: nota,
      numeroOperacion: numeroOperacion,
      numeroOrden: numeroOrden,
    ));
  }

  /// Registra un cobro de uno o dos métodos (pago mixto). Cada parte es una
  /// fila de `pago`; todas entran juntas o ninguna.
  Future<Guardado> registrarCobro({
    required int ordenId,
    required List<PartePago> partes,
    String? nota,
    String? numeroOrden,
  }) {
    return _offline.guardar(OperacionPendiente.cobro(
      ordenId: ordenId,
      partes: [for (final p in partes) p.toJson()],
      nota: nota,
      numeroOrden: numeroOrden,
    ));
  }
}

class _NoEstaEnLaCopia implements Exception {
  const _NoEstaEnLaCopia();
}
