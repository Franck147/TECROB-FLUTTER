import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:tecrobsys/core/constants/especificaciones_pc.dart';
import 'package:tecrobsys/core/theme/app_theme.dart';
import 'package:tecrobsys/presentation/screens/nueva_orden/nueva_orden_formulario.dart';
import 'package:tecrobsys/presentation/screens/nueva_orden/widgets/paso_equipo.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  group('selects del paso de equipo', () {
    late NuevaOrdenFormulario datos;

    Future<void> abrir(WidgetTester tester, {double ancho = 420}) async {
      datos = NuevaOrdenFormulario();
      addTearDown(datos.dispose);
      tester.view.physicalSize = Size(ancho, 1800);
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

    Future<void> elegir(WidgetTester tester, Key keyCampo, String opcion) async {
      final campo = find.byKey(keyCampo);
      await tester.ensureVisible(campo);
      await tester.tap(campo);
      await tester.pumpAndSettle();
      // Escribir un prefijo filtra la lista para que opciones más abajo
      // queden visibles de inmediato y se pruebe también el filtrado.
      final filtro = opcion.length > 3 ? opcion.substring(0, 3) : opcion;
      await tester.enterText(campo, filtro);
      await tester.pumpAndSettle();
      final item = find.text(opcion).last;
      await tester.ensureVisible(item);
      await tester.tap(item);
      await tester.pumpAndSettle();
    }

    testWidgets('en una laptop se eligen procesador, RAM y dos discos', (tester) async {
      await abrir(tester);
      expect(find.text('Especificaciones'), findsOneWidget);

      await elegir(tester, const Key('spec-procesador'), 'AMD Ryzen');
      await elegir(tester, const Key('spec-gama'), 'Ryzen 5');
      await elegir(tester, const Key('spec-ram-capacidad'), '16 GB');
      await elegir(tester, const Key('spec-ram-tipo'), 'DDR5');
      await elegir(tester, const Key('spec-almacenamiento-tipo-0'), 'SSD M.2');
      await elegir(tester, const Key('spec-almacenamiento-cap-0'), '512 GB');

      await tester.tap(find.byKey(const Key('agregar-almacenamiento')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('agregar-almacenamiento')), findsNothing);
      await elegir(tester, const Key('spec-almacenamiento-tipo-1'), 'HDD');

      expect(
        datos.especificacionesParaGuardar,
        'Procesador: AMD Ryzen 5\n'
        'RAM: 16 GB DDR5\n'
        'Almacenamiento 1: SSD M.2 512 GB\n'
        'Almacenamiento 2: HDD',
      );
    });

    testWidgets('en especificaciones se puede escribir a mano si no está en la lista',
        (tester) async {
      await abrir(tester);

      await tester.enterText(find.byKey(const Key('spec-procesador')), 'Apple');
      await tester.enterText(find.byKey(const Key('spec-gama')), 'M2 Pro');
      await tester.enterText(find.byKey(const Key('spec-ram-capacidad')), '20 GB');
      await tester.enterText(find.byKey(const Key('spec-ram-tipo')), 'LPDDR5X');
      await tester.enterText(find.byKey(const Key('spec-almacenamiento-tipo-0')), 'NVMe Gen4');
      await tester.enterText(find.byKey(const Key('spec-almacenamiento-cap-0')), '750 GB');
      await tester.pumpAndSettle();

      expect(
        datos.especificacionesParaGuardar,
        'Procesador: Apple M2 Pro\n'
        'RAM: 20 GB LPDDR5X\n'
        'Almacenamiento: NVMe Gen4 750 GB',
      );
    });

    testWidgets('la placa madre se elige por marca y se completa el modelo', (tester) async {
      await abrir(tester);
      await elegir(tester, const Key('spec-placa-madre'), 'Gigabyte');
      expect(datos.especificacionesParaGuardar, 'Placa madre: Gigabyte');

      await tester.enterText(find.byKey(const Key('spec-placa-madre')), 'Gigabyte B450M DS3H');
      await tester.pumpAndSettle();
      expect(datos.especificacionesParaGuardar, 'Placa madre: Gigabyte B450M DS3H');
    });

    testWidgets('en una impresora no aparecen', (tester) async {
      await abrir(tester);
      await tester.tap(find.text('Impresora'));
      await tester.pumpAndSettle();
      expect(find.text('Especificaciones'), findsNothing);
    });

    testWidgets('caben en un celular angosto', (tester) async {
      await abrir(tester, ancho: 340);
      await tester.tap(find.byKey(const Key('agregar-almacenamiento')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });

  test('arma el texto con procesador, RAM y dos discos', () {
    final specs = EspecificacionesPc()
      ..familiaProcesador = 'Intel'
      ..gamaProcesador = 'Core i5'
      ..capacidadRam = '8 GB'
      ..tipoRam = 'DDR4';
    specs.almacenamientos.first
      ..tipo = 'SSD M.2'
      ..capacidad = '512 GB';
    specs.agregarAlmacenamiento();
    specs.almacenamientos.last
      ..tipo = 'HDD'
      ..capacidad = '1 TB';

    expect(
      specs.textoParaGuardar,
      'Procesador: Intel Core i5\n'
      'RAM: 8 GB DDR4\n'
      'Almacenamiento 1: SSD M.2 512 GB\n'
      'Almacenamiento 2: HDD 1 TB',
    );
  });

  test('la placa madre va después del procesador y se borra al limpiar', () {
    final specs = EspecificacionesPc()
      ..familiaProcesador = 'Intel'
      ..gamaProcesador = 'Core i5'
      ..placaMadre = '  ASUS PRIME H510M-E '
      ..capacidadRam = '8 GB';
    expect(
      specs.textoParaGuardar,
      'Procesador: Intel Core i5\n'
      'Placa madre: ASUS PRIME H510M-E\n'
      'RAM: 8 GB',
    );
    specs.limpiar();
    expect(specs.placaMadre, isNull);
    expect(specs.textoParaGuardar, isNull);
  });

  test('Ryzen y serie A se guardan como AMD', () {
    final ryzen = EspecificacionesPc()
      ..familiaProcesador = 'AMD Ryzen'
      ..gamaProcesador = 'Ryzen 7';
    final serieA = EspecificacionesPc()
      ..familiaProcesador = 'AMD serie A'
      ..gamaProcesador = 'A8';

    expect(ryzen.procesador, 'AMD Ryzen 7');
    expect(serieA.procesador, 'AMD A8');
  });

  test('cambiar de familia borra la gama elegida', () {
    final specs = EspecificacionesPc()
      ..familiaProcesador = 'Intel'
      ..gamaProcesador = 'Core i7';
    specs.cambiarFamilia('AMD Ryzen');
    expect(specs.gamaProcesador, isNull);
  });

  test('no se agregan más de dos discos ni se quita el primero', () {
    final specs = EspecificacionesPc()
      ..agregarAlmacenamiento()
      ..agregarAlmacenamiento();
    expect(specs.almacenamientos.length, 2);
    expect(specs.puedeAgregarAlmacenamiento, isFalse);

    specs
      ..quitarAlmacenamiento(1)
      ..quitarAlmacenamiento(0);
    expect(specs.almacenamientos.length, 1);
  });

  test('sin nada elegido no se guarda nada', () {
    expect(EspecificacionesPc().textoParaGuardar, isNull);
  });

  test('las capacidades de disco van de 120 GB a 4 TB', () {
    expect(EspecificacionesPc.capacidadesAlmacenamiento.first, '120 GB');
    expect(EspecificacionesPc.capacidadesAlmacenamiento.last, '4 TB');
  });

  test('el texto guardado se vuelve a leer para el ticket', () {
    expect(
      EspecificacionesPc.leer('Procesador: AMD Ryzen 5\nRAM: 16 GB DDR5'),
      [('Procesador', 'AMD Ryzen 5'), ('RAM', '16 GB DDR5')],
    );
    expect(EspecificacionesPc.leer(null), isEmpty);
  });

  test('sólo se envían en PC y laptop', () {
    final datos = NuevaOrdenFormulario();
    datos.especificaciones
      ..capacidadRam = '8 GB'
      ..tipoRam = 'DDR4';

    datos.tipoEquipo = 'laptop';
    expect(datos.especificacionesParaGuardar, 'RAM: 8 GB DDR4');
    datos.tipoEquipo = 'computadora';
    expect(datos.especificacionesParaGuardar, 'RAM: 8 GB DDR4');
    datos.tipoEquipo = 'impresora';
    expect(datos.especificacionesParaGuardar, isNull);

    datos.limpiar();
    expect(datos.especificaciones.textoParaGuardar, isNull);
    datos.dispose();
  });
}
