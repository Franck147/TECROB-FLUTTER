class PagoModel {
  final int id;
  final int ordenId;
  final double monto;
  final String metodo; // 'efectivo', 'yape', 'plin', 'transferencia', 'tarjeta'
  final String? nota;

  /// N° de operación de Yape o Plin, para ubicar el pago en el aplicativo.
  final String? numeroOperacion;
  final String? createdAt;

  PagoModel({
    required this.id,
    required this.ordenId,
    required this.monto,
    required this.metodo,
    this.nota,
    this.numeroOperacion,
    this.createdAt,
  });

  /// Método y, si lo hay, el número de operación: «Yape · Op. 12345678».
  String get metodoConOperacion {
    final op = numeroOperacion?.trim() ?? '';
    return op.isEmpty ? metodoFormateado : '$metodoFormateado · Op. $op';
  }

  String get metodoFormateado {
    switch (metodo.toLowerCase()) {
      case 'efectivo':
        return 'Efectivo';
      case 'yape':
        return 'Yape';
      case 'plin':
        return 'Plin';
      case 'transferencia':
        return 'Transferencia';
      case 'tarjeta':
        return 'Tarjeta';
      default:
        return metodo;
    }
  }

  static double _aDouble(dynamic valor) {
    if (valor == null) return 0.0;
    if (valor is num) return valor.toDouble();
    return double.tryParse(valor.toString()) ?? 0.0;
  }

  factory PagoModel.fromJson(Map<String, dynamic> json) {
    return PagoModel(
      id: json['id'] is int ? json['id'] as int : int.tryParse(json['id'].toString()) ?? 0,
      ordenId: json['orden_id'] is int ? json['orden_id'] as int : int.tryParse(json['orden_id'].toString()) ?? 0,
      monto: _aDouble(json['monto']),
      metodo: json['metodo'] as String? ?? 'efectivo',
      nota: json['nota'] as String?,
      numeroOperacion: json['numero_operacion']?.toString(),
      createdAt: json['created_at'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'orden_id': ordenId,
      'monto': monto,
      'metodo': metodo,
      if (nota != null) 'nota': nota,
      if (numeroOperacion != null) 'numero_operacion': numeroOperacion,
      if (createdAt != null) 'created_at': createdAt,
    };
  }
}

/// Una parte de un cobro: el monto que entra por un método. Un pago mixto
/// (efectivo + Yape) son dos partes, que se guardan como dos filas de `pago`.
class PartePago {
  final double monto;
  final String metodo;

  /// Obligatorio para Yape y Plin; null para el resto.
  final String? numeroOperacion;

  const PartePago({
    required this.monto,
    required this.metodo,
    this.numeroOperacion,
  });

  Map<String, dynamic> toJson() => {
        'monto': monto,
        'metodo': metodo,
        if (numeroOperacion != null && numeroOperacion!.isNotEmpty)
          'numero_operacion': numeroOperacion,
      };

  factory PartePago.fromJson(Map<String, dynamic> json) => PartePago(
        monto: (json['monto'] as num).toDouble(),
        metodo: json['metodo'] as String,
        numeroOperacion: json['numero_operacion'] as String?,
      );

  @override
  String toString() => 'PartePago($monto, $metodo, $numeroOperacion)';
}
