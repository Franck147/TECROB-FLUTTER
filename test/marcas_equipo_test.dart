import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:tecrobsys/core/constants/catalogo_equipos.dart';
import 'package:tecrobsys/core/theme/app_theme.dart';
import 'package:tecrobsys/core/utils/uppercase_formatter.dart';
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

    test('cada tipo de equipo tiene fallas comunes y la impresora incluye cabezal', () {
      for (final tipo in _tipos) {
        final fallas = CatalogoEquipos.fallasComunes(tipo);
        expect(fallas, isNotEmpty, reason: tipo);
      }
      expect(
        CatalogoEquipos.fallasComunes('impresora').any((f) => f.toLowerCase().contains('cabezal')),
        isTrue,
      );
    });

    test('los servicios del catálogo se filtran según el tipo de equipo', () {
      expect(
        CatalogoEquipos.servicioAplicaA(
          nombre: 'Limpieza de cabezales',
          categoria: 'mantenimiento',
          tipoEquipo: 'impresora',
        ),
        isTrue,
      );
      expect(
        CatalogoEquipos.servicioAplicaA(
          nombre: 'Limpieza de cabezales',
          categoria: 'mantenimiento',
          tipoEquipo: 'laptop',
        ),
        isFalse,
      );
      expect(
        CatalogoEquipos.servicioAplicaA(
          nombre: 'Cambio de teclado',
          categoria: 'repuesto',
          tipoEquipo: 'laptop',
        ),
        isTrue,
      );
      expect(
        CatalogoEquipos.servicioAplicaA(
          nombre: 'Cambio de teclado',
          categoria: 'repuesto',
          tipoEquipo: 'impresora',
        ),
        isFalse,
      );
      // Servicios universales aplican a cualquier equipo.
      expect(
        CatalogoEquipos.servicioAplicaA(
          nombre: 'Diagnóstico general',
          categoria: 'diagnostico',
          tipoEquipo: 'impresora',
        ),
        isTrue,
      );
      // Si tiene tipo_equipo explícito en la base, se respeta.
      expect(
        CatalogoEquipos.servicioAplicaA(
          nombre: 'Servicio especial',
          categoria: 'otro',
          tipoEquipoServicio: 'parlante',
          tipoEquipo: 'laptop',
        ),
        isFalse,
      );
      expect(
        CatalogoEquipos.servicioAplicaA(
          nombre: 'Servicio especial',
          categoria: 'otro',
          tipoEquipoServicio: 'parlante',
          tipoEquipo: 'parlante',
        ),
        isTrue,
      );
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

    testWidgets('la marca se elige de la lista y el modelo se ajusta a ella en mayúsculas', (tester) async {
      await abrir(tester);

      await tester.tap(campo('Marca *'));
      await tester.pumpAndSettle();
      expect(find.text('LENOVO'), findsOneWidget);
      expect(find.text('EPSON'), findsNothing, reason: 'por defecto el tipo es laptop');

      await tester.tap(find.text('LENOVO'));
      await tester.pumpAndSettle();
      expect(datos.marca.text, 'LENOVO');

      await tester.tap(campo('Modelo'));
      await tester.pumpAndSettle();
      expect(find.text('IDEAPAD 3'), findsOneWidget);
      await tester.tap(find.text('IDEAPAD 3'));
      await tester.pumpAndSettle();
      expect(datos.modelo.text, 'IDEAPAD 3');
    });

    testWidgets('al cambiar el tipo cambian las marcas sugeridas', (tester) async {
      await abrir(tester);

      await tester.tap(find.text('Impresora'));
      await tester.pumpAndSettle();
      await tester.tap(campo('Marca *'));
      await tester.pumpAndSettle();

      expect(find.text('EPSON'), findsOneWidget);
      expect(find.text('LENOVO'), findsNothing);
    });

    testWidgets('al escribir se filtra la lista y se digita en mayúsculas', (tester) async {
      await abrir(tester);

      await tester.enterText(campo('Marca *'), 'as');
      await tester.pumpAndSettle();
      expect(find.text('ASUS'), findsOneWidget);
      expect(find.text('DELL'), findsNothing);

      await tester.enterText(campo('Marca *'), 'Marca Rara');
      await tester.pumpAndSettle();
      expect(datos.marca.text, 'MARCA RARA');
      expect(datos.claveFormEquipo.currentState!.validate(), isFalse,
          reason: 'aún falta la falla, pero la marca escrita a mano no da error');
      expect(find.text('Ingresa la marca'), findsNothing);
    });

    testWidgets('la falla reportada y el número de serie se digitan en mayúsculas', (tester) async {
      await abrir(tester);

      await tester.enterText(campo('N° de serie'), 'sn12345abc');
      await tester.pumpAndSettle();
      expect(datos.serie.text, 'SN12345ABC');

      await tester.enterText(campo('Falla reportada por el cliente *'), 'no da video se apaga');
      await tester.pumpAndSettle();
      expect(datos.desperfecto.text, 'NO DA VIDEO SE APAGA');
    });

    testWidgets('observaciones y PIN se digitan en mayúsculas', (tester) async {
      await abrir(tester);

      final plegable = find.text('PIN y observaciones');
      await tester.ensureVisible(plegable);
      await tester.tap(plegable);
      await tester.pumpAndSettle();

      final campoPin = campo('PIN o contraseña del equipo');
      await tester.ensureVisible(campoPin);
      await tester.enterText(campoPin, 'admin123');
      await tester.pumpAndSettle();
      expect(datos.contrasena.text, 'ADMIN123');

      final campoObs = campo('Observaciones de recepción');
      await tester.ensureVisible(campoObs);
      await tester.enterText(campoObs, 'pantalla con rayones');
      await tester.pumpAndSettle();
      expect(datos.descripcion.text, 'PANTALLA CON RAYONES');
    });

    testWidgets('el N° de serie ofrece leerlo con la cámara', (tester) async {
      await abrir(tester);
      expect(find.byKey(const Key('leer-serie')), findsOneWidget);
    });

    testWidgets('las fallas comunes cambian con el tipo y se agregan al tocar el chip',
        (tester) async {
      await abrir(tester);

      await tester.tap(find.text('Impresora'));
      await tester.pumpAndSettle();

      final chipCabezal = find.text('Cabezal tapado o dañado');
      expect(chipCabezal, findsOneWidget);
      await tester.ensureVisible(chipCabezal);
      await tester.tap(chipCabezal);
      await tester.pumpAndSettle();

      expect(datos.desperfecto.text, 'CABEZAL TAPADO O DAÑADO');

      // Volver a tocarlo lo retira.
      await tester.tap(chipCabezal);
      await tester.pumpAndSettle();
      expect(datos.desperfecto.text, isEmpty);
    });

    testWidgets('al cambiar de tipo se limpian los campos y se actualizan las sugerencias',
        (tester) async {
      await abrir(tester);

      // Elige Parlante, selecciona SONY y escribe una falla.
      await tester.tap(find.text('Parlante'));
      await tester.pumpAndSettle();

      await tester.tap(campo('Marca *'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('SONY').last);
      await tester.pumpAndSettle();
      expect(datos.marca.text, 'SONY');

      await tester.enterText(campo('Falla reportada por el cliente *'), 'no carga');
      await tester.pumpAndSettle();

      // Cambia a Laptop: los campos anteriores deben limpiarse y mostrar marcas de laptop.
      await tester.tap(find.text('Laptop'));
      await tester.pumpAndSettle();

      expect(datos.marca.text, isEmpty);
      expect(datos.modelo.text, isEmpty);
      expect(datos.desperfecto.text, isEmpty);

      await tester.tap(campo('Marca *'));
      await tester.pumpAndSettle();
      expect(find.text('LENOVO'), findsOneWidget);
      expect(find.text('HP'), findsOneWidget);
      expect(find.text('JBL'), findsNothing);
      expect(find.text('BOSE'), findsNothing);
    });

    testWidgets(
        'si Marca tenía foco y lista abierta al cambiar de tipo, se limpia y cierra la lista anterior',
        (tester) async {
      await abrir(tester);

      await tester.tap(find.text('Parlante'));
      await tester.pumpAndSettle();

      // Deja el foco activo en Marca con texto escrito y sugerencias abiertas.
      await tester.tap(campo('Marca *'));
      await tester.pumpAndSettle();
      await tester.enterText(campo('Marca *'), 'SONY');
      await tester.pumpAndSettle();
      expect(find.text('JBL'), findsOneWidget);
      expect(find.text('BOSE'), findsOneWidget);

      // Sin desenfocar manualmente, cambia a Laptop.
      await tester.tap(find.text('Laptop'));
      await tester.pumpAndSettle();

      expect(datos.marca.text, isEmpty);
      expect(find.text('SONY'), findsNothing);
      expect(find.text('JBL'), findsNothing);
      expect(find.text('BOSE'), findsNothing);

      await tester.tap(campo('Marca *'));
      await tester.pumpAndSettle();
      expect(find.text('LENOVO'), findsOneWidget);
    });
  });

  group('UpperCaseTextFormatter', () {
    test('convierte minúsculas y tildes a mayúsculas manteniendo el cursor', () {
      const formatter = UpperCaseTextFormatter();
      const anterior = TextEditingValue.empty;
      const nuevo = TextEditingValue(
        text: 'pantalla rota en la esquina',
        selection: TextSelection.collapsed(offset: 27),
      );

      final resultado = formatter.formatEditUpdate(anterior, nuevo);
      expect(resultado.text, 'PANTALLA ROTA EN LA ESQUINA');
      expect(resultado.selection.baseOffset, 27);
    });
  });
}
