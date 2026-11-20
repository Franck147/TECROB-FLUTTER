import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:tecrobsys/core/theme/app_theme.dart';
import 'package:tecrobsys/data/models/cliente_model.dart';
import 'package:tecrobsys/data/models/equipo_model.dart';
import 'package:tecrobsys/data/models/orden_model.dart';
import 'package:tecrobsys/data/models/tecnico_model.dart';
import 'package:tecrobsys/data/repositories/orden_repository.dart';
import 'package:tecrobsys/data/repositories/tecnico_repository.dart';
import 'package:tecrobsys/presentation/providers/repositorios_providers.dart';
import 'package:tecrobsys/presentation/screens/tecnicos/resumen_tecnicos.dart';
import 'package:tecrobsys/presentation/screens/tecnicos/tecnicos_screen.dart';

TecnicoModel _tecnico(int id, String nombre, {String rol = 'tecnico', bool activo = true}) =>
    TecnicoModel(id: id, nombre: nombre, email: '$nombre@taller.pe', rol: rol, activo: activo);

OrdenModel _orden(int id, int tecnicoId, String estado, {double total = 100, TecnicoModel? tecnico}) =>
    OrdenModel(
      id: id,
      numeroOrden: 'ORD-${id.toString().padLeft(4, '0')}',
      tecnicoId: tecnicoId,
      tecnico: tecnico,
      estado: estado,
      subtotal: total,
      total: total,
      createdAt: DateTime.now().toIso8601String(),
      cliente: ClienteModel(id: id, nombre: 'Cliente $id'),
      equipo: EquipoModel(id: id, tipo: 'laptop', marca: 'Marca$id'),
    );

final _ana = _tecnico(1, 'Ana', rol: 'administrador');
final _beto = _tecnico(2, 'Beto');
final _carla = _tecnico(3, 'Carla');

List<OrdenModel> _taller() => [
      _orden(1, 2, 'en_progreso'),
      _orden(2, 2, 'laboratorio'),
      _orden(3, 2, 'listo'),
      _orden(4, 2, 'entregado', total: 250),
      _orden(5, 2, 'cancelado', total: 999),
      _orden(6, 1, 'pendiente'),
    ];

class _OrdenesFalsas extends OrdenRepository {
  final List<OrdenModel> ordenes;
  _OrdenesFalsas(super.supabase, this.ordenes);

  @override
  Future<List<OrdenModel>> listarOrdenes({String? estado, int? limit}) async => ordenes;
}

class _TecnicosFalsos extends TecnicoRepository {
  final List<TecnicoModel> tecnicos;
  _TecnicosFalsos(super.supabase, this.tecnicos);

  @override
  Future<List<TecnicoModel>> listarTecnicos() async => tecnicos;
}

void main() {
  // Se crea fuera de las pruebas de pantalla: su temporizador de sesión
  // quedaría pendiente dentro del reloj falso de testWidgets.
  late final SupabaseClient supabase;

  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    supabase = SupabaseClient('https://ficticio.supabase.co', 'clave');
  });

  group('resumen por técnico', () {
    test('cuenta activas, listas, entregadas y lo facturado sin canceladas', () {
      final resumen = resumirPorTecnico([_ana, _beto, _carla], _taller());
      final beto = resumen.firstWhere((r) => r.tecnico.id == 2);

      expect(beto.ordenes.length, 5);
      expect(beto.activas, 3, reason: 'en reparación, laboratorio y listo');
      expect(beto.listas, 1);
      expect(beto.entregadas, 1);
      expect(beto.facturado, 100 + 100 + 100 + 250);
    });

    test('salen también los técnicos sin órdenes, primero el más cargado', () {
      final resumen = resumirPorTecnico([_ana, _beto, _carla], _taller());
      expect(resumen.map((r) => r.tecnico.nombre), ['Beto', 'Ana', 'Carla']);
      expect(resumen.last.ordenes, isEmpty);
    });

    test('un técnico desactivado sigue saliendo si tiene órdenes', () {
      final dario = _tecnico(9, 'Dario', activo: false);
      final resumen = resumirPorTecnico([_ana], [_orden(1, 9, 'listo', tecnico: dario)]);
      expect(resumen.map((r) => r.tecnico.nombre), containsAll(['Ana', 'Dario']));
    });

    test('los filtros separan activas, listas y cerradas', () {
      final beto = resumirPorTecnico([_beto], _taller()).first;
      expect(beto.filtrar(FiltroOrdenesTecnico.activas).map((o) => o.id), [1, 2, 3]);
      expect(beto.filtrar(FiltroOrdenesTecnico.listas).map((o) => o.id), [3]);
      expect(beto.filtrar(FiltroOrdenesTecnico.cerradas).map((o) => o.id), [4, 5]);
      expect(beto.filtrar(FiltroOrdenesTecnico.todas).length, 5);
    });
  });

  testWidgets('el administrador ve a cada técnico y entra a sus órdenes', (tester) async {
    tester.view.physicalSize = const Size(420, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ordenRepositoryProvider.overrideWithValue(_OrdenesFalsas(supabase, _taller())),
          tecnicoRepositoryProvider.overrideWithValue(_TecnicosFalsos(supabase, [_ana, _beto, _carla])),
        ],
        child: MaterialApp(theme: AppTheme.lightTheme, home: const TecnicosScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Beto'), findsOneWidget);
    expect(find.text('Carla'), findsOneWidget);
    expect(find.text('Técnico · 5 órdenes'), findsOneWidget);

    await tester.tap(find.text('Beto'));
    await tester.pumpAndSettle();

    expect(find.text('Activas · 3'), findsOneWidget);
    expect(find.text('Cerradas · 2'), findsOneWidget);
    expect(find.textContaining('ORD-0001'), findsWidgets);
    expect(find.textContaining('ORD-0004'), findsNothing, reason: 'entregada: no está entre las activas');

    await tester.tap(find.byKey(const ValueKey('filtro-cerradas')));
    await tester.pumpAndSettle();
    expect(find.textContaining('ORD-0004'), findsWidgets);
    expect(find.textContaining('ORD-0001'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
