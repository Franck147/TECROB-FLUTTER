import 'dart:math';

import '../utils/currency_formatter.dart';
import '../utils/status_helper.dart';

/// Los cambios que se pueden hacer sin conexión.
abstract final class TipoOperacion {
  static const estadoOrden = 'estado_orden';
  static const editarOrden = 'editar_orden';
  static const pago = 'pago';
  static const editarCliente = 'editar_cliente';
}

/// Un cambio hecho sin conexión que espera para subirse al servidor.
///
/// Se guarda en el equipo como JSON, así que sobrevive a que se cierre la app
/// o se apague el equipo antes de que vuelva internet.
class OperacionPendiente {
  /// Identifica la operación en la cola, para poder descartarla.
  final String id;
  final String tipo;
  final Map<String, dynamic> datos;

  /// Cuándo se hizo el cambio en el equipo (ISO 8601, UTC).
  final String creada;

  /// El primer intento se cortó y no sabemos si llegó al servidor. Un cobro
  /// así se busca antes de volver a mandarlo, para no registrarlo dos veces.
  final bool dudosa;

  /// Por qué el servidor lo rechazó, en las operaciones que ya no se subirán.
  final String? error;

  const OperacionPendiente({
    required this.id,
    required this.tipo,
    required this.datos,
    required this.creada,
    this.dudosa = false,
    this.error,
  });

  factory OperacionPendiente.nueva(String tipo, Map<String, dynamic> datos) {
    final ahora = DateTime.now();
    return OperacionPendiente(
      id: '${ahora.microsecondsSinceEpoch}-${Random().nextInt(1 << 30)}',
      tipo: tipo,
      datos: datos,
      creada: ahora.toUtc().toIso8601String(),
    );
  }

  factory OperacionPendiente.estadoOrden({
    required int ordenId,
    required String estado,
    String? estadoPrevio,
    String? numeroOrden,
  }) =>
      OperacionPendiente.nueva(TipoOperacion.estadoOrden, {
        'orden_id': ordenId,
        'estado': estado,
        'estado_prev': estadoPrevio,
        'numero_orden': numeroOrden,
      });

  factory OperacionPendiente.editarOrden({
    required int ordenId,
    required Map<String, dynamic> cambios,
    String? numeroOrden,
  }) =>
      OperacionPendiente.nueva(TipoOperacion.editarOrden, {
        'orden_id': ordenId,
        'cambios': cambios,
        'numero_orden': numeroOrden,
      });

  factory OperacionPendiente.pago({
    required int ordenId,
    required double monto,
    required String metodo,
    String? nota,
    String? numeroOperacion,
    String? numeroOrden,
  }) =>
      OperacionPendiente.nueva(TipoOperacion.pago, {
        'orden_id': ordenId,
        'monto': monto,
        'metodo': metodo,
        if (nota != null && nota.isNotEmpty) 'nota': nota,
        if (numeroOperacion != null && numeroOperacion.isNotEmpty)
          'numero_operacion': numeroOperacion,
        'numero_orden': numeroOrden,
      });

  /// Un cobro con uno o varios métodos (pago mixto). Con varias partes se
  /// guarda como una sola operación para que las filas entren juntas o
  /// ninguna: nunca queda cobrada sólo la mitad.
  factory OperacionPendiente.cobro({
    required int ordenId,
    required List<Map<String, dynamic>> partes,
    String? nota,
    String? numeroOrden,
  }) {
    if (partes.length == 1) {
      final p = partes.single;
      return OperacionPendiente.pago(
        ordenId: ordenId,
        monto: (p['monto'] as num).toDouble(),
        metodo: p['metodo'] as String,
        numeroOperacion: p['numero_operacion'] as String?,
        nota: nota,
        numeroOrden: numeroOrden,
      );
    }
    return OperacionPendiente.nueva(TipoOperacion.pago, {
      'orden_id': ordenId,
      'pagos': partes,
      if (nota != null && nota.isNotEmpty) 'nota': nota,
      'numero_orden': numeroOrden,
    });
  }

  /// Las filas de `pago` que escribe un cobro: una por método. Los cobros de
  /// un solo método (y los guardados antes del pago mixto) llevan los datos
  /// sueltos, sin la lista.
  List<Map<String, dynamic>> get partesPago {
    final lista = datos['pagos'];
    if (lista is List) {
      return [for (final p in lista) Map<String, dynamic>.from(p as Map)];
    }
    return [
      {
        'monto': datos['monto'],
        'metodo': datos['metodo'],
        if (datos['numero_operacion'] != null) 'numero_operacion': datos['numero_operacion'],
      },
    ];
  }

  factory OperacionPendiente.editarCliente({
    required int clienteId,
    required Map<String, dynamic> cambios,
    String? nombreCliente,
  }) =>
      OperacionPendiente.nueva(TipoOperacion.editarCliente, {
        'cliente_id': clienteId,
        'cambios': cambios,
        'nombre_cliente': nombreCliente,
      });

  int? get ordenId => datos['orden_id'] as int?;

  OperacionPendiente copyWith({bool? dudosa, String? error}) => OperacionPendiente(
        id: id,
        tipo: tipo,
        datos: datos,
        creada: creada,
        dudosa: dudosa ?? this.dudosa,
        error: error ?? this.error,
      );

  /// Qué cambio es, dicho para el usuario.
  String get descripcion {
    final orden = datos['numero_orden'] as String? ?? 'Orden #${datos['orden_id']}';
    switch (tipo) {
      case TipoOperacion.estadoOrden:
        return '$orden: estado a «${StatusHelper.obtenerTexto(datos['estado'] as String)}»';
      case TipoOperacion.editarOrden:
        final cambios = datos['cambios'] as Map? ?? const {};
        if (cambios.length == 1 && cambios.containsKey('tecnico_id')) {
          return '$orden: técnico asignado';
        }
        return '$orden: corrección de datos';
      case TipoOperacion.pago:
        final partes = partesPago;
        final monto = partes.fold<double>(0, (s, p) => s + (p['monto'] as num).toDouble());
        final metodos = partes.map((p) => p['metodo']).join(' + ');
        return '$orden: cobro de ${CurrencyFormatter.format(monto)} ($metodos)';
      case TipoOperacion.editarCliente:
        final nombre = datos['nombre_cliente'] as String? ?? 'cliente #${datos['cliente_id']}';
        return 'Datos de $nombre';
      default:
        return 'Cambio sin conexión';
    }
  }

  /// Hora local del cambio, para mostrar.
  DateTime get fechaLocal => DateTime.parse(creada).toLocal();

  Map<String, dynamic> toJson() => {
        'id': id,
        'tipo': tipo,
        'datos': datos,
        'creada': creada,
        'dudosa': dudosa,
        if (error != null) 'error': error,
      };

  factory OperacionPendiente.fromJson(Map<String, dynamic> json) => OperacionPendiente(
        id: json['id'] as String,
        tipo: json['tipo'] as String,
        datos: Map<String, dynamic>.from(json['datos'] as Map),
        creada: json['creada'] as String,
        dudosa: json['dudosa'] as bool? ?? false,
        error: json['error'] as String?,
      );
}
