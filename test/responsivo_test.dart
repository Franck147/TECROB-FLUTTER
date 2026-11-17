import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide AuthState;

import 'package:tecrobsys/core/theme/app_theme.dart';
import 'package:tecrobsys/data/models/cliente_model.dart';
import 'package:tecrobsys/data/models/equipo_model.dart';
import 'package:tecrobsys/data/models/orden_model.dart';
import 'package:tecrobsys/data/models/servicio_catalogo_model.dart';
import 'package:tecrobsys/data/models/tecnico_model.dart';
import 'package:tecrobsys/data/repositories/auth_repository.dart';
import 'package:tecrobsys/data/repositories/cliente_repository.dart';
import 'package:tecrobsys/data/repositories/orden_repository.dart';
import 'package:tecrobsys/data/repositories/servicio_repository.dart';
import 'package:tecrobsys/presentation/providers/app_providers.dart';
import 'package:tecrobsys/presentation/screens/main/main_layout_screen.dart';
import 'package:tecrobsys/presentation/screens/ordenes/detalle_orden_screen.dart';
import 'package:tecrobsys/presentation/widgets/orden_card.dart';

// La app se dibuja a ancho de celular, de tablet y de monitor. Cualquier
// desborde ("RenderFlex overflowed") hace fallar la prueba por sí solo, así
// que basta con recorrer las pantallas en cada tamaño.

SupabaseClient _clienteFicticio() =>
    SupabaseClient('https://ficticio.supabase.co', 'clave-ficticia');

OrdenModel _orden(int id, String estado) {
  return OrdenModel(
    id: id,
    numeroOrden: 'ORD-${id.toString().padLeft(4, '0')}',
    estado: estado,
    subtotal: 180,
    total: 180,
    saldoPendiente: 120,
    createdAt: DateTime.now().subtract(Duration(days: id)).toIso8601String(),
    updatedAt: DateTime.now().subtract(const Duration(days: 1)).toIso8601String(),
    cliente: ClienteModel(
      id: id,
      nombre: 'María Fernanda',
      apellido: 'Huamán Quispe de la Cruz $id',
      telefono: '98765432$id',
      dni: '4567890$id',
    ),
    equipo: EquipoModel(
      id: id,
      tipo: id.isEven ? 'laptop' : 'impresora',
      marca: 'Hewlett-Packard',
      modelo: 'Pavilion Gaming 15-dk1056wm',
      numeroSerie: 'SN-00$id',
      // Unas con falla larga y otras sin ella, para que las tarjetas de una
      // misma fila tengan alturas distintas.
      desperfecto: id.isEven
          ? 'No enciende, se mojó con café y además la bisagra izquierda está '
              'rota desde hace meses; el cliente pide presupuesto antes de reparar.'
          : null,
      accesorios: 'Cargador, Mouse, Funda',
    ),
  );
}

const _estados = ['pendiente', 'diagnostico', 'en_progreso', 'listo', 'entregado'];

final _ordenes = [for (var i = 1; i <= 9; i++) _orden(i, _estados[i % _estados.length])];

class _OrdenesFalsas extends OrdenRepository {
  _OrdenesFalsas(super.supabase);

  @override
  Future<List<OrdenModel>> listarOrdenes({String? estado, int? limit}) async => _ordenes;

  @override
  Future<OrdenModel?> obtenerOrdenPorId(int id) async =>
      _ordenes.firstWhere((o) => o.id == id);
}

class _ClientesFalsos extends ClienteRepository {
  _ClientesFalsos(super.supabase);

  @override
  Future<List<ClienteModel>> listarClientes() async =>
      [for (final o in _ordenes) o.cliente!];
}

class _ServiciosFalsos extends ServicioRepository {
  _ServiciosFalsos(super.supabase);

  @override
  Future<List<ServicioCatalogoModel>> listarServicios({bool soloActivos = true}) async =>
      const [];
}

class _AuthSinRed extends AuthRepository {
  _AuthSinRed(super.supabase);

  @override
  User? get currentAuthUser => null;

  @override
  Session? get currentSession => null;
}

/// Sesión ya iniciada, sin pasar por la red.
class _SesionIniciada extends AuthNotifier {
  _SesionIniciada(super.repo) {
    state = AuthState(
      isAuthenticated: true,
      tecnico: TecnicoModel(
        id: 1,
        nombre: 'Adler',
        apellido: 'Cisneros',
        email: 'admin@tecrobsys.pe',
        rol: 'administrador',
      ),
    );
  }
}

void main() {
  late final SupabaseClient supabase;

  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    // Fuera del reloj falso de las pruebas: el cliente arranca un
    // temporizador de refresco al construirse.
    supabase = _clienteFicticio();
  });

  /// Deja correr las animaciones de entrada. No se usa pumpAndSettle porque
  /// el punto que late en la línea de tiempo no termina nunca.
  Future<void> asentar(WidgetTester tester) async {
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> abrir(WidgetTester tester, Size tamano, Widget pantalla) async {
    tester.view.physicalSize = tamano;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ordenRepositoryProvider.overrideWithValue(_OrdenesFalsas(supabase)),
          clienteRepositoryProvider.overrideWithValue(_ClientesFalsos(supabase)),
          servicioRepositoryProvider.overrideWithValue(_ServiciosFalsos(supabase)),
          authProvider.overrideWith((ref) => _SesionIniciada(_AuthSinRed(supabase))),
        ],
        child: MaterialApp(theme: AppTheme.lightTheme, home: pantalla),
      ),
    );
    await asentar(tester);
  }

  const tamanos = {
    'celular': Size(390, 844),
    'tablet': Size(820, 1180),
    'monitor': Size(1440, 900),
    'monitor ancho': Size(1920, 1080),
  };

  for (final entrada in tamanos.entries) {
    final ancho = entrada.value.width;

    testWidgets('las cuatro pestañas caben en ${entrada.key}', (tester) async {
      await abrir(tester, entrada.value, const MainLayoutScreen());

      // Celular: barra inferior. Pantallas anchas: menú lateral.
      final hayBotonNuevaOrden = find.text('Nueva orden').evaluate().isNotEmpty ||
          find.byTooltip('Nueva orden').evaluate().isNotEmpty;
      expect(hayBotonNuevaOrden, ancho >= 720, reason: 'menú lateral');

      for (final pestana in ['Órdenes', 'Clientes', 'Más', 'Inicio']) {
        await tester.tap(find.text(pestana).last);
        await asentar(tester);
      }
    });

    testWidgets('la lista de órdenes usa las columnas que caben en ${entrada.key}',
        (tester) async {
      await abrir(tester, entrada.value, const MainLayoutScreen());
      await tester.tap(find.text('Órdenes').last);
      await asentar(tester);

      final tarjetas = tester.widgetList(find.byType(OrdenCard)).length;
      expect(tarjetas, greaterThan(0));

      // En la primera fila hay tantas tarjetas como columnas.
      final primera = tester.getTopLeft(find.byType(OrdenCard).first).dy;
      final enPrimeraFila = find
          .byType(OrdenCard)
          .evaluate()
          .where((e) => (tester.getTopLeft(find.byWidget(e.widget)).dy - primera).abs() < 1)
          .length;
      expect(enPrimeraFila, ancho < 720 ? 1 : greaterThan(1));
    });

    testWidgets('el detalle de una orden cabe en ${entrada.key}', (tester) async {
      await abrir(tester, entrada.value, const DetalleOrdenScreen(ordenId: 2));
      expect(find.text('Seguimiento'), findsOneWidget);
    });

    testWidgets('las hojas de opciones caben en ${entrada.key}', (tester) async {
      await abrir(tester, entrada.value, const DetalleOrdenScreen(ordenId: 2));
      await tester.tap(find.byTooltip('Más opciones'));
      await asentar(tester);

      expect(find.text('Cambiar estado'), findsOneWidget);
      // En pantallas anchas la hoja es un diálogo centrado, no una hoja
      // pegada abajo y estirada.
      expect(find.byType(BottomSheet), ancho >= 720 ? findsNothing : findsOneWidget);
      expect(find.byType(Dialog), ancho >= 720 ? findsOneWidget : findsNothing);
    });
  }
}
