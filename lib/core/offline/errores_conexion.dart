import 'dart:async';

import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

/// No hay internet y tampoco hay una copia guardada de lo que se pidió.
class SinConexionException implements Exception {
  final String mensaje;

  const SinConexionException([
    this.mensaje = 'Sin conexión a internet y este equipo todavía no tiene '
        'datos guardados. Conéctate una vez para descargarlos.',
  ]);

  @override
  String toString() => mensaje;
}

/// El cambio guardado sin conexión ya no se puede aplicar: alguien cambió la
/// orden antes que nosotros.
class ConflictoException implements Exception {
  final String mensaje;

  const ConflictoException(this.mensaje);

  @override
  String toString() => mensaje;
}

/// Si el error viene de no poder hablar con el servidor (sin red, sin DNS,
/// tiempo agotado), y no de que el servidor rechazara la petición.
bool esErrorDeConexion(Object e) {
  if (e is SinConexionException) return true;
  if (e is TimeoutException) return true;
  if (e is http.ClientException) return true;
  if (e is AuthRetryableFetchException) return true;
  final texto = e.toString();
  const pistas = [
    'SocketException',
    'Failed host lookup',
    'Connection refused',
    'Connection reset',
    'Connection closed',
    'Network is unreachable',
    'No route to host',
    'HandshakeException',
    'XMLHttpRequest error',
    'Failed to fetch',
  ];
  return pistas.any(texto.contains);
}

/// Si el fallo de conexión ocurrió antes de que la petición saliera del
/// equipo. Cuando no lo sabemos (se agotó el tiempo, se cortó a medias), el
/// servidor pudo haberla recibido y hay que comprobarlo antes de repetirla.
bool esFalloAntesDeEnviar(Object e) {
  if (e is SinConexionException) return true;
  final texto = e.toString();
  return texto.contains('Failed host lookup') ||
      texto.contains('Connection refused') ||
      texto.contains('Network is unreachable') ||
      texto.contains('No route to host');
}

/// Texto para mostrar al usuario. [accion] completa la frase cuando falta
/// internet: «Para crear la orden se necesita internet».
String mensajeDeError(Object e, {String? accion}) {
  if (e is SinConexionException) return e.mensaje;
  if (e is ConflictoException) return e.mensaje;
  if (esErrorDeConexion(e)) {
    return accion == null
        ? 'Sin conexión a internet. Vuelve a intentarlo cuando regrese.'
        : 'Sin conexión a internet: para $accion se necesita internet.';
  }
  if (e is PostgrestException) return e.message;
  if (e is AuthException) return e.message;
  return e.toString();
}
