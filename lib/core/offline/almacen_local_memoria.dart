import 'almacen_datos.dart';

/// En el navegador la copia vive en memoria mientras la pestaña esté abierta.
abstract final class AlmacenLocal {
  static Future<AlmacenDatos> abrir() async => AlmacenEnMemoria();
}
