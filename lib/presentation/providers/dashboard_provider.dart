/// Indicadores de Inicio: cobros, órdenes activas, listas y atrasadas.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/utils/status_helper.dart';
import '../../data/models/orden_model.dart';
import '../../data/repositories/orden_repository.dart';
import 'repositorios_providers.dart';

class DashboardState {
  final bool isLoading;
  final double totalIngresos;

  /// Lo cobrado hoy, sumando los pagos registrados con fecha de hoy.
  final double ingresosHoy;
  final double cuentasPorCobrar;
  final int totalOrdenes;
  final int equiposReparados;
  final double ticketPromedio;
  final int activasCount;
  final int pendientesCount;
  final int listasCount;
  final List<OrdenModel> ordenesListasParaEntrega;

  /// Órdenes que siguen en el taller con la fecha prometida ya pasada,
  /// ordenadas de la más atrasada a la menos.
  final List<OrdenModel> ordenesVencidas;

  final Map<String, int> distribucionEstados;
  final Map<String, int> distribucionTiposEquipo;
  final String? errorMessage;

  DashboardState({
    this.isLoading = false,
    this.totalIngresos = 0.0,
    this.ingresosHoy = 0.0,
    this.cuentasPorCobrar = 0.0,
    this.totalOrdenes = 0,
    this.equiposReparados = 0,
    this.ticketPromedio = 0.0,
    this.activasCount = 0,
    this.pendientesCount = 0,
    this.listasCount = 0,
    this.ordenesListasParaEntrega = const [],
    this.ordenesVencidas = const [],
    this.distribucionEstados = const {},
    this.distribucionTiposEquipo = const {},
    this.errorMessage,
  });

  int get vencidasCount => ordenesVencidas.length;

  /// Retraso de la orden más atrasada, para el subtítulo de la tarjeta.
  int get diasMaximoRetraso =>
      ordenesVencidas.isEmpty ? 0 : ordenesVencidas.first.diasDeRetraso;

  DashboardState copyWith({
    bool? isLoading,
    double? totalIngresos,
    double? ingresosHoy,
    double? cuentasPorCobrar,
    int? totalOrdenes,
    int? equiposReparados,
    double? ticketPromedio,
    int? activasCount,
    int? pendientesCount,
    int? listasCount,
    List<OrdenModel>? ordenesListasParaEntrega,
    List<OrdenModel>? ordenesVencidas,
    Map<String, int>? distribucionEstados,
    Map<String, int>? distribucionTiposEquipo,
    String? errorMessage,
  }) {
    return DashboardState(
      isLoading: isLoading ?? this.isLoading,
      totalIngresos: totalIngresos ?? this.totalIngresos,
      ingresosHoy: ingresosHoy ?? this.ingresosHoy,
      cuentasPorCobrar: cuentasPorCobrar ?? this.cuentasPorCobrar,
      totalOrdenes: totalOrdenes ?? this.totalOrdenes,
      equiposReparados: equiposReparados ?? this.equiposReparados,
      ticketPromedio: ticketPromedio ?? this.ticketPromedio,
      activasCount: activasCount ?? this.activasCount,
      pendientesCount: pendientesCount ?? this.pendientesCount,
      listasCount: listasCount ?? this.listasCount,
      ordenesListasParaEntrega: ordenesListasParaEntrega ?? this.ordenesListasParaEntrega,
      ordenesVencidas: ordenesVencidas ?? this.ordenesVencidas,
      distribucionEstados: distribucionEstados ?? this.distribucionEstados,
      distribucionTiposEquipo: distribucionTiposEquipo ?? this.distribucionTiposEquipo,
      errorMessage: errorMessage,
    );
  }
}

class DashboardNotifier extends StateNotifier<DashboardState> {
  final OrdenRepository _ordenRepo;

  DashboardNotifier(this._ordenRepo) : super(DashboardState());

  Future<void> cargarDatos() async {
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      final todas = await _ordenRepo.listarOrdenes();

      // Cobrado es dinero que ya entró, es decir la suma de los pagos. Antes
      // esto sumaba lo facturado, que cuenta como ingreso una orden que el
      // cliente todavía no ha pagado.
      double cobrado = 0.0;
      double cobradoHoy = 0.0;
      double porCobrar = 0.0;
      final ahora = DateTime.now();
      double facturado = 0.0;
      int facturadas = 0;
      int reparados = 0;
      int pendientes = 0;
      int activas = 0;
      int listas = 0;

      final List<OrdenModel> listasEntrega = [];
      final List<OrdenModel> vencidas = [];
      final Map<String, int> estadosMap = {
        for (final estado in StatusHelper.todosLosEstados) estado: 0,
      };

      final Map<String, int> tiposMap = {};

      for (final o in todas) {
        final est = o.estado.toLowerCase();
        estadosMap[est] = (estadosMap[est] ?? 0) + 1;

        // Una orden cancelada no factura, no cobra y no se persigue.
        if (est != 'cancelado') {
          cobrado += o.totalPagado;
          porCobrar += o.saldoPendiente;
          for (final pago in o.pagos) {
            final fecha = DateTime.tryParse(pago.createdAt ?? '')?.toLocal();
            if (fecha != null &&
                fecha.year == ahora.year &&
                fecha.month == ahora.month &&
                fecha.day == ahora.day) {
              cobradoHoy += pago.monto;
            }
          }
          facturado += o.total;
          facturadas++;
        }

        if (est == 'entregado' || est == 'listo') {
          reparados++;
        }

        if (est == 'pendiente') pendientes++;
        if (est == 'listo') {
          listas++;
          listasEntrega.add(o);
        }
        if (!o.estaCerrada) activas++;

        if (o.estaVencida) vencidas.add(o);

        // Tipo equipo
        final tipo = o.equipo?.tipo.toLowerCase() ?? 'otro';
        tiposMap[tipo] = (tiposMap[tipo] ?? 0) + 1;
      }

      // La más atrasada primero, que es la que urge.
      vencidas.sort((a, b) => b.diasDeRetraso.compareTo(a.diasDeRetraso));

      // Las que esperan al cliente, la que más lleva esperando primero.
      listasEntrega.sort(
          (a, b) => b.diasEsperandoRecojo.compareTo(a.diasEsperandoRecojo));

      final ticketProm = facturadas > 0 ? (facturado / facturadas) : 0.0;

      state = state.copyWith(
        isLoading: false,
        totalIngresos: cobrado,
        ingresosHoy: cobradoHoy,
        cuentasPorCobrar: porCobrar,
        totalOrdenes: todas.length,
        equiposReparados: reparados,
        ticketPromedio: ticketProm,
        activasCount: activas,
        pendientesCount: pendientes,
        listasCount: listas,
        ordenesListasParaEntrega: listasEntrega,
        ordenesVencidas: vencidas,
        distribucionEstados: estadosMap,
        distribucionTiposEquipo: tiposMap,
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Error al cargar el inicio: ${mensajeDeError(e)}',
      );
    }
  }
}

final dashboardProvider = StateNotifierProvider<DashboardNotifier, DashboardState>((ref) {
  final ordenRepo = ref.watch(ordenRepositoryProvider);
  return DashboardNotifier(ordenRepo);
});
