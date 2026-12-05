import 'dart:typed_data';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../data/models/ajustes_ticket_model.dart';
import '../../data/models/orden_model.dart';
import '../constants/app_constants.dart';
import '../utils/date_formatter.dart';

/// Un sticker: el del equipo o el de uno de sus accesorios.
class StickerItem {
  /// "EQUIPO" o "ACCESORIO".
  final String titulo;

  /// Lo que describe el sticker: el equipo o el accesorio.
  final String subtitulo;

  /// "EQUIPO" o "ACC-01", el código que evita confundir accesorios.
  final String codigo;

  /// Número de la orden, sin almohadilla. Es también el contenido del QR.
  final String ordenCodigo;
  final String clienteNombre;
  final String? clienteTelefono;
  final String fecha;
  final bool esPrincipal;

  StickerItem({
    required this.titulo,
    required this.subtitulo,
    required this.ordenCodigo,
    required this.clienteNombre,
    this.clienteTelefono,
    required this.fecha,
    this.esPrincipal = false,
    String? codigo,
  }) : codigo = codigo ?? (esPrincipal ? 'EQUIPO' : 'ACC');
}

class StickerLabelService {
  static pw.MemoryImage? _logoImpresion;

  /// Logo en negro para el ticket y los stickers. Se lee una sola vez; si no
  /// se puede cargar devuelve null y el documento pone el nombre en texto,
  /// para que imprimir nunca falle por el logo.
  static Future<pw.MemoryImage?> logoImpresion() async {
    if (_logoImpresion != null) return _logoImpresion;
    try {
      final datos = await rootBundle.load(AppConstants.logoImpresionAsset);
      return _logoImpresion = pw.MemoryImage(datos.buffer.asUint8List());
    } catch (e) {
      debugPrint('No se pudo cargar el logo para imprimir: $e');
      return null;
    }
  }

  /// Código del accesorio según su posición: el primero es ACC-01.
  static String codigoAccesorio(int indice) =>
      'ACC-${(indice + 1).toString().padLeft(2, '0')}';

  /// Número de la orden tal como va impreso y en el QR.
  static String codigoOrden(OrdenModel orden) {
    final numero = orden.numeroOrden?.trim() ?? '';
    return numero.isNotEmpty ? numero : 'ORDEN-${orden.id}';
  }

  /// Los accesorios de la orden en el orden en que se registraron.
  static List<String> accesoriosDe(OrdenModel orden) {
    final texto = orden.equipo?.accesorios?.trim() ?? '';
    if (texto.isEmpty) return const [];
    return texto
        .split(RegExp(r'[,;\n\+]'))
        .map((a) => a.trim())
        .where((a) => a.isNotEmpty)
        .toList();
  }

  /// Desglosa una orden en stickers: uno para el equipo y uno por accesorio.
  static List<StickerItem> generarListaStickers(OrdenModel orden) {
    final List<StickerItem> stickers = [];
    final ordenCodigo = codigoOrden(orden);
    final clienteNombre = orden.clienteNombreCompleto;
    final clienteTelefono = orden.cliente?.telefono;
    final fecha = DateFormatter.formatearFechaCorta(orden.createdAt);

    final equipo = orden.equipo;
    final nombreEquipo = equipo != null ? equipo.nombreCompleto : 'Equipo';
    final serie = equipo?.numeroSerie?.trim() ?? '';

    stickers.add(
      StickerItem(
        titulo: 'EQUIPO',
        codigo: 'EQUIPO',
        subtitulo: serie.isEmpty ? nombreEquipo : '$nombreEquipo · S/N $serie',
        ordenCodigo: ordenCodigo,
        clienteNombre: clienteNombre,
        clienteTelefono: clienteTelefono,
        fecha: fecha,
        esPrincipal: true,
      ),
    );

    final accesorios = accesoriosDe(orden);
    for (var i = 0; i < accesorios.length; i++) {
      stickers.add(
        StickerItem(
          titulo: 'ACCESORIO',
          codigo: codigoAccesorio(i),
          subtitulo: accesorios[i],
          ordenCodigo: ordenCodigo,
          clienteNombre: clienteNombre,
          clienteTelefono: clienteTelefono,
          fecha: fecha,
        ),
      );
    }

    return stickers;
  }

  /// PDF para rollo de stickers térmicos, uno por página. La
  /// medida y el contenido salen de los ajustes del administrador
  /// ([AjustesTicket.vigentes]) salvo que se pasen aquí.
  static Future<Uint8List> generarPdfStickers({
    required List<StickerItem> items,
    double? anchoMm,
    double? altoMm,
    bool? compacto,
  }) async {
    final ajustes = AjustesTicket.vigentes.value;
    final ancho = anchoMm ?? ajustes.medidaSticker.$1;
    final alto = altoMm ?? ajustes.medidaSticker.$2;
    final pdf = pw.Document();
    final formatoPagina = formatoSticker(ancho, alto);

    if (compacto ?? ajustes.stickerCompacto) {
      for (final item in items) {
        pdf.addPage(pw.Page(
          pageFormat: formatoPagina,
          build: (_) => _stickerCompacto(item, ancho, alto),
        ));
      }
      return pdf.save();
    }

    final logo = await logoImpresion();
    final ladoQr = (alto - 7) * PdfPageFormat.mm;

    for (final item in items) {
      pdf.addPage(
        pw.Page(
          pageFormat: formatoPagina,
          build: (pw.Context context) {
            return pw.Container(
              padding: const pw.EdgeInsets.all(2),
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
                  pw.SizedBox(width: 2 * PdfPageFormat.mm),
                  pw.Expanded(
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      mainAxisAlignment: pw.MainAxisAlignment.center,
                      children: [
                        // Alto justo: con la descripción en dos líneas y el
                        // correo, la columna ocupa casi todo el sticker, y lo
                        // que no cabe el PDF lo descarta sin avisar. Si se
                        // agrandan tamaños, revisar un sticker con descripción
                        // de dos líneas.
                        if (logo != null) ...[
                          pw.Image(logo, height: 4.5 * PdfPageFormat.mm),
                          pw.SizedBox(height: 1),
                        ],
                        // El código de la orden va solo en su línea: al lado de
                        // la etiqueta no cabe en los ~19 mm de la columna y se
                        // cortaba ("ORD-0").
                        pw.Text(
                          item.ordenCodigo,
                          maxLines: 1,
                          style: const pw.TextStyle(
                            fontSize: 8.5,
                            fontWeight: pw.FontWeight.bold,
                          ),
                        ),
                        pw.SizedBox(height: 1),
                        pw.Container(
                          padding: const pw.EdgeInsets.symmetric(horizontal: 2, vertical: 0.5),
                          decoration: const pw.BoxDecoration(
                            color: PdfColors.black,
                            borderRadius: pw.BorderRadius.all(pw.Radius.circular(2)),
                          ),
                          child: pw.Text(
                            item.codigo,
                            style: const pw.TextStyle(
                              fontSize: 5.5,
                              fontWeight: pw.FontWeight.bold,
                              color: PdfColors.white,
                            ),
                          ),
                        ),
                        pw.SizedBox(height: 1),
                        pw.Text(
                          item.subtitulo,
                          maxLines: 2,
                          overflow: pw.TextOverflow.clip,
                          style: const pw.TextStyle(
                            fontSize: 6.5,
                            fontWeight: pw.FontWeight.bold,
                          ),
                        ),
                        pw.SizedBox(height: 1),
                        pw.Text(
                          item.clienteNombre,
                          maxLines: 1,
                          overflow: pw.TextOverflow.clip,
                          style: const pw.TextStyle(fontSize: 5.5),
                        ),
                        pw.Text(
                          // Con el logo arriba, el nombre en texto sobra.
                          logo != null ? item.fecha : 'TECROBSYS · ${item.fecha}',
                          maxLines: 1,
                          style: const pw.TextStyle(fontSize: 5),
                        ),
                        // A 4.5 pt el correo cabe justo en la columna.
                        pw.Text(
                          AppConstants.empresaEmail,
                          maxLines: 1,
                          style: const pw.TextStyle(fontSize: 4.5),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      );
    }

    return pdf.save();
  }

  /// Abre el diálogo de impresión del sistema, donde se elige la impresora
  /// térmica o Bluetooth.
  static Future<void> imprimirStickers({
    required List<StickerItem> items,
    String tituloTrabajo = 'Stickers de Orden',
  }) async {
    final (ancho, alto) = AjustesTicket.vigentes.value.medidaSticker;
    final pdfBytes = await generarPdfStickers(items: items);
    await Printing.layoutPdf(
      onLayout: (PdfPageFormat format) async => pdfBytes,
      name: tituloTrabajo,
      format: formatoSticker(ancho, alto),
    );
  }

  /// Página del tamaño de la etiqueta, con 2 mm de margen.
  static PdfPageFormat formatoSticker(double anchoMm, double altoMm) => PdfPageFormat(
        anchoMm * PdfPageFormat.mm,
        altoMm * PdfPageFormat.mm,
        marginLeft: 2 * PdfPageFormat.mm,
        marginRight: 2 * PdfPageFormat.mm,
        marginTop: 2 * PdfPageFormat.mm,
        marginBottom: 2 * PdfPageFormat.mm,
      );

  /// Sticker compacto: sólo el QR, el número de orden y el código. El QR
  /// ocupa el alto de la etiqueta y el texto se achica para caber al lado,
  /// así sirve igual en una etiqueta de 50 × 30 que en una de 30 × 20 mm.
  static pw.Widget _stickerCompacto(StickerItem item, double anchoMm, double altoMm) {
    const mm = PdfPageFormat.mm;
    // Alto útil: la etiqueta menos los márgenes y el borde con su relleno.
    final ladoQr = (altoMm - 4 - 2) * mm;
    return pw.Container(
      padding: const pw.EdgeInsets.all(2),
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
          pw.SizedBox(width: 1.5 * mm),
          pw.Expanded(
            child: pw.Column(
              mainAxisAlignment: pw.MainAxisAlignment.center,
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.FittedBox(
                  fit: pw.BoxFit.scaleDown,
                  alignment: pw.Alignment.centerLeft,
                  child: pw.Text(
                    item.ordenCodigo,
                    style: const pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold),
                  ),
                ),
                pw.SizedBox(height: 1.5),
                pw.FittedBox(
                  fit: pw.BoxFit.scaleDown,
                  alignment: pw.Alignment.centerLeft,
                  child: pw.Container(
                    padding: const pw.EdgeInsets.symmetric(horizontal: 2, vertical: 0.5),
                    decoration: const pw.BoxDecoration(
                      color: PdfColors.black,
                      borderRadius: pw.BorderRadius.all(pw.Radius.circular(2)),
                    ),
                    child: pw.Text(
                      item.codigo,
                      style: const pw.TextStyle(
                        fontSize: 6.5,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.white,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
