import 'package:url_launcher/url_launcher.dart';

import '../utils/currency_formatter.dart';
import '../utils/status_helper.dart';

class WhatsappService {
  static const String _firma = 'MULTISERVICIOS TECROB SYS';

  static String formatearNumeroPeru(String telefono) {
    final limpio = telefono.replaceAll(RegExp(r'\D'), '');
    if (limpio.startsWith('51') && limpio.length >= 11) {
      return limpio;
    }
    return '51$limpio';
  }

  static Future<bool> abrirChat({
    required String telefono,
    String mensaje = '',
  }) async {
    final numero = formatearNumeroPeru(telefono);
    final encodedMessage = Uri.encodeComponent(mensaje);
    final urlString = mensaje.isNotEmpty
        ? 'https://wa.me/$numero?text=$encodedMessage'
        : 'https://wa.me/$numero';

    final uri = Uri.parse(urlString);
    try {
      if (await canLaunchUrl(uri)) {
        return await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
    } catch (_) {}
    return false;
  }

  static Future<bool> realizarLlamada(String telefono) async {
    final numero = formatearNumeroPeru(telefono);
    final uri = Uri.parse('tel:+$numero');
    try {
      if (await canLaunchUrl(uri)) {
        return await launchUrl(uri);
      }
    } catch (_) {}
    return false;
  }

  /// El número de orden sin el "#" delante, para no duplicarlo en el texto.
  static String _numero(String numeroOrden) => numeroOrden.replaceFirst(RegExp(r'^#+'), '');

  static String generarMensajeOrdenLista({
    required String nombreCliente,
    required String equipo,
    required String numeroOrden,
  }) {
    return 'Hola $nombreCliente, le saludamos de $_firma. Su equipo $equipo '
        '(Orden #${_numero(numeroOrden)}) ya está LISTO para recoger. '
        'Puede pasar a retirarlo cuando guste; recuerde traer su ticket.';
  }

  static String generarMensajeRecibido({
    required String nombreCliente,
    required String equipo,
    required String numeroOrden,
  }) {
    return 'Hola $nombreCliente, le saludamos de $_firma. Recibimos su $equipo '
        'con la Orden #${_numero(numeroOrden)}. Le avisaremos por este medio el '
        'diagnóstico y cuando esté listo para recoger.';
  }

  static String generarMensajeEstado({
    required String nombreCliente,
    required String numeroOrden,
    required String estado,
  }) {
    final etiqueta = StatusHelper.obtenerTexto(estado).toUpperCase();
    return 'Hola $nombreCliente, le saludamos de $_firma. El estado actual de su '
        'Orden #${_numero(numeroOrden)} es: $etiqueta.';
  }

  static String generarMensajePago({
    required String nombreCliente,
    required String numeroOrden,
    required double monto,
    required String metodo,
    required double saldo,
  }) {
    final restante = saldo > 0.009
        ? 'Saldo pendiente: ${CurrencyFormatter.format(saldo)}.'
        : 'Su orden quedó totalmente pagada.';
    return 'Hola $nombreCliente, $_firma confirma su pago de '
        '${CurrencyFormatter.format(monto)} ($metodo) para la Orden '
        '#${_numero(numeroOrden)}. $restante ¡Gracias por su confianza!';
  }

  static Future<bool> enviarNotificacionEstado({
    required String telefono,
    required String nombreCliente,
    required String numeroOrden,
    required String estado,
  }) {
    final mensaje = generarMensajeEstado(
      nombreCliente: nombreCliente,
      numeroOrden: numeroOrden,
      estado: estado,
    );
    return abrirChat(telefono: telefono, mensaje: mensaje);
  }
}
