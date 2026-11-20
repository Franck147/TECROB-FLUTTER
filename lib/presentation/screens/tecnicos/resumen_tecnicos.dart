import '../../../data/models/orden_model.dart';
import '../../../data/models/tecnico_model.dart';

/// Filtros de la lista de órdenes de un técnico.
enum FiltroOrdenesTecnico { activas, listas, cerradas, todas }

/// Un técnico y las órdenes que tiene a su nombre (orden.tecnico_id).
class ResumenTecnico {
  final TecnicoModel tecnico;

  /// De la más reciente a la más antigua, como llegan de la base.
  final List<OrdenModel> ordenes;

  const ResumenTecnico({required this.tecnico, required this.ordenes});

  /// En el taller: ni entregadas, ni canceladas, ni sin reparación.
  int get activas => ordenes.where((o) => !o.estaCerrada).length;
  int get listas => ordenes.where((o) => o.estado == 'listo').length;
  int get entregadas => ordenes.where((o) => o.estado == 'entregado').length;
  int get vencidas => ordenes.where((o) => o.estaVencida).length;

  /// Lo facturado en sus órdenes, sin contar las canceladas.
  double get facturado => ordenes
      .where((o) => o.estado != 'cancelado')
      .fold<double>(0, (suma, o) => suma + o.total);

  List<OrdenModel> filtrar(FiltroOrdenesTecnico filtro) {
    switch (filtro) {
      case FiltroOrdenesTecnico.activas:
        return ordenes.where((o) => !o.estaCerrada).toList();
      case FiltroOrdenesTecnico.listas:
        return ordenes.where((o) => o.estado == 'listo').toList();
      case FiltroOrdenesTecnico.cerradas:
        return ordenes.where((o) => o.estaCerrada).toList();
      case FiltroOrdenesTecnico.todas:
        return ordenes;
    }
  }
}

/// Agrupa las órdenes por técnico.
///
/// Salen todos los técnicos de [tecnicos], aunque no tengan órdenes, y
/// también los que ya no están en esa lista (desactivados) pero aún tienen
/// órdenes a su nombre. Primero el que más trabajo activo tiene.
List<ResumenTecnico> resumirPorTecnico(
  List<TecnicoModel> tecnicos,
  List<OrdenModel> ordenes,
) {
  final porId = <int, TecnicoModel>{for (final t in tecnicos) t.id: t};
  final ordenesPorId = <int, List<OrdenModel>>{};

  for (final o in ordenes) {
    final id = o.tecnicoId ?? o.tecnico?.id;
    if (id == null) continue;
    ordenesPorId.putIfAbsent(id, () => []).add(o);
    if (!porId.containsKey(id) && o.tecnico != null) porId[id] = o.tecnico!;
  }

  final resumen = [
    for (final t in porId.values)
      ResumenTecnico(tecnico: t, ordenes: ordenesPorId[t.id] ?? const []),
  ];
  resumen.sort((a, b) {
    final porActivas = b.activas.compareTo(a.activas);
    if (porActivas != 0) return porActivas;
    final porTotal = b.ordenes.length.compareTo(a.ordenes.length);
    if (porTotal != 0) return porTotal;
    return a.tecnico.nombreCompleto.toLowerCase().compareTo(b.tecnico.nombreCompleto.toLowerCase());
  });
  return resumen;
}
