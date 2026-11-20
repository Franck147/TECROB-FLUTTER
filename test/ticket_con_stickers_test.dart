import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:tecrobsys/core/services/pdf_invoice_service.dart';
import 'package:tecrobsys/data/models/cliente_model.dart';
import 'package:tecrobsys/data/models/equipo_model.dart';
import 'package:tecrobsys/data/models/orden_model.dart';

OrdenModel _orden({String? accesorios}) => OrdenModel(
      id: 21,
      numeroOrden: 'ORD-0021',
      createdAt: DateTime(2026, 11, 20).toIso8601String(),
      cliente: ClienteModel(id: 1, nombre: 'JUAN', telefono: '987654321'),
      equipo: EquipoModel(id: 1, tipo: 'laptop', marca: 'LENOVO', accesorios: accesorios),
    );

/// Cuántas páginas tiene el PDF: el ticket debe ser una sola tira.
int _paginas(List<int> bytes) =>
    RegExp(r'/Type\s*/Page[^s]').allMatches(latin1.decode(bytes)).length;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('con stickers sale todo en una sola tira, más larga', () async {
    final orden = _orden(accesorios: 'Cargador, Mouse');
    final solo = await PdfInvoiceService.generarTicketBytes(orden);
    final conStickers = await PdfInvoiceService.generarTicketBytes(orden, conStickers: true);

    expect(_paginas(solo), 1);
    expect(_paginas(conStickers), 1, reason: 'ticket y stickers en el mismo trabajo');
    expect(conStickers.length, greaterThan(solo.length));
  });

  test('sin accesorios igual sale el sticker del equipo', () async {
    final orden = _orden();
    final solo = await PdfInvoiceService.generarTicketBytes(orden);
    final conStickers = await PdfInvoiceService.generarTicketBytes(orden, conStickers: true);
    expect(conStickers.length, greaterThan(solo.length));
  });
}
