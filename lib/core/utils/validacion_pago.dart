/// Reglas de un cobro: número de operación de Yape/Plin y tope del saldo.
///
/// Son funciones puras para poder probarlas sin pantalla. La base vuelve a
/// revisar el tope con su disparador, así que esto es para avisar antes.
library;

import '../../data/models/pago_model.dart';
import 'currency_formatter.dart';

/// Margen para que los céntimos de redondeo no bloqueen un cobro que en la
/// práctica cancela la deuda. Es el mismo que usa la base (0.005).
const double toleranciaCobro = 0.01;

/// Métodos que dejan un número de operación en el aplicativo del cliente.
const Set<String> metodosConOperacion = {'yape', 'plin'};

/// Largo aceptado del número de operación, ya limpio.
const int largoMinimoOperacion = 4;
const int largoMaximoOperacion = 20;

bool requiereNumeroOperacion(String metodo) =>
    metodosConOperacion.contains(metodo.toLowerCase());

/// Quita espacios y guiones y pasa a mayúsculas: «0012 3456» → «00123456».
String limpiarNumeroOperacion(String? valor) =>
    (valor ?? '').replaceAll(RegExp(r'[\s\-]'), '').toUpperCase();

/// Mensaje de error del número de operación, o null si está bien. Para los
/// métodos que no lo usan siempre es null.
String? validarNumeroOperacion(String metodo, String? valor) {
  if (!requiereNumeroOperacion(metodo)) return null;
  final limpio = limpiarNumeroOperacion(valor);
  if (limpio.isEmpty) return 'Ingresa el N° de operación';
  if (!RegExp(r'^[A-Z0-9]+$').hasMatch(limpio)) {
    return 'Sólo números y letras';
  }
  if (limpio.length < largoMinimoOperacion || limpio.length > largoMaximoOperacion) {
    return 'Debe tener entre $largoMinimoOperacion y $largoMaximoOperacion caracteres';
  }
  return null;
}

/// Lee un monto escrito a mano: acepta coma decimal. Null si no es número.
double? leerMonto(String? texto) {
  final limpio = (texto ?? '').trim().replaceAll(',', '.');
  if (limpio.isEmpty) return null;
  return double.tryParse(limpio);
}

/// Revisa todas las partes de un cobro juntas. Devuelve el primer problema
/// en palabras para el usuario, o null si se puede guardar.
String? validarCobro(List<PartePago> partes, double saldoPendiente) {
  if (partes.isEmpty) return 'Ingresa un monto';
  var suma = 0.0;
  final operaciones = <String>{};
  for (final parte in partes) {
    if (parte.monto <= 0) return 'Cada monto debe ser mayor que cero';
    final error = validarNumeroOperacion(parte.metodo, parte.numeroOperacion);
    if (error != null) return '${_nombreMetodo(parte.metodo)}: $error';
    if (requiereNumeroOperacion(parte.metodo)) {
      final clave = '${parte.metodo}:${limpiarNumeroOperacion(parte.numeroOperacion)}';
      if (!operaciones.add(clave)) return 'El N° de operación está repetido';
    }
    suma += parte.monto;
  }
  if (suma > saldoPendiente + toleranciaCobro) {
    return 'La suma (${CurrencyFormatter.format(suma)}) supera el saldo de '
        '${CurrencyFormatter.format(saldoPendiente)}';
  }
  return null;
}

String _nombreMetodo(String metodo) {
  switch (metodo) {
    case 'yape':
      return 'Yape';
    case 'plin':
      return 'Plin';
    default:
      return metodo;
  }
}
