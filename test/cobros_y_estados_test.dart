import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:tecrobsys/core/utils/status_helper.dart';
import 'package:tecrobsys/core/utils/validacion_pago.dart';
import 'package:tecrobsys/data/models/pago_model.dart';
import 'package:tecrobsys/presentation/widgets/change_status_dialog.dart';
import 'package:tecrobsys/presentation/widgets/register_payment_dialog.dart';

/// Abre la pantalla de cobro y devuelve lo que llegó a guardarse (null si
/// la pantalla no dejó guardar).
class _Cobro {
  List<PartePago>? partes;
}

Future<_Cobro> _abrirCobro(WidgetTester tester, {required double saldo}) async {
  final cobro = _Cobro();
  tester.view.physicalSize = const Size(900, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(MaterialApp(
    home: RegistrarPagoScreen(
      saldoPendiente: saldo,
      onSave: (partes, nota) => cobro.partes = partes,
    ),
  ));
  await tester.pumpAndSettle();
  return cobro;
}

Finder _metodo(String clave, String etiqueta) =>
    find.descendant(of: find.byKey(Key(clave)), matching: find.text(etiqueta));

Future<void> _confirmar(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('confirmar-pago')));
  await tester.pumpAndSettle();
}

void main() {
  group('número de operación', () {
    test('es obligatorio sólo para Yape y Plin', () {
      expect(requiereNumeroOperacion('yape'), isTrue);
      expect(requiereNumeroOperacion('plin'), isTrue);
      expect(requiereNumeroOperacion('efectivo'), isFalse);
      expect(validarNumeroOperacion('efectivo', ''), isNull);
      expect(validarNumeroOperacion('yape', ''), isNotNull);
      expect(validarNumeroOperacion('plin', '   '), isNotNull);
    });

    test('acepta números con espacios o guiones y los limpia', () {
      expect(validarNumeroOperacion('yape', '0123 4567'), isNull);
      expect(validarNumeroOperacion('plin', 'ab-12-cd'), isNull);
      expect(limpiarNumeroOperacion(' 0123-4567 '), '01234567');
      expect(limpiarNumeroOperacion('ab12'), 'AB12');
    });

    test('rechaza símbolos y largos fuera de rango', () {
      expect(validarNumeroOperacion('yape', '12#45'), isNotNull);
      expect(validarNumeroOperacion('yape', '123'), isNotNull);
      expect(validarNumeroOperacion('yape', '1' * 21), isNotNull);
    });
  });

  group('validarCobro', () {
    test('acepta un cobro simple dentro del saldo', () {
      expect(validarCobro(const [PartePago(monto: 50, metodo: 'efectivo')], 100), isNull);
    });

    test('acepta un pago mixto que cancela el saldo exacto', () {
      expect(
        validarCobro(const [
          PartePago(monto: 60, metodo: 'efectivo'),
          PartePago(monto: 40, metodo: 'yape', numeroOperacion: '12345678'),
        ], 100),
        isNull,
      );
    });

    test('rechaza un pago mixto cuya suma supera el saldo', () {
      final error = validarCobro(const [
        PartePago(monto: 60, metodo: 'efectivo'),
        PartePago(monto: 50, metodo: 'plin', numeroOperacion: '12345678'),
      ], 100);
      expect(error, contains('supera el saldo'));
    });

    test('tolera céntimos de redondeo', () {
      expect(validarCobro(const [PartePago(monto: 100.004, metodo: 'efectivo')], 100), isNull);
    });

    test('exige número de operación en la parte de Yape', () {
      final error = validarCobro(const [
        PartePago(monto: 20, metodo: 'efectivo'),
        PartePago(monto: 20, metodo: 'yape'),
      ], 100);
      expect(error, contains('Yape'));
    });

    test('rechaza el mismo número de operación dos veces', () {
      final error = validarCobro(const [
        PartePago(monto: 20, metodo: 'yape', numeroOperacion: '12345678'),
        PartePago(monto: 20, metodo: 'yape', numeroOperacion: '1234 5678'),
      ], 100);
      expect(error, contains('repetido'));
    });

    test('rechaza montos en cero', () {
      expect(validarCobro(const [PartePago(monto: 0, metodo: 'efectivo')], 100), isNotNull);
    });
  });

  group('pantalla de cobro', () {
    testWidgets('con efectivo no muestra el número de operación', (tester) async {
      final cobro = await _abrirCobro(tester, saldo: 80);
      expect(find.byKey(const Key('operacion-pago')), findsNothing);

      await _confirmar(tester);
      expect(cobro.partes!.single.monto, 80);
      expect(cobro.partes!.single.numeroOperacion, isNull);
    });

    testWidgets('con Yape no deja guardar sin número de operación', (tester) async {
      final cobro = await _abrirCobro(tester, saldo: 80);
      await tester.tap(_metodo('metodo-pago-1', 'Yape'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('operacion-pago')), findsOneWidget);

      await _confirmar(tester);
      expect(cobro.partes, isNull);
      expect(find.text('Ingresa el N° de operación'), findsOneWidget);

      await tester.enterText(find.byKey(const Key('operacion-pago')), '0123 4567');
      await _confirmar(tester);
      expect(cobro.partes!.single.metodo, 'yape');
      expect(cobro.partes!.single.numeroOperacion, '01234567');
    });

    testWidgets('registra un pago mixto efectivo + Yape', (tester) async {
      final cobro = await _abrirCobro(tester, saldo: 100);
      await tester.enterText(find.byKey(const Key('monto-pago')), '30');
      await tester.tap(find.byKey(const Key('agregar-metodo')));
      await tester.pumpAndSettle();

      // El segundo método arranca en Yape con lo que falta del saldo.
      expect(find.byKey(const Key('operacion-pago-2')), findsOneWidget);
      await tester.enterText(find.byKey(const Key('operacion-pago-2')), '87654321');
      await _confirmar(tester);

      expect(cobro.partes, hasLength(2));
      expect(cobro.partes![0].metodo, 'efectivo');
      expect(cobro.partes![0].monto, 30);
      expect(cobro.partes![1].metodo, 'yape');
      expect(cobro.partes![1].monto, 70);
      expect(cobro.partes![1].numeroOperacion, '87654321');
    });

    testWidgets('no deja que el pago mixto supere el saldo', (tester) async {
      final cobro = await _abrirCobro(tester, saldo: 100);
      await tester.enterText(find.byKey(const Key('monto-pago')), '60');
      await tester.tap(find.byKey(const Key('agregar-metodo')));
      await tester.pumpAndSettle();
      await tester.tap(_metodo('metodo-pago-2', 'Tarjeta'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('monto-pago-2')), '50');
      await _confirmar(tester);

      expect(cobro.partes, isNull);
      expect(find.byKey(const Key('error-cobro')), findsOneWidget);
    });
  });

  group('avance de estados', () {
    test('sólo avanza por el recorrido', () {
      expect(StatusHelper.puedeCambiar('pendiente', 'diagnostico'), isTrue);
      expect(StatusHelper.puedeCambiar('diagnostico', 'en_progreso'), isTrue);
      expect(StatusHelper.puedeCambiar('diagnostico', 'laboratorio'), isTrue);
      expect(StatusHelper.puedeCambiar('en_progreso', 'listo'), isTrue);
      expect(StatusHelper.puedeCambiar('listo', 'entregado'), isTrue);
      // Saltar pasos hacia adelante está permitido.
      expect(StatusHelper.puedeCambiar('pendiente', 'listo'), isTrue);
    });

    test('no deja volver a un estado anterior', () {
      expect(StatusHelper.puedeCambiar('diagnostico', 'pendiente'), isFalse);
      expect(StatusHelper.puedeCambiar('en_progreso', 'diagnostico'), isFalse);
      expect(StatusHelper.puedeCambiar('laboratorio', 'diagnostico'), isFalse);
      expect(StatusHelper.puedeCambiar('listo', 'en_progreso'), isFalse);
      expect(StatusHelper.puedeCambiar('listo', 'laboratorio'), isFalse);
      expect(StatusHelper.puedeCambiar('listo', 'pendiente'), isFalse);
    });

    test('reparación y laboratorio van y vuelven entre sí', () {
      expect(StatusHelper.puedeCambiar('en_progreso', 'laboratorio'), isTrue);
      expect(StatusHelper.puedeCambiar('laboratorio', 'en_progreso'), isTrue);
    });

    test('sólo una orden lista se entrega', () {
      expect(StatusHelper.puedeCambiar('en_progreso', 'entregado'), isFalse);
      expect(StatusHelper.puedeCambiar('pendiente', 'entregado'), isFalse);
      expect(
        StatusHelper.motivoCambioNoPermitido('en_progreso', 'entregado'),
        contains('Sólo una orden lista'),
      );
    });

    test('cancelar o cerrar sin reparación se puede desde cualquier estado abierto', () {
      for (final estado in ['pendiente', 'diagnostico', 'en_progreso', 'laboratorio', 'listo']) {
        expect(StatusHelper.puedeCambiar(estado, 'cancelado'), isTrue, reason: estado);
        expect(StatusHelper.puedeCambiar(estado, 'sin_reparacion'), isTrue, reason: estado);
      }
    });

    test('una orden cerrada ya no cambia de estado', () {
      for (final cerrado in StatusHelper.estadosCerrados) {
        expect(StatusHelper.admiteCambioDeEstado(cerrado), isFalse);
        expect(StatusHelper.estadosSiguientes(cerrado), isEmpty, reason: cerrado);
        expect(StatusHelper.motivoCambioNoPermitido(cerrado, 'pendiente'), contains('cerrada'));
      }
    });

    test('los estados siguientes no incluyen el actual ni los anteriores', () {
      expect(StatusHelper.estadosSiguientes('pendiente'), [
        'diagnostico',
        'en_progreso',
        'laboratorio',
        'listo',
        'cancelado',
        'sin_reparacion',
      ]);
      expect(StatusHelper.estadosSiguientes('laboratorio'), [
        'en_progreso',
        'listo',
        'cancelado',
        'sin_reparacion',
      ]);
      expect(StatusHelper.estadosSiguientes('listo'), [
        'entregado',
        'cancelado',
        'sin_reparacion',
      ]);
    });

    testWidgets('la hoja de cambio de estado sólo ofrece los siguientes', (tester) async {
      await tester.pumpWidget(const MaterialApp(
        home: Scaffold(body: CambiarEstadoSheet(estadoActual: 'listo')),
      ));
      await tester.pumpAndSettle();

      expect(find.text('Entregado'), findsOneWidget);
      expect(find.text('Cancelado'), findsOneWidget);
      expect(find.text('Diagnóstico'), findsNothing);
      expect(find.text('En reparación'), findsNothing);
      expect(find.text('Recibido'), findsNothing);
    });

    testWidgets('una orden entregada no ofrece ningún estado', (tester) async {
      await tester.pumpWidget(const MaterialApp(
        home: Scaffold(body: CambiarEstadoSheet(estadoActual: 'entregado')),
      ));
      await tester.pumpAndSettle();

      expect(find.textContaining('está cerrada'), findsOneWidget);
      for (final otro in ['Recibido', 'Listo', 'Cancelado', 'Sin reparación']) {
        expect(find.text(otro), findsNothing, reason: otro);
      }
    });
  });
}
