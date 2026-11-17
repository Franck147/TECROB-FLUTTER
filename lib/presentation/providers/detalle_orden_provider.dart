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

  DetalleOrdenState({
    this.isLoading = false,
    this.orden,
    this.errorMessage,
    this.successMessage,
  });

  DetalleOrdenState copyWith({
    bool? isLoading,
    OrdenModel? orden,
    String? errorMessage,
    String? successMessage,
  }) {
    return DetalleOrdenState(
      isLoading: isLoading ?? this.isLoading,
      orden: orden ?? this.orden,
      errorMessage: errorMessage,
      successMessage: successMessage,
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

  Future<void> cargarOrden() async {
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      final orden = await _ordenRepo.obtenerOrdenPorId(ordenId);
      state = state.copyWith(isLoading: false, orden: orden);
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Error al cargar orden #$ordenId: $e',
      );
    }
  }

  Future<bool> actualizarEstado(String nuevoEstado) async {
    state = state.copyWith(isLoading: true);
    try {
      await _ordenRepo.actualizarEstado(ordenId, nuevoEstado);
      await cargarOrden();
      state = state.copyWith(
        successMessage: 'Estado actualizado correctamente',
      );
      return true;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Error al actualizar estado: $e',
      );
      return false;
    }
  }

  /// Corrige datos comerciales de la orden: prioridad, plazo, descuento y
  /// observaciones. Los importes los recalcula la base al guardar.
  Future<bool> actualizarOrden(Map<String, dynamic> cambios) async {
    state = state.copyWith(isLoading: true);
    try {
      await _ordenRepo.actualizarOrden(ordenId, cambios);
      await cargarOrden();
      state = state.copyWith(successMessage: 'Orden actualizada');
      return true;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Error al actualizar la orden: $e',
      );
      return false;
    }
  }

  Future<bool> registrarPago({
    required double monto,
    required String metodo,
    String? nota,
  }) async {
    state = state.copyWith(isLoading: true);
    try {
      // El tope lo pone también la base, pero avisar aquí evita el viaje.
      final saldo = state.orden?.saldoPendiente ?? 0;
      if (monto > saldo + 0.01) {
        state = state.copyWith(
          isLoading: false,
          errorMessage: 'El cobro supera el saldo pendiente de la orden',
        );
        return false;
      }

      await _ordenRepo.registrarPago(
        ordenId: ordenId,
        monto: monto,
        metodo: metodo,
        nota: nota,
      );
      await cargarOrden();
      state = state.copyWith(
        successMessage: 'Pago de ${CurrencyFormatter.format(monto)} registrado correctamente',
      );
      return true;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Error al registrar pago: $e',
      );
      return false;
    }
  }
}

final detalleOrdenProvider = StateNotifierProvider.family<DetalleOrdenNotifier, DetalleOrdenState, int>((ref, ordenId) {
  final ordenRepo = ref.watch(ordenRepositoryProvider);
  return DetalleOrdenNotifier(ordenRepo, ordenId);
});
