import 'servicio_catalogo_model.dart';

class ItemOrdenModel {
  final int id;
  final int? ordenId;
  final int? servicioId;
  final int cantidad;
  final double precioUnitario;
  final double subtotal;
  final ServicioCatalogoModel? servicio;

  ItemOrdenModel({
    required this.id,
    this.ordenId,
    this.servicioId,
    this.cantidad = 1,
    required this.precioUnitario,
    required this.subtotal,
    this.servicio,
  });

  static int? _aInt(dynamic valor) {
    if (valor == null) return null;
    if (valor is int) return valor;
    if (valor is num) return valor.toInt();
    return int.tryParse(valor.toString());
  }

  static double _aDouble(dynamic valor) {
    if (valor == null) return 0.0;
    if (valor is num) return valor.toDouble();
    return double.tryParse(valor.toString()) ?? 0.0;
  }

  factory ItemOrdenModel.fromJson(Map<String, dynamic> json) {
    final precioUnitario = _aDouble(json['precio_unitario']);
    final cantidad = _aInt(json['cantidad']) ?? 1;
    final subtotal = json['subtotal'] != null
        ? _aDouble(json['subtotal'])
        : precioUnitario * cantidad;

    return ItemOrdenModel(
      id: _aInt(json['id']) ?? 0,
      ordenId: _aInt(json['orden_id']),
      servicioId: _aInt(json['servicio_id']),
      cantidad: cantidad,
      precioUnitario: precioUnitario,
      subtotal: subtotal,
      servicio: json['servicio_catalogo'] is Map
          ? ServicioCatalogoModel.fromJson(
              Map<String, dynamic>.from(json['servicio_catalogo'] as Map),
            )
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      if (ordenId != null) 'orden_id': ordenId,
      if (servicioId != null) 'servicio_id': servicioId,
      'cantidad': cantidad,
      'precio_unitario': precioUnitario,
      'subtotal': subtotal,
    };
  }
}
