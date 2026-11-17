import 'package:flutter/widgets.dart';

/// Cortes de ancho para adaptar la app al navegador y a tablets.
///
/// La app nació para celular. A partir de [anchoLateral] la barra inferior se
/// vuelve un menú lateral, las listas pasan a rejilla y las hojas inferiores
/// se muestran como diálogos centrados.
class Responsive {
  Responsive._();

  /// Desde aquí hay menú lateral (compacto) en vez de barra inferior.
  static const double anchoLateral = 720;

  /// Desde aquí el menú lateral muestra también los textos.
  static const double anchoEscritorio = 1100;

  /// Ancho máximo del contenido de las pestañas en pantallas muy grandes.
  static const double anchoContenido = 1320;

  /// Ancho máximo de una pantalla de lectura en una sola columna.
  static const double anchoLectura = 760;

  static bool esAncho(BuildContext context) =>
      MediaQuery.sizeOf(context).width >= anchoLateral;

  static bool esEscritorio(BuildContext context) =>
      MediaQuery.sizeOf(context).width >= anchoEscritorio;

  /// Cuántas tarjetas caben por fila en [ancho], sin bajar de [minimo] px
  /// cada una.
  static int columnas(double ancho, {double minimo = 340, int maximo = 3}) {
    if (!ancho.isFinite || ancho <= 0) return 1;
    return (ancho / minimo).floor().clamp(1, maximo).toInt();
  }
}
