import 'package:flutter/foundation.dart';

import '../../core/constants/app_constants.dart';

/// Lo que el administrador puede cambiar del ticket y de los stickers:
/// encabezado, términos y condiciones, mensaje final y tamaño de stickers.
///
/// Se guarda en la base (tabla `ajustes_taller`, clave `ticket`) como un JSON,
/// así todos los equipos imprimen igual. Lo que falte en el JSON toma el valor
/// por defecto, para que un ajuste nuevo no rompa lo guardado antes.
@immutable
class AjustesTicket {
  // ── Encabezado ──
  final bool mostrarLogo;
  final String razonSocial;
  final String ruc;
  final String subtitulo;
  final String direccion;
  final String celular;
  final String email;

  // ── Pie ──

  /// Una condición por línea.
  final String terminos;

  /// Texto final del ticket, debajo de la firma. Puede tener varias líneas.
  final String mensajePie;
  final bool mostrarFirma;

  // ── Stickers ──

  /// Medida de la etiqueta del rollo de stickers: una clave de [formatosSticker].
  final String formatoSticker;

  /// Compacto: sólo el QR, el número de orden y el código (EQUIPO / ACC-01).
  /// Completo: además la descripción, el cliente y la fecha.
  final bool stickerCompacto;

  const AjustesTicket({
    required this.mostrarLogo,
    required this.razonSocial,
    required this.ruc,
    required this.subtitulo,
    required this.direccion,
    required this.celular,
    required this.email,
    required this.terminos,
    required this.mensajePie,
    required this.mostrarFirma,
    required this.formatoSticker,
    required this.stickerCompacto,
  });

  /// Medidas de etiqueta que se ofrecen, en mm (ancho × alto).
  static const Map<String, (double, double)> formatosSticker = {
    '50x30': (50, 30),
    '40x30': (40, 30),
    '40x25': (40, 25),
    '30x20': (30, 20),
  };

  static String etiquetaFormato(String clave) {
    final medida = formatosSticker[clave];
    if (medida == null) return clave;
    return '${medida.$1.round()} × ${medida.$2.round()} mm';
  }

  static const String terminosPorDefecto =
      'Garantía de 30 días sobre el trabajo realizado, desde la entrega.\n'
      'Los equipos no retirados en 60 días desde la fecha prometida se consideran en abandono.\n'
      'No nos responsabilizamos por información no respaldada.';

  static const String mensajePiePorDefecto =
      'Conserve este ticket para retirar su equipo.\n¡Gracias por su confianza!';

  static const AjustesTicket porDefecto = AjustesTicket(
    mostrarLogo: true,
    razonSocial: AppConstants.empresaRazonSocial,
    ruc: AppConstants.empresaRuc,
    subtitulo: AppConstants.empresaSubtitulo,
    direccion: AppConstants.empresaDireccion,
    celular: AppConstants.empresaCelular,
    email: AppConstants.empresaEmail,
    terminos: terminosPorDefecto,
    mensajePie: mensajePiePorDefecto,
    mostrarFirma: true,
    formatoSticker: '50x30',
    stickerCompacto: true,
  );

  /// Los ajustes con los que se imprime ahora. Se cargan al entrar a la app
  /// y cambian cuando el administrador guarda; mientras tanto valen los de
  /// fábrica, así imprimir nunca depende de tener conexión.
  static final ValueNotifier<AjustesTicket> vigentes = ValueNotifier(porDefecto);

  /// Las condiciones, una por línea, sin viñetas ni líneas vacías.
  List<String> get listaTerminos => _lineas(terminos, quitarVinetas: true);

  List<String> get lineasPie => _lineas(mensajePie);

  /// Ancho y alto del sticker en mm.
  (double, double) get medidaSticker =>
      formatosSticker[formatoSticker] ?? formatosSticker['50x30']!;

  /// "Cel: 943 582 185 · logistica@tecrobsys.com", sin las partes vacías.
  String get lineaContacto => [
        if (celular.trim().isNotEmpty) 'Cel: ${celular.trim()}',
        if (email.trim().isNotEmpty) email.trim(),
      ].join(' · ');

  /// Las líneas del encabezado debajo de la razón social, sin las vacías.
  List<String> get lineasEncabezado => [
        if (ruc.trim().isNotEmpty) 'RUC: ${ruc.trim()}',
        if (subtitulo.trim().isNotEmpty) subtitulo.trim(),
        if (direccion.trim().isNotEmpty) direccion.trim(),
        if (lineaContacto.isNotEmpty) lineaContacto,
      ];

  static List<String> _lineas(String texto, {bool quitarVinetas = false}) => [
        for (final linea in texto.split('\n'))
          if (linea.trim().isNotEmpty)
            quitarVinetas
                ? linea.trim().replaceFirst(RegExp(r'^[-•*·]+\s*'), '')
                : linea.trim(),
      ].where((l) => l.isNotEmpty).toList();

  AjustesTicket copyWith({
    bool? mostrarLogo,
    String? razonSocial,
    String? ruc,
    String? subtitulo,
    String? direccion,
    String? celular,
    String? email,
    String? terminos,
    String? mensajePie,
    bool? mostrarFirma,
    String? formatoSticker,
    bool? stickerCompacto,
  }) {
    return AjustesTicket(
      mostrarLogo: mostrarLogo ?? this.mostrarLogo,
      razonSocial: razonSocial ?? this.razonSocial,
      ruc: ruc ?? this.ruc,
      subtitulo: subtitulo ?? this.subtitulo,
      direccion: direccion ?? this.direccion,
      celular: celular ?? this.celular,
      email: email ?? this.email,
      terminos: terminos ?? this.terminos,
      mensajePie: mensajePie ?? this.mensajePie,
      mostrarFirma: mostrarFirma ?? this.mostrarFirma,
      formatoSticker: formatoSticker ?? this.formatoSticker,
      stickerCompacto: stickerCompacto ?? this.stickerCompacto,
    );
  }

  Map<String, dynamic> toJson() => {
        'mostrar_logo': mostrarLogo,
        'razon_social': razonSocial,
        'ruc': ruc,
        'subtitulo': subtitulo,
        'direccion': direccion,
        'celular': celular,
        'email': email,
        'terminos': terminos,
        'mensaje_pie': mensajePie,
        'mostrar_firma': mostrarFirma,
        'formato_sticker': formatoSticker,
        'sticker_compacto': stickerCompacto,
      };

  /// Lee lo guardado. Lo que falte o venga con otro tipo toma el valor por
  /// defecto; null devuelve [porDefecto].
  factory AjustesTicket.fromJson(Map<String, dynamic>? json) {
    if (json == null) return porDefecto;
    const d = porDefecto;
    String texto(String clave, String defecto) {
      final v = json[clave];
      return v is String ? v : defecto;
    }

    bool booleano(String clave, bool defecto) {
      final v = json[clave];
      return v is bool ? v : defecto;
    }

    final formato = texto('formato_sticker', d.formatoSticker);
    return AjustesTicket(
      mostrarLogo: booleano('mostrar_logo', d.mostrarLogo),
      razonSocial: texto('razon_social', d.razonSocial),
      ruc: texto('ruc', d.ruc),
      subtitulo: texto('subtitulo', d.subtitulo),
      direccion: texto('direccion', d.direccion),
      celular: texto('celular', d.celular),
      email: texto('email', d.email),
      terminos: texto('terminos', d.terminos),
      mensajePie: texto('mensaje_pie', d.mensajePie),
      mostrarFirma: booleano('mostrar_firma', d.mostrarFirma),
      formatoSticker: formatosSticker.containsKey(formato) ? formato : d.formatoSticker,
      stickerCompacto: booleano('sticker_compacto', d.stickerCompacto),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is AjustesTicket && mapEquals(other.toJson(), toJson());

  @override
  int get hashCode => Object.hashAll(toJson().values);
}
