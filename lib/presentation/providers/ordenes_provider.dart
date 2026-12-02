/// Lista de órdenes con sus filtros por estado, atraso y texto.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/orden_model.dart';
import '../../data/repositories/orden_repository.dart';
import 'repositorios_providers.dart';

class OrdenesState {
  final bool isLoading;
  final List<OrdenModel> todasLasOrdenes;
  final List<OrdenModel> ordenesFiltradas;
  final String? filtroEstado; // null = Todas, 'pendiente', 'en_progreso', 'listo'
  final String busqueda;

  /// Deja sólo las órdenes con la fecha prometida pasada. Lo activa el panel
  /// al tocar la tarjeta de atrasadas; los chips de estado lo apagan.
  final bool soloVencidas;

  final String? errorMessage;

  OrdenesState({
    this.isLoading = false,
    this.todasLasOrdenes = const [],
    this.ordenesFiltradas = const [],
    this.filtroEstado,
    this.busqueda = '',
    this.soloVencidas = false,
    this.errorMessage,
  });

  int get pendientesCount =>
      todasLasOrdenes.where((o) => o.estado.toLowerCase() == 'pendiente').length;
  int get enProgresoCount =>
      todasLasOrdenes.where((o) => o.estado.toLowerCase() == 'en_progreso').length;
  int get listasCount =>
      todasLasOrdenes.where((o) => o.estado.toLowerCase() == 'listo').length;

  OrdenesState copyWith({
    bool? isLoading,
    List<OrdenModel>? todasLasOrdenes,
    List<OrdenModel>? ordenesFiltradas,
    String? filtroEstado,
    bool clearFiltroEstado = false,
    String? busqueda,
    bool? soloVencidas,
    String? errorMessage,
  }) {
    return OrdenesState(
      isLoading: isLoading ?? this.isLoading,
      todasLasOrdenes: todasLasOrdenes ?? this.todasLasOrdenes,
      ordenesFiltradas: ordenesFiltradas ?? this.ordenesFiltradas,
      filtroEstado: clearFiltroEstado ? null : (filtroEstado ?? this.filtroEstado),
      busqueda: busqueda ?? this.busqueda,
      soloVencidas: soloVencidas ?? this.soloVencidas,
      errorMessage: errorMessage,
    );
  }
}

class OrdenesNotifier extends StateNotifier<OrdenesState> {
  final OrdenRepository _ordenRepo;

  OrdenesNotifier(this._ordenRepo) : super(OrdenesState());

  Future<void> cargarOrdenes() async {
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      final ordenes = await _ordenRepo.listarOrdenes();
      state = state.copyWith(
        isLoading: false,
        todasLasOrdenes: ordenes,
      );
      _aplicarFiltros();
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Error al cargar órdenes: ${mensajeDeError(e)}',
      );
    }
  }

  void setFiltroEstado(String? estado) {
    // Elegir un estado a mano descarta el filtro de atrasadas, para que los
    // chips de la pantalla siempre digan la verdad sobre lo que se ve.
    if (estado == null) {
      state = state.copyWith(clearFiltroEstado: true, soloVencidas: false);
    } else {
      state = state.copyWith(filtroEstado: estado, soloVencidas: false);
    }
    _aplicarFiltros();
  }

  /// Muestra únicamente las órdenes atrasadas, sin filtro de estado.
  void setSoloVencidas() {
    // No se toca la búsqueda: el campo de texto de la pantalla seguiría
    // mostrando lo escrito y el filtro dejaría de coincidir con lo que se ve.
    state = state.copyWith(clearFiltroEstado: true, soloVencidas: true);
    _aplicarFiltros();
  }

  void setBusqueda(String texto) {
    state = state.copyWith(busqueda: texto.trim().toLowerCase());
    _aplicarFiltros();
  }

  void _aplicarFiltros() {
    var lista = List<OrdenModel>.from(state.todasLasOrdenes);

    // Filtro por estado
    if (state.filtroEstado != null && state.filtroEstado!.isNotEmpty) {
      final filtro = state.filtroEstado!.toLowerCase();
      lista = lista.where((o) => o.estado.toLowerCase() == filtro).toList();
    }

    // Filtro de atrasadas, la más vencida primero
    if (state.soloVencidas) {
      lista = lista.where((o) => o.estaVencida).toList()
        ..sort((a, b) => b.diasDeRetraso.compareTo(a.diasDeRetraso));
    }

    // Filtro por texto
    if (state.busqueda.isNotEmpty) {
      final query = state.busqueda;
      lista = lista.where((o) {
        // El teléfono y el documento van incluidos porque en mostrador el
        // cliente los da antes que el número de orden.
        final campos = [
          o.numeroOrden ?? '',
          '${o.id}',
          o.cliente?.nombreCompleto ?? '',
          o.cliente?.telefono ?? '',
          o.cliente?.dni ?? '',
          o.equipo?.marca ?? '',
          o.equipo?.modelo ?? '',
          o.equipo?.numeroSerie ?? '',
        ];
        return campos.any((campo) => campo.toLowerCase().contains(query));
      }).toList();
    }

    state = state.copyWith(ordenesFiltradas: lista);
  }
}

final ordenesProvider = StateNotifierProvider<OrdenesNotifier, OrdenesState>((ref) {
  final ordenRepo = ref.watch(ordenRepositoryProvider);
  return OrdenesNotifier(ordenRepo);
});
