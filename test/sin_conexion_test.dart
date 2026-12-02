import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:tecrobsys/core/offline/almacen_datos.dart';
import 'package:tecrobsys/core/offline/errores_conexion.dart';
import 'package:tecrobsys/core/offline/servicio_offline.dart';
import 'package:tecrobsys/data/models/pago_model.dart';
import 'package:tecrobsys/data/repositories/orden_repository.dart';

/// Un servidor de Supabase de mentira al que se le puede "cortar el cable".
class _Servidor {
  bool hayRed = true;
  bool rechazarCobros = false;
  final List<String> escrituras = [];
  final List<Map<String, dynamic>> filasPago = [];
  int insercionesPago = 0;

  final Map<String, dynamic> orden = {
    'id': 5,
    'numero_orden': 'ORD-0005',
    'estado': 'pendiente',
    'prioridad': 'normal',
    'subtotal': 100,
    'descuento': 0,
    'total': 100,
    'saldo_pendiente': 100,
    'created_at': '2026-11-18T15:00:00Z',
    'pago': <dynamic>[],
    'historial_estado': <dynamic>[],
  };

  late final SupabaseClient cliente = SupabaseClient(
    'https://ficticio.supabase.co',
    'clave-ficticia',
    httpClient: MockClient(_responder),
    authOptions: const AuthClientOptions(autoRefreshToken: false),
  );

  Future<http.Response> _responder(http.Request peticion) async {
    if (!hayRed) {
      throw http.ClientException('Failed host lookup: ficticio.supabase.co');
    }
    final tabla = peticion.url.pathSegments.last;
    final select = peticion.url.queryParameters['select'];

    http.Response vacia(int codigo) => http.Response('', codigo, request: peticion);
    http.Response json(Object cuerpo, [int codigo = 200]) => http.Response(
          jsonEncode(cuerpo),
          codigo,
          request: peticion,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );

    switch ((peticion.method, tabla)) {
      case ('GET', 'orden') when select == 'estado':
        return json([
          {'estado': orden['estado']},
        ]);
      case ('GET', 'orden'):
        return json([orden]);
      case ('PATCH', 'orden'):
        final cambios = jsonDecode(peticion.body) as Map<String, dynamic>;
        escrituras.add('orden ${jsonEncode(cambios)}');
        orden.addAll(cambios);
        return vacia(204);
      case ('POST', 'pago'):
        if (rechazarCobros) {
          return json({
            'message': 'El cobro de 40 supera el saldo de la orden 5',
            'code': '23514',
          }, 400);
        }
        // Un cobro de un método llega como objeto; un pago mixto, como lista
        // de filas en un solo INSERT.
        final cuerpo = jsonDecode(peticion.body);
        final filas = cuerpo is List ? cuerpo : [cuerpo];
        for (final pago in filas.cast<Map<String, dynamic>>()) {
          escrituras.add('pago ${pago['monto']}');
          filasPago.add(pago);
        }
        insercionesPago++;
        return vacia(201);
      default:
        return json(<dynamic>[]);
    }
  }
}

void main() {
  late _Servidor servidor;
  late AlmacenEnMemoria almacen;
  late ServicioOffline offline;
  late OrdenRepository repo;

  setUp(() {
    servidor = _Servidor();
    almacen = AlmacenEnMemoria();
    offline = ServicioOffline(supabase: servidor.cliente, almacen: almacen);
    repo = OrdenRepository(servidor.cliente, offline);
  });

  test('sin red, las órdenes salen de la copia guardada', () async {
    final conRed = await repo.listarOrdenes();
    expect(conRed.single.numeroOrden, 'ORD-0005');
    expect(offline.fechaCopia, isNotNull);

    servidor.hayRed = false;
    final sinRed = await repo.listarOrdenes();

    expect(sinRed.single.numeroOrden, 'ORD-0005');
    expect(offline.enLinea, isFalse);
  });

  test('sin red y sin copia avisa con un mensaje claro', () async {
    servidor.hayRed = false;

    await expectLater(repo.listarOrdenes(), throwsA(isA<SinConexionException>()));
    expect(
      mensajeDeError(const SinConexionException()),
      contains('Conéctate una vez'),
    );
  });

  test('un cambio de estado sin red queda en cola y ya se ve en la orden', () async {
    await repo.listarOrdenes();
    servidor.hayRed = false;

    final guardado = await repo.actualizarEstado(5, 'listo', estadoPrevio: 'pendiente');

    expect(guardado, Guardado.enCola);
    expect(offline.pendientes, hasLength(1));
    expect(offline.tienePendientes(5), isTrue);
    final orden = await repo.obtenerOrdenPorId(5);
    expect(orden!.estado, 'listo');
    expect(orden.historial.single.estadoNuevo, 'listo');
    expect(servidor.escrituras, isEmpty);
  });

  test('un cobro sin red descuenta el saldo de la orden guardada', () async {
    await repo.listarOrdenes();
    servidor.hayRed = false;

    await repo.registrarPago(ordenId: 5, monto: 40, metodo: 'efectivo');

    final orden = await repo.obtenerOrdenPorId(5);
    expect(orden!.saldoPendiente, 60);
    expect(orden.pagos.single.monto, 40);
  });

  test('al volver la red los cambios suben solos y en el orden en que se hicieron', () async {
    await repo.listarOrdenes();
    servidor.hayRed = false;
    await repo.actualizarEstado(5, 'listo', estadoPrevio: 'pendiente');
    await repo.registrarPago(ordenId: 5, monto: 40, metodo: 'yape');
    final versionAntes = offline.version;

    servidor.hayRed = true;
    await offline.reintentarAhora();

    expect(offline.pendientes, isEmpty);
    expect(offline.rechazadas, isEmpty);
    expect(offline.enLinea, isTrue);
    expect(servidor.escrituras, ['orden {"estado":"listo"}', 'pago 40.0']);
    expect(offline.version, greaterThan(versionAntes));
  });

  test('si otra persona movió la orden mientras tanto, el cambio no la hace retroceder', () async {
    await repo.listarOrdenes();
    servidor.hayRed = false;
    await repo.actualizarEstado(5, 'listo', estadoPrevio: 'pendiente');

    // Desde el mostrador, con internet, la entregaron.
    servidor.orden['estado'] = 'entregado';
    servidor.hayRed = true;
    await offline.reintentarAhora();

    expect(servidor.orden['estado'], 'entregado');
    expect(servidor.escrituras, isEmpty);
    expect(offline.pendientes, isEmpty);
    expect(offline.rechazadas.single.error, contains('pasó a «Entregado»'));
  });

  test('un cobro que el servidor rechaza queda a la vista y no se reintenta', () async {
    await repo.listarOrdenes();
    servidor.hayRed = false;
    await repo.registrarPago(
      ordenId: 5,
      monto: 40,
      metodo: 'efectivo',
      numeroOrden: 'ORD-0005',
    );

    servidor
      ..hayRed = true
      ..rechazarCobros = true;
    await offline.reintentarAhora();

    expect(offline.pendientes, isEmpty);
    expect(offline.rechazadas.single.error, contains('supera el saldo'));
    expect(offline.rechazadas.single.descripcion, contains('ORD-0005'));

    await offline.descartarRechazada(offline.rechazadas.single.id);
    expect(offline.rechazadas, isEmpty);
  });

  test('los cambios en cola sobreviven a cerrar y abrir la app', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await repo.listarOrdenes();
    servidor.hayRed = false;
    await repo.registrarPago(ordenId: 5, monto: 40, metodo: 'efectivo');

    final reabierto = ServicioOffline(supabase: servidor.cliente, almacen: almacen);
    await reabierto.iniciar();
    addTearDown(reabierto.dispose);

    expect(reabierto.pendientes.single.datos['monto'], 40);
    expect(reabierto.fechaCopia, isNotNull);
  });

  test('un pago mixto sin red descuenta ambas partes y sube en un solo INSERT', () async {
    await repo.listarOrdenes();
    servidor.hayRed = false;

    final guardado = await repo.registrarCobro(
      ordenId: 5,
      partes: const [
        PartePago(monto: 30, metodo: 'efectivo'),
        PartePago(monto: 50, metodo: 'yape', numeroOperacion: '01234567'),
      ],
      numeroOrden: 'ORD-0005',
    );

    expect(guardado, Guardado.enCola);
    expect(offline.pendientes.single.descripcion, contains('efectivo + yape'));
    final orden = await repo.obtenerOrdenPorId(5);
    expect(orden!.saldoPendiente, 20);
    expect(orden.pagos.map((p) => p.metodo), ['efectivo', 'yape']);
    expect(orden.pagos.last.numeroOperacion, '01234567');

    servidor.hayRed = true;
    await offline.reintentarAhora();

    expect(offline.pendientes, isEmpty);
    expect(offline.rechazadas, isEmpty);
    expect(servidor.insercionesPago, 1);
    expect(servidor.escrituras, ['pago 30.0', 'pago 50.0']);
    expect(servidor.filasPago.last['numero_operacion'], '01234567');
    expect(servidor.filasPago.first.containsKey('numero_operacion'), isFalse);
  });

  test('un cobro con Yape guarda el número de operación', () async {
    await repo.registrarPago(
      ordenId: 5,
      monto: 40,
      metodo: 'yape',
      numeroOperacion: 'AB12345',
    );

    expect(servidor.filasPago.single['numero_operacion'], 'AB12345');
  });

  test('cerrar sesión borra la copia y la cola', () async {
    await repo.listarOrdenes();
    servidor.hayRed = false;
    await repo.registrarPago(ordenId: 5, monto: 40, metodo: 'efectivo');

    await offline.borrarTodo();

    expect(offline.pendientes, isEmpty);
    await expectLater(repo.listarOrdenes(), throwsA(isA<SinConexionException>()));
  });
}
