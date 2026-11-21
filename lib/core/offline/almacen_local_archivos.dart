import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import 'almacen_datos.dart';

/// Guarda cada clave en su propio archivo JSON, en la carpeta privada de la
/// app.
///
/// Las escrituras de una misma clave van en fila, y cada una escribe primero
/// a un archivo temporal que luego reemplaza al bueno: si la app se cierra a
/// mitad de una escritura, queda la copia anterior entera y no un archivo
/// cortado que ya no se pueda leer.
class AlmacenLocal implements AlmacenDatos {
  final Directory _carpeta;
  final Map<String, Future<void>> _escrituras = {};

  AlmacenLocal._(this._carpeta);

  static Future<AlmacenDatos> abrir() async {
    final base = await getApplicationSupportDirectory();
    final carpeta = Directory('${base.path}${Platform.pathSeparator}sin_conexion');
    await carpeta.create(recursive: true);
    return AlmacenLocal._(carpeta);
  }

  File _archivo(String clave) =>
      File('${_carpeta.path}${Platform.pathSeparator}$clave.json');

  @override
  Future<Object?> leer(String clave) async {
    await _escrituras[clave];
    final archivo = _archivo(clave);
    try {
      if (!await archivo.exists()) return null;
      return jsonDecode(await archivo.readAsString());
    } catch (e) {
      debugPrint('No se pudo leer la copia local "$clave": $e');
      return null;
    }
  }

  @override
  Future<void> guardar(String clave, Object? valor) {
    final anterior = _escrituras[clave] ?? Future<void>.value();
    final esta = anterior.then((_) => _escribir(clave, valor));
    // La fila sigue aunque una escritura falle; el error le llega a quien
    // pidió esta escritura, no a la siguiente.
    _escrituras[clave] = esta.catchError((Object _) {});
    return esta;
  }

  Future<void> _escribir(String clave, Object? valor) async {
    final archivo = _archivo(clave);
    if (valor == null) {
      if (await archivo.exists()) await archivo.delete();
      return;
    }
    final temporal = File('${archivo.path}.tmp');
    await temporal.writeAsString(jsonEncode(valor), flush: true);
    await temporal.rename(archivo.path);
  }

  @override
  Future<void> borrarTodo() async {
    await Future.wait(_escrituras.values);
    if (!await _carpeta.exists()) return;
    await for (final entrada in _carpeta.list()) {
      try {
        await entrada.delete(recursive: true);
      } catch (e) {
        debugPrint('No se pudo borrar ${entrada.path}: $e');
      }
    }
  }
}
