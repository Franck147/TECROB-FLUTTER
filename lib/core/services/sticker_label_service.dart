import 'dart:typed_data';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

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

  /// PDF para rollo de stickers térmicos, uno por página. El formato por
  /// defecto es el de 50 × 30 mm.
  static Future<Uint8List> generarPdfStickers({
    required List<StickerItem> items,
    double anchoMm = 50.0,
    double altoMm = 30.0,
  }) async {
    final pdf = pw.Document();
    final logo = await logoImpresion();

    final formatoPagina = PdfPageFormat(
      anchoMm * PdfPageFormat.mm,
      altoMm * PdfPageFormat.mm,
      marginLeft: 2 * PdfPageFormat.mm,
      marginRight: 2 * PdfPageFormat.mm,
      marginTop: 2 * PdfPageFormat.mm,
      marginBottom: 2 * PdfPageFormat.mm,
    );
    final ladoQr = (altoMm - 7) * PdfPageFormat.mm;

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
                          style: pw.TextStyle(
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
                            style: pw.TextStyle(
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
                          style: pw.TextStyle(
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
    final pdfBytes = await generarPdfStickers(items: items);
    await Printing.layoutPdf(
      onLayout: (PdfPageFormat format) async => pdfBytes,
      name: tituloTrabajo,
    );
  }
}
