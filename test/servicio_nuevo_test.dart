import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:tecrobsys/core/constants/catalogo_equipos.dart';
import 'package:tecrobsys/data/models/cliente_model.dart';
import 'package:tecrobsys/data/models/servicio_catalogo_model.dart';
import 'package:tecrobsys/data/repositories/cliente_repository.dart';
import 'package:tecrobsys/data/repositories/servicio_repository.dart';
import 'package:tecrobsys/presentation/providers/app_providers.dart';
import 'package:tecrobsys/presentation/screens/nueva_orden/nueva_orden_screen.dart';
import 'package:tecrobsys/presentation/widgets/campo_sugerencias.dart';
import 'package:tecrobsys/presentation/widgets/create_service_dialog.dart';
import 'package:tecrobsys/presentation/widgets/custom_text_field.dart';

/// Catálogo en memoria. Con [falla] el alta se rechaza como lo haría la base.
class _CatalogoEnMemoria extends ServicioRepository {
  final List<ServicioCatalogoModel> servicios = [];
  final List<Map<String, dynamic>> altas = [];
  bool falla = false;

  _CatalogoEnMemoria(super.supabase);

  @override
  Future<List<ServicioCatalogoModel>> listarServicios({bool soloActivos = true}) async =>
      List.of(servicios);

  @override
  Future<ServicioCatalogoModel> crearServicio(Map<String, dynamic> datos) async {
    if (falla) throw Exception('sin conexión');
    altas.add(Map.of(datos));
    final creado = ServicioCatalogoModel.fromJson({...datos, 'id': servicios.length + 1});
    servicios.add(creado);
    return creado;
  }
}

class _SinClientes extends ClienteRepository {
  _SinClientes(super.supabase);

  @override
  Future<ClienteModel?> buscarClientePorDni(String dni) async => null;

  @override
  Future<List<ClienteModel>> listarClientes() async => const [];
}

/// El campo de texto de un CustomTextField o CampoSugerencias por su etiqueta.
Finder _campo(String etiqueta) => find
    .descendant(
      of: find.ancestor(
        of: find.text(etiqueta),
        matching: find.byWidgetPredicate((w) => w is CustomTextField || w is CampoSugerencias),
      ),
      matching: find.byType(EditableText),
    )
    .first;

void main() {
  late final SupabaseClient supabase;

  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    supabase = SupabaseClient('https://ficticio.supabase.co', 'clave-ficticia');
  });

  group('tipos de equipo de un servicio', () {
    test('se guardan juntos, en orden, y "todos" queda vacío', () {
      expect(ServicioCatalogoModel.unirTipos({'computadora', 'laptop'}), 'laptop,computadora');
      expect(ServicioCatalogoModel.unirTipos(const []), isNull);
      expect(
        ServicioCatalogoModel.unirTipos(ServicioCatalogoModel.tiposEquipoDisponibles),
        isNull,
      );
      expect(ServicioCatalogoModel.separarTipos(' Laptop, computadora ,'), ['laptop', 'computadora']);
      expect(ServicioCatalogoModel.separarTipos('todos'), isEmpty);
    });

    test('un servicio de laptop y computadora no aparece en impresoras', () {
      bool aplica(String tipo) => CatalogoEquipos.servicioAplicaA(
            nombre: 'Civil3D',
            categoria: 'software',
            tipoEquipoServicio: 'laptop,computadora',
            tipoEquipo: tipo,
          );
      expect(aplica('laptop'), isTrue);
      expect(aplica('computadora'), isTrue);
      expect(aplica('impresora'), isFalse);
    });
  });

  group('diálogo de servicio', () {
    Future<List<Map<String, dynamic>>> abrir(
      WidgetTester tester, {
      required bool resultado,
      ServicioCatalogoModel? existente,
    }) async {
      final enviados = <Map<String, dynamic>>[];
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => showDialog<bool>(
                context: context,
                builder: (_) => CreateServiceDialog(
                  servicioExistente: existente,
                  tipoEquipoInicial: 'laptop',
                  onSave: (datos) async {
                    enviados.add(datos);
                    return resultado;
                  },
                ),
              ),
              child: const Text('abrir'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('abrir'));
      await tester.pumpAndSettle();
      return enviados;
    }

    testWidgets('se marcan varios equipos con checks', (tester) async {
      final enviados = await abrir(tester, resultado: true);
      expect(
        tester.widget<FilterChip>(find.byKey(const Key('tipo-equipo-laptop'))).selected,
        isTrue,
        reason: 'viene marcado el equipo de la orden',
      );

      await tester.enterText(_campo('Nombre del servicio *'), 'Civil3D');
      await tester.enterText(_campo('Precio base (S/) *'), '10');
      await tester.ensureVisible(find.byKey(const Key('tipo-equipo-computadora')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('tipo-equipo-computadora')));
      await tester.pump();
      await tester.tap(find.text('Agregar'));
      await tester.pumpAndSettle();

      expect(enviados.single['tipo_equipo'], 'laptop,computadora');
      expect(find.byType(CreateServiceDialog), findsNothing);
    });

    testWidgets('"Todos" desmarca los equipos y se guarda sin tipo', (tester) async {
      final enviados = await abrir(tester, resultado: true);
      await tester.enterText(_campo('Nombre del servicio *'), 'Diagnóstico');
      await tester.enterText(_campo('Precio base (S/) *'), '20');
      await tester.ensureVisible(find.byKey(const Key('tipo-equipo-todos')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('tipo-equipo-todos')));
      await tester.pump();
      await tester.tap(find.text('Agregar'));
      await tester.pumpAndSettle();
      expect(enviados.single['tipo_equipo'], isNull);
    });

    testWidgets('al editar vienen marcados los equipos guardados', (tester) async {
      await abrir(
        tester,
        resultado: true,
        existente: ServicioCatalogoModel(
          id: 3,
          nombre: 'Civil3D',
          precioBase: 10,
          categoria: 'software',
          tipoEquipo: 'laptop,computadora',
        ),
      );
      bool marcado(String tipo) =>
          tester.widget<FilterChip>(find.byKey(Key('tipo-equipo-$tipo'))).selected;
      expect(marcado('laptop'), isTrue);
      expect(marcado('computadora'), isTrue);
      expect(marcado('impresora'), isFalse);
    });

    testWidgets('si no se pudo guardar el diálogo sigue abierto', (tester) async {
      await abrir(tester, resultado: false);
      await tester.enterText(_campo('Nombre del servicio *'), 'Civil3D');
      await tester.enterText(_campo('Precio base (S/) *'), '10');
      await tester.tap(find.text('Agregar'));
      await tester.pumpAndSettle();
      expect(find.byType(CreateServiceDialog), findsOneWidget);
      expect(find.text('Civil3D'), findsOneWidget);
    });
  });

  group('nuevo servicio desde una orden nueva', () {
    late _CatalogoEnMemoria catalogo;

    Future<void> irAServicios(WidgetTester tester) async {
      tester.view.physicalSize = const Size(430, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      catalogo = _CatalogoEnMemoria(supabase);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            servicioRepositoryProvider.overrideWithValue(catalogo),
            clienteRepositoryProvider.overrideWithValue(_SinClientes(supabase)),
          ],
          child: MaterialApp(home: NuevaOrdenScreen(onOrderCreated: () {})),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(_campo('Nombres *'), 'FRANCK');
      await tester.enterText(_campo('Celular WhatsApp *'), '987654321');
      await tester.tap(find.text('Continuar'));
      await tester.pumpAndSettle();

      await tester.enterText(_campo('Marca *'), 'Lenovo');
      await tester.enterText(_campo('Falla reportada por el cliente *'), 'Instalar programas');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Continuar'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Continuar'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Agregar del catálogo'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Nuevo'));
      await tester.pumpAndSettle();
      expect(find.byType(CreateServiceDialog), findsOneWidget);

      await tester.enterText(_campo('Nombre del servicio *'), 'Civil3D');
      await tester.enterText(_campo('Precio base (S/) *'), '10');
      await tester.ensureVisible(find.byKey(const Key('tipo-equipo-computadora')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('tipo-equipo-computadora')));
      await tester.pump();
    }

    testWidgets('se registra en el catálogo y queda agregado a la orden', (tester) async {
      await irAServicios(tester);
      await tester.tap(find.text('Agregar'));
      await tester.pumpAndSettle();

      expect(catalogo.altas, hasLength(1));
      expect(catalogo.altas.single['tipo_equipo'], 'laptop,computadora');
      expect(find.byType(CreateServiceDialog), findsNothing);
      expect(find.text('Civil3D'), findsWidgets, reason: 'el servicio ya está en la orden');
      expect(find.textContaining('Aún no agregas servicios'), findsNothing);
    });

    testWidgets('si falla, el diálogo no se cierra y no se pierde lo escrito', (tester) async {
      await irAServicios(tester);
      catalogo.falla = true;
      await tester.tap(find.text('Agregar'));
      await tester.pumpAndSettle();

      expect(catalogo.altas, isEmpty);
      expect(find.byType(CreateServiceDialog), findsOneWidget);
      expect(find.text('Civil3D'), findsOneWidget);
    });
  });
}
