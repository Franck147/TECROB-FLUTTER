import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../data/models/ajustes_ticket_model.dart';
import '../../data/models/orden_model.dart';
import '../constants/especificaciones_pc.dart';
import '../utils/currency_formatter.dart';
import '../utils/date_formatter.dart';
import '../utils/status_helper.dart';
import 'sticker_label_service.dart';

/// Comprobante de la orden en ticket de 80 mm, el de las impresoras térmicas.
///
/// Reemplaza a la hoja A4: el ticket crece hacia abajo con su contenido, así
/// que no hace falta recortar textos para que quepan. Todo va en negro puro
/// porque las térmicas imprimen los grises tramados y se leen mal.
class PdfInvoiceService {
  static const double _mm = PdfPageFormat.mm;

  /// Rollo de 80 mm de ancho y alto libre.
  static const PdfPageFormat formatoTicket = PdfPageFormat(
    80 * _mm,
    double.infinity,
    marginLeft: 4 * _mm,
    marginRight: 4 * _mm,
    marginTop: 5 * _mm,
    marginBottom: 10 * _mm,
  );

  // ── Generación ──

  /// Con [conStickers], al pie del ticket salen los stickers recortables del
  /// equipo y de cada accesorio, todo en una sola impresión.
  ///
  /// Sin [ajustes] usa los vigentes ([AjustesTicket.vigentes]): encabezado,
  /// términos, mensaje final y tamaño de los stickers que fijó el
  /// administrador.
  static Future<Uint8List> generarTicketBytes(
    OrdenModel orden, {
    bool conStickers = false,
    AjustesTicket? ajustes,
  }) async {
    final a = ajustes ?? AjustesTicket.vigentes.value;
    final documento = pw.Document(
      title: 'Orden ${StickerLabelService.codigoOrden(orden)}',
      author: textoImprimible(a.razonSocial),
    );
    final logo = a.mostrarLogo ? await StickerLabelService.logoImpresion() : null;

    documento.addPage(
      pw.Page(
        pageFormat: formatoTicket,
        build: (_) => pw.Column(
          mainAxisSize: pw.MainAxisSize.min,
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            _ticket(orden, logo, a),
            if (conStickers)
              ..._stickersRecortables(
                StickerLabelService.generarListaStickers(orden),
                compactos: a.stickerCompacto,
              ),
          ],
        ),
      ),
    );

    return documento.save();
  }

  /// La Helvetica del PDF sólo trae los caracteres latinos básicos: lo que
  /// escriba el administrador se pasa a equivalentes que sí imprime (viñetas,
  /// comillas tipográficas, rayas) y lo demás (emojis) se quita, para que no
  /// salga un cuadro vacío ni falle la impresión.
  static String textoImprimible(String texto) {
    const reemplazos = {
      '•': '-',
      '–': '-',
      '—': '-',
      '‘': "'",
      '’': "'",
      '“': '"',
      '”': '"',
      '…': '...',
      '×': 'x',
    };
    final buffer = StringBuffer();
    for (final rune in texto.runes) {
      final c = String.fromCharCode(rune);
      final reemplazo = reemplazos[c];
      if (reemplazo != null) {
        buffer.write(reemplazo);
      } else if (rune == 0x0A || (rune >= 0x20 && rune <= 0x7E) || (rune >= 0xA0 && rune <= 0xFF)) {
        buffer.write(c);
      }
    }
    return buffer.toString();
  }

  // ── Imprimir y compartir ──

  /// Abre el diálogo de impresión del sistema con el ticket, listo para la
  /// impresora térmica. Por defecto lleva al pie los stickers recortables.
  static Future<void> imprimirTicket(
    OrdenModel orden, {
    bool conStickers = true,
    AjustesTicket? ajustes,
  }) async {
    final bytes = await generarTicketBytes(orden, conStickers: conStickers, ajustes: ajustes);
    await Printing.layoutPdf(
      name: 'Ticket_${StickerLabelService.codigoOrden(orden)}',
      format: formatoTicket,
      onLayout: (_) async => bytes,
    );
  }

  /// Abre la hoja de compartir con el ticket en PDF.
  ///
  /// WhatsApp no acepta archivos por enlace `wa.me`, así que el envío pasa por
  /// la hoja de compartir del sistema y ahí se elige el contacto.
  static Future<void> compartirTicket(OrdenModel orden, {AjustesTicket? ajustes}) async {
    final bytes = await generarTicketBytes(orden, ajustes: ajustes);
    await Printing.sharePdf(
      bytes: bytes,
      filename: 'ticket_${StickerLabelService.codigoOrden(orden)}.pdf',
    );
  }

  // ── Ticket ──

  static pw.Widget _ticket(OrdenModel orden, pw.MemoryImage? logo, AjustesTicket a) {
    final cliente = orden.cliente;
    final equipo = orden.equipo;
    final codigo = StickerLabelService.codigoOrden(orden);
    final accesorios = StickerLabelService.accesoriosDe(orden);
    final tecnico = orden.tecnico?.nombreCompleto;
    final razonSocial = textoImprimible(a.razonSocial.trim());
    final terminos = a.listaTerminos.map(textoImprimible).toList();
    final pie = a.lineasPie.map(textoImprimible).toList();

    return pw.Column(
      mainAxisSize: pw.MainAxisSize.min,
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      children: [
        // Encabezado del taller, como lo dejó el administrador. Sin logo, la
        // razón social va más grande y hace de título.
        if (logo != null) ...[
          pw.Center(child: pw.Image(logo, width: 48 * _mm)),
          pw.SizedBox(height: 4),
          if (razonSocial.isNotEmpty) _centrado(razonSocial, tamano: 7.5, negrita: true),
        ] else if (razonSocial.isNotEmpty)
          _centrado(razonSocial, tamano: 11, negrita: true),
        for (final linea in a.lineasEncabezado) _centrado(textoImprimible(linea), tamano: 7),
        _separador(),

        // Número de orden y QR
        pw.Text(
          'ORDEN DE SERVICIO',
          textAlign: pw.TextAlign.center,
          style: const pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold, letterSpacing: 1.2),
        ),
        pw.SizedBox(height: 2),
        pw.Text(
          codigo,
          textAlign: pw.TextAlign.center,
          style: const pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold),
        ),
        pw.SizedBox(height: 2),
        _centrado(
          'Recibido: ${DateFormatter.formatearFechaHora(orden.createdAt)}'
          '${tecnico == null ? '' : ' · $tecnico'}',
          tamano: 7,
        ),
        pw.SizedBox(height: 6),
        pw.Center(
          child: pw.BarcodeWidget(
            barcode: pw.Barcode.qrCode(),
            data: codigo,
            width: 26 * _mm,
            height: 26 * _mm,
          ),
        ),
        pw.SizedBox(height: 6),
        _centrado('Entrega estimada: ${_textoFechaPrometida(orden)}', tamano: 7.5, negrita: true),
        _centrado(
          '${StatusHelper.obtenerTexto(orden.estado)} · Prioridad ${StatusHelper.obtenerTextoPrioridad(orden.prioridad)}',
          tamano: 7,
        ),
        _separador(),

        // Cliente
        _titulo('CLIENTE'),
        _fila('Nombre', cliente?.nombreCompleto ?? '-'),
        if (_tieneTexto(cliente?.dni)) _fila('DNI', cliente!.dni!),
        _fila('Celular', _tieneTexto(cliente?.telefono) ? cliente!.telefono! : '-'),
        pw.SizedBox(height: 5),

        // Equipo
        _titulo('EQUIPO'),
        _fila('Tipo', equipo?.tipoFormateado ?? '-'),
        _fila('Marca / modelo', equipo?.nombreCompleto ?? '-'),
        if (_tieneTexto(equipo?.numeroSerie)) _fila('N° de serie', equipo!.numeroSerie!),
        for (final (etiqueta, valor) in EspecificacionesPc.leer(equipo?.especificaciones))
          _fila(etiqueta, valor),
        if (_tieneTexto(equipo?.descripcionGeneral)) ...[
          pw.SizedBox(height: 2),
          _parrafo('Estado al recibir: ${equipo!.descripcionGeneral!.trim()}'),
        ],
        pw.SizedBox(height: 5),

        // Falla
        _titulo('FALLA REPORTADA'),
        _parrafo(_tieneTexto(equipo?.desperfecto) ? equipo!.desperfecto!.trim() : '-'),
        pw.SizedBox(height: 5),

        // Accesorios
        _titulo('ACCESORIOS (CON STICKER)'),
        if (accesorios.isEmpty)
          _parrafo('Sin accesorios')
        else
          for (var i = 0; i < accesorios.length; i++)
            _fila(StickerLabelService.codigoAccesorio(i), accesorios[i]),
        pw.SizedBox(height: 5),

        // Servicios y cobro
        _titulo('SERVICIO Y PRESUPUESTO'),
        if (orden.itemsServicio.isEmpty)
          _parrafo('Se cotiza después del diagnóstico.')
        else
          for (final item in orden.itemsServicio)
            _fila(
              item.cantidad > 1
                  ? '${item.cantidad} x ${item.servicio?.nombre ?? 'Servicio'}'
                  : (item.servicio?.nombre ?? 'Servicio técnico'),
              CurrencyFormatter.format(item.subtotal),
              etiquetaFlexible: true,
            ),
        pw.SizedBox(height: 3),
        if (orden.descuento > 0) ...[
          _fila('Subtotal', CurrencyFormatter.format(orden.subtotal)),
          _fila('Descuento', '- ${CurrencyFormatter.format(orden.descuento)}'),
        ],
        _fila('Total', CurrencyFormatter.format(orden.total)),
        for (final pago in orden.pagos)
          _fila(
            'Pago ${DateFormatter.formatearFechaCorta(pago.createdAt)} · ${pago.metodoConOperacion}',
            '- ${CurrencyFormatter.format(pago.monto)}',
            etiquetaFlexible: true,
          ),
        pw.SizedBox(height: 3),
        pw.Container(
          padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 4),
          decoration: pw.BoxDecoration(border: pw.Border.all(color: PdfColors.black, width: 0.8)),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                orden.saldoPendiente < -0.009 ? 'A FAVOR' : 'SALDO',
                style: const pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold),
              ),
              pw.Text(
                CurrencyFormatter.format(orden.saldoPendiente.abs()),
                style: const pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold),
              ),
            ],
          ),
        ),
        if (_tieneTexto(orden.observaciones)) ...[
          pw.SizedBox(height: 5),
          _titulo('OBSERVACIONES'),
          _parrafo(orden.observaciones!.trim()),
        ],
        _separador(),

        // Términos y condiciones. Con guion y no con "•": la Helvetica del
        // PDF no trae ese carácter y lo dibujaba como un cuadro.
        if (terminos.isNotEmpty) ...[
          _titulo('TÉRMINOS Y CONDICIONES'),
          for (final termino in terminos) _parrafo('- $termino', tamano: 6.5),
        ],

        // Firma
        if (a.mostrarFirma) ...[
          pw.SizedBox(height: 26),
          pw.Center(
            child: pw.Container(width: 45 * _mm, height: 0.8, color: PdfColors.black),
          ),
          pw.SizedBox(height: 2),
          _centrado('Firma del cliente', tamano: 7),
        ],
        if (pie.isNotEmpty) ...[
          pw.SizedBox(height: 10),
          for (var i = 0; i < pie.length; i++)
            _centrado(pie[i], tamano: i == 0 ? 7.5 : 7, negrita: i == 0),
        ],
      ],
    );
  }

  // ── Stickers recortables al pie del ticket ──

  /// Stickers para recortar con tijera, separados por líneas punteadas.
  /// Llevan el mismo QR que los stickers del rollo, así que el escáner de la
  /// app los lee igual.
  ///
  /// Con [compactos] van de dos en dos y sólo con el QR, el número de orden
  /// y el código (EQUIPO / ACC-01): ocupan menos de la mitad del papel. Si no,
  /// uno por fila con la descripción y el cliente.
  static List<pw.Widget> _stickersRecortables(List<StickerItem> items, {bool compactos = true}) {
    if (items.isEmpty) return const [];
    final filas = <pw.Widget>[];
    if (compactos) {
      for (var i = 0; i < items.length; i += 2) {
        filas.add(pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Expanded(child: _stickerRecortableCompacto(items[i])),
            pw.SizedBox(width: 3 * _mm),
            pw.Expanded(
              child: i + 1 < items.length
                  ? _stickerRecortableCompacto(items[i + 1])
                  : pw.SizedBox(),
            ),
          ],
        ));
      }
    } else {
      filas.addAll(items.map(_stickerRecortable));
    }
    return [
      pw.SizedBox(height: 10),
      _lineaDeCorte(),
      pw.SizedBox(height: 3),
      _centrado('STICKERS DEL EQUIPO Y ACCESORIOS', tamano: 7.5, negrita: true),
      _centrado('Recortar por la línea punteada y pegar en cada pieza', tamano: 6.5),
      pw.SizedBox(height: 4),
      for (final fila in filas) ...[
        fila,
        pw.SizedBox(height: 4),
        _lineaDeCorte(),
        pw.SizedBox(height: 4),
      ],
    ];
  }

  /// Sticker recortable chico: QR, número de orden y código.
  static pw.Widget _stickerRecortableCompacto(StickerItem item) {
    const ladoQr = 15 * _mm;
    return pw.Container(
      padding: const pw.EdgeInsets.all(1.5 * _mm),
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: PdfColors.black, width: 0.8),
        borderRadius: const pw.BorderRadius.all(pw.Radius.circular(3)),
      ),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.center,
        children: [
          pw.BarcodeWidget(
            barcode: pw.Barcode.qrCode(),
            data: item.ordenCodigo,
            width: ladoQr,
            height: ladoQr,
          ),
          pw.SizedBox(width: 1.5 * _mm),
          pw.Expanded(
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.FittedBox(
                  fit: pw.BoxFit.scaleDown,
                  alignment: pw.Alignment.centerLeft,
                  child: pw.Text(
                    item.ordenCodigo,
                    style: const pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold),
                  ),
                ),
                pw.SizedBox(height: 1.5),
                _etiquetaCodigo(item.codigo, tamano: 7),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// El código (EQUIPO / ACC-01) en blanco sobre negro.
  static pw.Widget _etiquetaCodigo(String codigo, {double tamano = 8}) {
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 3, vertical: 1),
      decoration: const pw.BoxDecoration(
        color: PdfColors.black,
        borderRadius: pw.BorderRadius.all(pw.Radius.circular(2)),
      ),
      child: pw.Text(
        codigo,
        style: pw.TextStyle(fontSize: tamano, fontWeight: pw.FontWeight.bold, color: PdfColors.white),
      ),
    );
  }

  static pw.Widget _lineaDeCorte() {
    return pw.Container(
      height: 0,
      decoration: const pw.BoxDecoration(
        border: pw.Border(
          top: pw.BorderSide(color: PdfColors.black, width: 0.8, style: pw.BorderStyle.dashed),
        ),
      ),
    );
  }

  static pw.Widget _stickerRecortable(StickerItem item) {
    const ladoQr = 24 * _mm;
    return pw.Container(
      padding: const pw.EdgeInsets.all(2 * _mm),
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: PdfColors.black, width: 0.8),
        borderRadius: const pw.BorderRadius.all(pw.Radius.circular(3)),
      ),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.center,
        children: [
          pw.BarcodeWidget(
            barcode: pw.Barcode.qrCode(),
            data: item.ordenCodigo,
            width: ladoQr,
            height: ladoQr,
          ),
          pw.SizedBox(width: 3 * _mm),
          pw.Expanded(
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  item.ordenCodigo,
                  maxLines: 1,
                  style: const pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold),
                ),
                pw.SizedBox(height: 2),
                pw.Container(
                  padding: const pw.EdgeInsets.symmetric(horizontal: 3, vertical: 1),
                  decoration: const pw.BoxDecoration(
                    color: PdfColors.black,
                    borderRadius: pw.BorderRadius.all(pw.Radius.circular(2)),
                  ),
                  child: pw.Text(
                    item.codigo,
                    style: const pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold, color: PdfColors.white),
                  ),
                ),
                pw.SizedBox(height: 2),
                pw.Text(
                  item.subtitulo,
                  maxLines: 2,
                  overflow: pw.TextOverflow.clip,
                  style: const pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold),
                ),
                pw.SizedBox(height: 1.5),
                pw.Text(item.clienteNombre, maxLines: 1, style: const pw.TextStyle(fontSize: 7.5)),
                pw.Text(
                  [
                    item.fecha,
                    if (_tieneTexto(item.clienteTelefono)) item.clienteTelefono!.trim(),
                  ].join(' · '),
                  maxLines: 1,
                  style: const pw.TextStyle(fontSize: 7),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── Piezas ──

  static pw.Widget _centrado(String texto, {double tamano = 7.5, bool negrita = false}) {
    return pw.Text(
      texto,
      textAlign: pw.TextAlign.center,
      style: pw.TextStyle(
        fontSize: tamano,
        fontWeight: negrita ? pw.FontWeight.bold : pw.FontWeight.normal,
      ),
    );
  }

  static pw.Widget _titulo(String texto) {
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 2.5),
      child: pw.Text(
        texto,
        style: const pw.TextStyle(fontSize: 7.5, fontWeight: pw.FontWeight.bold, letterSpacing: 1),
      ),
    );
  }

  /// Etiqueta a la izquierda y valor a la derecha. Con [etiquetaFlexible] la
  /// etiqueta puede ocupar varias líneas (servicios y pagos).
  static pw.Widget _fila(String etiqueta, String valor, {bool etiquetaFlexible = false}) {
    final textoEtiqueta = pw.Text(etiqueta, style: const pw.TextStyle(fontSize: 8));
    final textoValor = pw.Text(
      valor,
      textAlign: pw.TextAlign.right,
      style: const pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold),
    );

    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 2),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: etiquetaFlexible
            ? [
                pw.Expanded(child: textoEtiqueta),
                pw.SizedBox(width: 6),
                textoValor,
              ]
            : [
                textoEtiqueta,
                pw.SizedBox(width: 6),
                pw.Expanded(child: textoValor),
              ],
      ),
    );
  }

  static pw.Widget _parrafo(String texto, {double tamano = 8}) {
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 1.5),
      child: pw.Text(texto, style: pw.TextStyle(fontSize: tamano, lineSpacing: 1)),
    );
  }

  /// Línea de guiones entre bloques.
  static pw.Widget _separador() {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 7),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: List<pw.Widget>.generate(
          34,
          (_) => pw.Container(width: 3, height: 0.8, color: PdfColors.black),
        ),
      ),
    );
  }

  // ── Utilidades ──

  static bool _tieneTexto(String? valor) => valor != null && valor.trim().isNotEmpty;

  static String _textoFechaPrometida(OrdenModel orden) {
    if (!_tieneTexto(orden.fechaPrometida)) return 'Por definir';
    return DateFormatter.formatearFechaCorta(orden.fechaPrometida);
  }
}
