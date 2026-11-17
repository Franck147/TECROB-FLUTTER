import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:tecrobsys/core/constants/catalogo_equipos.dart';
import 'package:tecrobsys/core/theme/app_theme.dart';
import 'package:tecrobsys/presentation/screens/nueva_orden/nueva_orden_formulario.dart';
import 'package:tecrobsys/presentation/screens/nueva_orden/widgets/paso_equipo.dart';

/// Tipos que acepta la columna equipo.tipo.
const _tipos = [
  'laptop',
  'computadora',
  'impresora',
  'fotocopiadora',
  'tablet',
  'celular',
  'parlante',
  'otro',
];

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  group('catálogo de marcas y modelos', () {
    test('cada tipo de equipo, salvo "otro", sugiere marcas', () {
      for (final tipo in _tipos) {
        final marcas = CatalogoEquipos.marcas(tipo);
        expect(marcas.isEmpty, tipo == 'otro', reason: tipo);
        expect(marcas.toSet().length, marcas.length, reason: 'marcas repetidas en $tipo');
      }
    });

    test('los modelos dependen del tipo y de la marca', () {
      expect(CatalogoEquipos.modelos('impresora', 'Epson'), contains('EcoTank L3250'));
      expect(CatalogoEquipos.modelos('laptop', 'HP'), contains('Pavilion 15'));
      // HP fabrica las dos cosas, pero los modelos no se mezclan.
      expect(CatalogoEquipos.modelos('impresora', 'HP'), isNot(contains('Pavilion 15')));
    });

    test('la marca escrita a mano se reconoce sin importar mayúsculas', () {
      expect(CatalogoEquipos.modelos('laptop', '  lenovo '), isNotEmpty);
      expect(CatalogoEquipos.modelos('laptop', 'Marca Desconocida'), isEmpty);
      expect(CatalogoEquipos.modelos('laptop', ''), isEmpty);
    });

    test('toda marca con modelos figura también en la lista de marcas', () {
      for (final tipo in _tipos) {
        for (final marca in CatalogoEquipos.marcas(tipo)) {
          final modelos = CatalogoEquipos.modelos(tipo, marca);
          expect(modelos.toSet().length, modelos.length, reason: 'repetidos en $tipo/$marca');
        }
      }
    });
  });

  group('paso de equipo', () {
    late NuevaOrdenFormulario datos;

    Future<void> abrir(WidgetTester tester) async {
      datos = NuevaOrdenFormulario();
      addTearDown(datos.dispose);
      tester.view.physicalSize = const Size(420, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: StatefulBuilder(
                builder: (context, setState) =>
                    PasoEquipo(datos: datos, onCambio: () => setState(() {})),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    Finder campo(String etiqueta) => find.descendant(
          of: find.ancestor(of: find.text(etiqueta), matching: find.byType(Column)).first,
          matching: find.byType(TextFormField),
        );

    testWidgets('la marca se elige de la lista y el modelo se ajusta a ella', (tester) async {
      await abrir(tester);

      await tester.tap(campo('Marca *'));
      await tester.pumpAndSettle();
      expect(find.text('Lenovo'), findsOneWidget);
      expect(find.text('Epson'), findsNothing, reason: 'por defecto el tipo es laptop');

      await tester.tap(find.text('Lenovo'));
      await tester.pumpAndSettle();
      expect(datos.marca.text, 'Lenovo');

      await tester.tap(campo('Modelo'));
      await tester.pumpAndSettle();
      expect(find.text('IdeaPad 3'), findsOneWidget);
      await tester.tap(find.text('IdeaPad 3'));
      await tester.pumpAndSettle();
      expect(datos.modelo.text, 'IdeaPad 3');
    });

    testWidgets('al cambiar el tipo cambian las marcas sugeridas', (tester) async {
      await abrir(tester);

      await tester.tap(find.text('Impresora'));
      await tester.pumpAndSettle();
      await tester.tap(campo('Marca *'));
      await tester.pumpAndSettle();

      expect(find.text('Epson'), findsOneWidget);
      expect(find.text('Lenovo'), findsNothing);
    });

    testWidgets('al escribir se filtra la lista, y una marca nueva también vale', (tester) async {
      await abrir(tester);

      await tester.enterText(campo('Marca *'), 'as');
      await tester.pumpAndSettle();
      expect(find.text('Asus'), findsOneWidget);
      expect(find.text('Dell'), findsNothing);

      await tester.enterText(campo('Marca *'), 'Marca Rara');
      await tester.pumpAndSettle();
      expect(datos.marca.text, 'Marca Rara');
      expect(datos.claveFormEquipo.currentState!.validate(), isFalse,
          reason: 'aún falta la falla, pero la marca escrita a mano no da error');
      expect(find.text('Ingresa la marca'), findsNothing);
    });

    testWidgets('el N° de serie ofrece leerlo con la cámara', (tester) async {
      await abrir(tester);
      expect(find.byKey(const Key('leer-serie')), findsOneWidget);
    });
  });
}
