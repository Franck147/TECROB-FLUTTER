import '../../data/models/orden_model.dart';

/// Lo que lleva el QR de los stickers y del ticket: el número de la orden
/// ("ORD-0021") o, si la orden aún no tenía número, "ORDEN-<id>".
/// Ver StickerLabelService.codigoOrden.
class CodigoOrdenQr {
  /// La parte numérica de "ORD-0021" (21), o null si el código trae el id.
  final int? numero;

  /// El id de la orden cuando el código es "ORDEN-<id>".
  final int? id;

  /// El texto leído, limpio, para los mensajes.
  final String texto;

  const CodigoOrdenQr._({this.numero, this.id, required this.texto});

  static final _porId = RegExp(r'ORDEN-?(\d+)');
  static final _porNumero = RegExp(r'ORD-?(\d+)');
  static final _soloDigitos = RegExp(r'^#?(\d{1,7})$');

  /// Interpreta lo que devolvió la cámara. Null si no es de una orden.
  ///
  /// Acepta mayúsculas o minúsculas, almohadilla, espacios y el código dentro
  /// de un texto más largo (por si un día el QR lleva un enlace). Unos pocos
  /// dígitos sueltos se toman como el número de la orden.
  static CodigoOrdenQr? interpretar(String? leido) {
    final limpio = (leido ?? '').trim().toUpperCase().replaceAll(RegExp(r'\s+'), '');
    if (limpio.isEmpty) return null;

    final id = _porId.firstMatch(limpio);
    if (id != null) {
      return CodigoOrdenQr._(id: int.parse(id.group(1)!), texto: id.group(0)!);
    }
    final numero = _porNumero.firstMatch(limpio) ?? _soloDigitos.firstMatch(limpio);
    if (numero != null) {
      final n = int.parse(numero.group(1)!);
      return CodigoOrdenQr._(numero: n, texto: numeroOrden(n));
    }
    return null;
  }

  /// "ORD-0021", como lo escribe la base al crear la orden.
  static String numeroOrden(int n) => 'ORD-${n.toString().padLeft(4, '0')}';

  /// El número de orden a buscar en la base, si el código lo trae.
  String? get numeroOrdenBuscado => numero == null ? null : numeroOrden(numero!);

  bool coincide(OrdenModel orden) {
    if (id != null) return orden.id == id;
    final digitos = (orden.numeroOrden ?? '').replaceAll(RegExp(r'\D'), '');
    return digitos.isNotEmpty && int.tryParse(digitos) == numero;
  }

  /// La orden del código entre las ya cargadas, o null.
  OrdenModel? buscarEn(Iterable<OrdenModel> ordenes) {
    for (final o in ordenes) {
      if (coincide(o)) return o;
    }
    return null;
  }
}
