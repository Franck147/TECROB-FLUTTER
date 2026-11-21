import 'dart:convert';

/// Dónde guarda el [ServicioOffline] la copia de datos y la cola de cambios.
abstract interface class AlmacenDatos {
  /// Lo guardado con esa clave, ya decodificado de JSON, o null.
  Future<Object?> leer(String clave);

  /// Guarda [valor] (cualquier cosa que acepte `jsonEncode`). Con null borra
  /// la clave.
  Future<void> guardar(String clave, Object? valor);

  Future<void> borrarTodo();
}

/// Guarda en memoria: se pierde al cerrar la app. Lo usan el navegador (que
/// sin conexión no puede ni abrir la app) y las pruebas.
///
/// Copia los valores al guardar y al leer para comportarse igual que el de
/// archivos: modificar lo leído no cambia lo guardado.
class AlmacenEnMemoria implements AlmacenDatos {
  final Map<String, String> _datos = {};

  @override
  Future<Object?> leer(String clave) async {
    final texto = _datos[clave];
    return texto == null ? null : jsonDecode(texto);
  }

  @override
  Future<void> guardar(String clave, Object? valor) async {
    if (valor == null) {
      _datos.remove(clave);
    } else {
      _datos[clave] = jsonEncode(valor);
    }
  }

  @override
  Future<void> borrarTodo() async => _datos.clear();
}
