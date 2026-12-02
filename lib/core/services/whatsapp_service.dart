import 'package:url_launcher/url_launcher.dart';

import '../utils/currency_formatter.dart';
import '../utils/status_helper.dart';

class WhatsappService {
  static const String _firma = 'MULTISERVICIOS TECROB SYS';

  /// Código de país del Perú, sin "+".
  static const String _codigoPeru = '51';

  /// Deja el celular como lo pide `wa.me`: sólo dígitos, con el código de
  /// país una sola vez y sin "+" (`51987654321`).
  ///
  /// Acepta lo que se suele escribir: espacios, guiones, paréntesis, "+51",
  /// "0051" o el "51" repetido ("+51 51 987…"). Un celular peruano son 9
  /// dígitos que empiezan en 9; si después de limpiar queda otra cosa (un
  /// número extranjero ya con su código, por ejemplo) se deja tal cual.
  /// Devuelve '' si no hay ningún dígito.
  static String formatearNumeroPeru(String telefono) {
    var digitos = telefono.replaceAll(RegExp(r'\D'), '');
    if (digitos.startsWith('00')) digitos = digitos.substring(2);
    // Se quita el 51 (aunque venga repetido) mientras deje al menos un
    // celular completo detrás.
    while (digitos.startsWith(_codigoPeru) && digitos.length >= 11) {
      digitos = digitos.substring(_codigoPeru.length);
    }
    if (esCelularPeru(digitos)) return '$_codigoPeru$digitos';
    return digitos;
  }

  /// Si son exactamente 9 dígitos que empiezan en 9.
  static bool esCelularPeru(String digitos) => RegExp(r'^9\d{8}$').hasMatch(digitos);

  /// Enlace de chat de WhatsApp: `https://wa.me/51987654321`, con el mensaje
  /// codificado si lo hay. Null si el teléfono no tiene dígitos.
  static Uri? enlaceChat(String telefono, {String mensaje = ''}) {
    final numero = formatearNumeroPeru(telefono);
    if (numero.isEmpty) return null;
    return Uri.parse(mensaje.isNotEmpty
        ? 'https://wa.me/$numero?text=${Uri.encodeComponent(mensaje)}'
        : 'https://wa.me/$numero');
  }

  static Future<bool> abrirChat({
    required String telefono,
    String mensaje = '',
  }) async {
    final uri = enlaceChat(telefono, mensaje: mensaje);
    if (uri == null) return false;
    try {
      if (await canLaunchUrl(uri)) {
        return await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
    } catch (_) {}
    return false;
  }

  static Future<bool> realizarLlamada(String telefono) async {
    final numero = formatearNumeroPeru(telefono);
    if (numero.isEmpty) return false;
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
