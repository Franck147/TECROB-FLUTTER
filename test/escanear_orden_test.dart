import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:tecrobsys/core/services/sticker_label_service.dart';
import 'package:tecrobsys/core/utils/codigo_orden_qr.dart';
import 'package:tecrobsys/data/models/orden_model.dart';
import 'package:tecrobsys/data/repositories/orden_repository.dart';
import 'package:tecrobsys/presentation/providers/repositorios_providers.dart';
import 'package:tecrobsys/presentation/widgets/escanear_orden.dart';

OrdenModel _orden(int id, {String? numero}) => OrdenModel(id: id, numeroOrden: numero);

/// Base de mentira: sólo responde las búsquedas que hace el escáner cuando
/// la orden no está entre las cargadas.
class _OrdenesFalsas extends OrdenRepository {
  final List<OrdenModel> enLaBase;
  final List<String> consultas = [];

  _OrdenesFalsas(super.supabase, this.enLaBase);

  @override
  Future<List<OrdenModel>> listarOrdenes({String? estado, int? limit}) async => const [];

  @override
  Future<OrdenModel?> obtenerOrdenPorNumero(String numeroOrden) async {
    consultas.add(numeroOrden);
    return enLaBase.where((o) => o.numeroOrden == numeroOrden).firstOrNull;
  }

  @override
  Future<OrdenModel?> obtenerOrdenPorId(int id) async {
    consultas.add('id:$id');
    return enLaBase.where((o) => o.id == id).firstOrNull;
  }
}

void main() {
  group('lectura del QR', () {
    test('entiende el número de orden como va en el sticker', () {
      final codigo = CodigoOrdenQr.interpretar('ORD-0021')!;
      expect(codigo.numero, 21);
      expect(codigo.numeroOrdenBuscado, 'ORD-0021');
      expect(codigo.coincide(_orden(5, numero: 'ORD-0021')), isTrue);
      expect(codigo.coincide(_orden(21, numero: 'ORD-0012')), isFalse);
    });

    test('tolera minúsculas, espacios, almohadilla y texto alrededor', () {
      for (final leido in [' ord-0021 ', '#ORD-0021', 'ORD0021', 'https://taller.pe/o/ORD-0021', '21']) {
        expect(CodigoOrdenQr.interpretar(leido)?.numero, 21, reason: leido);
      }
    });

    test('"ORDEN-<id>" busca por id', () {
      final codigo = CodigoOrdenQr.interpretar('ORDEN-57')!;
      expect(codigo.id, 57);
      expect(codigo.numero, isNull);
      expect(codigo.coincide(_orden(57)), isTrue);
    });

    test('lo que no es de una orden se rechaza', () {
      for (final leido in ['', '   ', 'ACC-01', 'HOLA', '5CD1234XYZ', null]) {
        expect(CodigoOrdenQr.interpretar(leido), isNull, reason: '$leido');
      }
    });

    test('lee lo mismo que imprimen los stickers', () {
      final conNumero = _orden(3, numero: 'ORD-0003');
      final sinNumero = _orden(44);
      for (final o in [conNumero, sinNumero]) {
        final impreso = StickerLabelService.codigoOrden(o);
        expect(CodigoOrdenQr.interpretar(impreso)!.coincide(o), isTrue, reason: impreso);
      }
    });
  });

  group('escanear y abrir', () {
    late SupabaseClient supabase;
    setUpAll(() => supabase = SupabaseClient('https://ficticio.supabase.co', 'clave'));

    Future<(OrdenModel?, _OrdenesFalsas)> escanear(
      WidgetTester tester,
      String? leido, {
      List<OrdenModel> enLaBase = const [],
    }) async {
      final repo = _OrdenesFalsas(supabase, enLaBase);
      OrdenModel? resultado;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [ordenRepositoryProvider.overrideWithValue(repo)],
          child: MaterialApp(
            home: Scaffold(
              body: Consumer(
                builder: (context, ref, _) => ElevatedButton(
                  onPressed: () async {
                    resultado = await escanearOrden(context, ref, leer: (_) async => leido);
                  },
                  child: const Text('escanear'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('escanear'));
      await tester.pumpAndSettle();
      return (resultado, repo);
    }

    testWidgets('el QR de un sticker trae su orden', (tester) async {
      final (orden, repo) = await escanear(
        tester,
        'ORD-0007',
        enLaBase: [_orden(7, numero: 'ORD-0007'), _orden(8, numero: 'ORD-0008')],
      );
      expect(orden?.id, 7);
      expect(repo.consultas, ['ORD-0007']);
    });

    testWidgets('un código ajeno avisa y no abre nada', (tester) async {
      final (orden, repo) = await escanear(tester, '5CD1234XYZ');
      expect(orden, isNull);
      expect(repo.consultas, isEmpty);
      expect(find.text('Ese código no es de una orden: 5CD1234XYZ'), findsOneWidget);
    });

    testWidgets('una orden que no existe avisa', (tester) async {
      final (orden, _) = await escanear(tester, 'ORD-0999');
      expect(orden, isNull);
      expect(find.text('No se encontró la orden ORD-0999'), findsOneWidget);
    });

    testWidgets('cerrar la cámara sin leer no hace nada', (tester) async {
      final (orden, repo) = await escanear(tester, null);
      expect(orden, isNull);
      expect(repo.consultas, isEmpty);
    });
  });
}
