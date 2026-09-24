import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../data/models/orden_model.dart';
import '../constants/app_constants.dart';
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

  static Future<Uint8List> generarTicketBytes(OrdenModel orden) async {
    final documento = pw.Document(
      title: 'Orden ${StickerLabelService.codigoOrden(orden)}',
      author: AppConstants.empresaRazonSocial,
    );
    final logo = await StickerLabelService.logoImpresion();

    documento.addPage(
      pw.Page(
        pageFormat: formatoTicket,
        build: (_) => _ticket(orden, logo),
      ),
    );

    return documento.save();
  }

  // ── Imprimir y compartir ──

  /// Abre el diálogo de impresión del sistema con el ticket, listo para la
  /// impresora térmica.
  static Future<void> imprimirTicket(OrdenModel orden) async {
    final bytes = await generarTicketBytes(orden);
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
  static Future<void> compartirTicket(OrdenModel orden) async {
    final bytes = await generarTicketBytes(orden);
    await Printing.sharePdf(
      bytes: bytes,
      filename: 'ticket_${StickerLabelService.codigoOrden(orden)}.pdf',
    );
  }

  // ── Ticket ──

  static pw.Widget _ticket(OrdenModel orden, pw.MemoryImage? logo) {
    final cliente = orden.cliente;
    final equipo = orden.equipo;
    final codigo = StickerLabelService.codigoOrden(orden);
    final accesorios = StickerLabelService.accesoriosDe(orden);
    final tecnico = orden.tecnico?.nombreCompleto;

    return pw.Column(
      mainAxisSize: pw.MainAxisSize.min,
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      children: [
        // Encabezado del taller. El logo ya lleva el nombre; sin él, va en texto.
        if (logo != null)
          pw.Center(child: pw.Image(logo, width: 48 * _mm))
        else
          pw.Text(
            'TECROBSYS',
            textAlign: pw.TextAlign.center,
            style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold, letterSpacing: 2),
          ),
        pw.SizedBox(height: 4),
        _centrado(AppConstants.empresaRazonSocial, tamano: 7.5, negrita: true),
        _centrado('RUC: ${AppConstants.empresaRuc}', tamano: 7.5),
        _centrado(AppConstants.empresaSubtitulo, tamano: 7),
        _centrado(AppConstants.empresaDireccion, tamano: 7),
        _centrado('Cel: ${AppConstants.empresaCelular} · ${AppConstants.empresaEmail}', tamano: 7),
        _separador(),

        // Número de orden y QR
        pw.Text(
          'ORDEN DE SERVICIO',
          textAlign: pw.TextAlign.center,
          style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold, letterSpacing: 1.2),
        ),
        pw.SizedBox(height: 2),
        pw.Text(
          codigo,
          textAlign: pw.TextAlign.center,
          style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold),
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
        _fila('Nombre', cliente?.nombreCompleto ?? '—'),
        if (_tieneTexto(cliente?.dni)) _fila('DNI', cliente!.dni!),
        _fila('Celular', _tieneTexto(cliente?.telefono) ? cliente!.telefono! : '—'),
        pw.SizedBox(height: 5),

        // Equipo
        _titulo('EQUIPO'),
        _fila('Tipo', equipo?.tipoFormateado ?? '—'),
        _fila('Marca / modelo', equipo?.nombreCompleto ?? '—'),
        if (_tieneTexto(equipo?.numeroSerie)) _fila('N° de serie', equipo!.numeroSerie!),
        if (_tieneTexto(equipo?.descripcionGeneral)) ...[
          pw.SizedBox(height: 2),
          _parrafo('Estado al recibir: ${equipo!.descripcionGeneral!.trim()}'),
        ],
        pw.SizedBox(height: 5),

        // Falla
        _titulo('FALLA REPORTADA'),
        _parrafo(_tieneTexto(equipo?.desperfecto) ? equipo!.desperfecto!.trim() : '—'),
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
                  ? '${item.cantidad} × ${item.servicio?.nombre ?? 'Servicio'}'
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
            'Pago ${DateFormatter.formatearFechaCorta(pago.createdAt)} · ${pago.metodoFormateado}',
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
              pw.Text('SALDO', style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold)),
              pw.Text(
                CurrencyFormatter.format(orden.saldoPendiente),
                style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold),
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

        // Condiciones. Con guion y no con "•": la Helvetica del PDF no trae
        // ese carácter y lo dibujaba como un cuadro.
        _parrafo('- Garantía de 30 días sobre el trabajo realizado, desde la entrega.', tamano: 6.5),
        _parrafo(
          '- Los equipos no retirados en 60 días desde la fecha prometida se '
          'consideran en abandono.',
          tamano: 6.5,
        ),
        _parrafo('- No nos responsabilizamos por información no respaldada.', tamano: 6.5),

        // Firma
        pw.SizedBox(height: 26),
        pw.Center(
          child: pw.Container(width: 45 * _mm, height: 0.8, color: PdfColors.black),
        ),
        pw.SizedBox(height: 2),
        _centrado('Firma del cliente', tamano: 7),
        pw.SizedBox(height: 10),
        _centrado('Conserve este ticket para retirar su equipo.', tamano: 7.5, negrita: true),
        _centrado('¡Gracias por su confianza!', tamano: 7),
      ],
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
        style: pw.TextStyle(fontSize: 7.5, fontWeight: pw.FontWeight.bold, letterSpacing: 1),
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
      style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold),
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
