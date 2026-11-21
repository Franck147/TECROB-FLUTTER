/// Copia de datos guardada en el propio equipo, para trabajar sin internet.
///
/// En celular y en Windows se guarda en archivos JSON dentro de la carpeta
/// privada de la app. En el navegador sólo vive en memoria: ahí la app no
/// puede ni abrirse sin conexión, así que una copia en disco no aportaría.
library;

export 'almacen_datos.dart';
export 'almacen_local_memoria.dart'
    if (dart.library.io) 'almacen_local_archivos.dart';
