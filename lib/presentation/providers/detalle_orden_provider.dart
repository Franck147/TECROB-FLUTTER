/// Una orden abierta: cambiar su estado, corregirla y registrar pagos.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/utils/currency_formatter.dart';
import '../../data/models/orden_model.dart';
import '../../data/repositories/orden_repository.dart';
import 'repositorios_providers.dart';

class DetalleOrdenState {
  final bool isLoading;
  final OrdenModel? orden;
  final String? errorMessage;
  final String? successMessage;

  /// El último cambio quedó guardado en el equipo, sin conexión, y se subirá
  /// cuando vuelva internet.
  final bool ultimoCambioEnCola;

  DetalleOrdenState({
    this.isLoading = false,
    this.orden,
    this.errorMessage,
    this.successMessage,
    this.ultimoCambioEnCola = false,
  });

  DetalleOrdenState copyWith({
    bool? isLoading,
    OrdenModel? orden,
    String? errorMessage,
    String? successMessage,
    bool? ultimoCambioEnCola,
  }) {
    return DetalleOrdenState(
      isLoading: isLoading ?? this.isLoading,
      orden: orden ?? this.orden,
      errorMessage: errorMessage,
      successMessage: successMessage,
      ultimoCambioEnCola: ultimoCambioEnCola ?? this.ultimoCambioEnCola,
    );
  }
}

class DetalleOrdenNotifier extends StateNotifier<DetalleOrdenState> {
  final OrdenRepository _ordenRepo;
  final int ordenId;

  DetalleOrdenNotifier(this._ordenRepo, this.ordenId)
      : super(DetalleOrdenState()) {
    cargarOrden();
  }

  /// Texto que se agrega a los avisos de éxito cuando el cambio quedó en cola.
  static const avisoSinConexion = ' · Sin conexión: se subirá al volver internet';

  Future<void> cargarOrden() async {
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      final orden = await _ordenRepo.obtenerOrdenPorId(ordenId);
      state = state.copyWith(isLoading: false, orden: orden);
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Error al cargar orden #$ordenId: ${mensajeDeError(e)}',
      );
    }
  }

  /// Corre un cambio, recarga la orden (del servidor o de la copia, que ya
  /// lo tiene aplicado) y deja dicho si quedó en cola.
  Future<bool> _guardar(
    Future<Guardado> Function() cambio, {
    required String exito,
    required String error,
  }) async {
    state = state.copyWith(isLoading: true);
    try {
      final guardado = await cambio();
      await cargarOrden();
      final enCola = guardado == Guardado.enCola;
      state = state.copyWith(
        successMessage: enCola ? '$exito$avisoSinConexion' : exito,
        ultimoCambioEnCola: enCola,
      );
      return true;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: '$error: ${mensajeDeError(e)}',
      );
      return false;
    }
  }

  Future<bool> actualizarEstado(String nuevoEstado) {
    return _guardar(
      () => _ordenRepo.actualizarEstado(
        ordenId,
        nuevoEstado,
        estadoPrevio: state.orden?.estado,
        numeroOrden: state.orden?.numeroOrden,
      ),
      exito: 'Estado actualizado correctamente',
      error: 'Error al actualizar estado',
    );
  }

  /// Corrige datos comerciales de la orden: prioridad, plazo, descuento y
  /// observaciones. Los importes los recalcula la base al guardar.
  Future<bool> actualizarOrden(Map<String, dynamic> cambios) {
    return _guardar(
      () => _ordenRepo.actualizarOrden(
        ordenId,
        cambios,
        numeroOrden: state.orden?.numeroOrden,
      ),
      exito: 'Orden actualizada',
      error: 'Error al actualizar la orden',
    );
  }

  Future<bool> registrarPago({
    required double monto,
    required String metodo,
    String? nota,
  }) async {
    // El tope lo pone también la base, pero avisar aquí evita el viaje. Sin
    // conexión, la orden en pantalla ya descuenta los cobros en cola.
    final saldo = state.orden?.saldoPendiente ?? 0;
    if (monto > saldo + 0.01) {
      state = state.copyWith(
        errorMessage: 'El cobro supera el saldo pendiente de la orden',
      );
      return false;
    }

    return _guardar(
      () => _ordenRepo.registrarPago(
        ordenId: ordenId,
        monto: monto,
        metodo: metodo,
        nota: nota,
        numeroOrden: state.orden?.numeroOrden,
      ),
      exito: 'Pago de ${CurrencyFormatter.format(monto)} registrado correctamente',
      error: 'Error al registrar pago',
    );
  }
}

final detalleOrdenProvider = StateNotifierProvider.family<DetalleOrdenNotifier, DetalleOrdenState, int>((ref, ordenId) {
  final ordenRepo = ref.watch(ordenRepositoryProvider);
  return DetalleOrdenNotifier(ordenRepo, ordenId);
});
