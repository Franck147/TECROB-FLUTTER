import 'package:flutter_test/flutter_test.dart';
import 'package:tecrobsys/data/models/cliente_model.dart';
import 'package:tecrobsys/data/models/orden_model.dart';
import 'package:tecrobsys/presentation/providers/clientes_provider.dart';

ClienteModel cliente(int id) => ClienteModel(id: id, nombre: 'Cliente $id');

OrdenModel orden(int id, int clienteId, String fecha, {String estado = 'entregado'}) =>
    OrdenModel(id: id, clienteId: clienteId, createdAt: fecha, estado: estado);

void main() {
  final clientes = [cliente(1), cliente(2), cliente(3), cliente(4)];

  test('sólo entran los clientes con 2 o más órdenes, de más a menos', () {
    final ordenes = [
      orden(1, 1, '2026-01-01'),
      orden(2, 2, '2026-01-02'),
      orden(3, 2, '2026-01-03'),
      orden(4, 3, '2026-01-04'),
      orden(5, 3, '2026-01-05'),
      orden(6, 3, '2026-01-06', estado: 'cancelado'),
    ];

    final frecuentes = clientesFrecuentes(clientes, ordenes);

    expect(frecuentes.map((c) => c.id), [3, 2]);
  });

  test('a igual cantidad de órdenes va primero el que vino más reciente', () {
    final ordenes = [
      orden(1, 1, '2026-03-01'),
      orden(2, 1, '2026-03-02'),
      orden(3, 4, '2026-05-01'),
      orden(4, 4, '2026-05-02'),
    ];

    expect(clientesFrecuentes(clientes, ordenes).map((c) => c.id), [4, 1]);
  });

  test('cuenta las órdenes de cada cliente', () {
    final conteo = contarOrdenesPorCliente([
      orden(1, 1, '2026-01-01'),
      orden(2, 1, '2026-01-02'),
      orden(3, 2, '2026-01-03'),
    ]);

    expect(conteo, {1: 2, 2: 1});
  });
}
