/// Una orden abierta: cambiar su estado, corregirla y registrar pagos.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/utils/currency_formatter.dart';
import '../../core/utils/status_helper.dart';
import '../../core/utils/validacion_pago.dart';
import '../../data/models/orden_model.dart';
import '../../data/models/pago_model.dart';
import '../../data/models/servicio_catalogo_model.dart';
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

  Future<bool> actualizarEstado(String nuevoEstado) async {
    // La base lo vuelve a revisar con su disparador; aquí se avisa antes.
    final actual = state.orden?.estado;
    if (actual != null && !StatusHelper.puedeCambiar(actual, nuevoEstado)) {
      state = state.copyWith(
        errorMessage: StatusHelper.motivoCambioNoPermitido(actual, nuevoEstado),
      );
      return false;
    }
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

  /// Actualiza los servicios cotizados en una orden existente (en línea).
  Future<bool> actualizarServicios(List<ServicioCatalogoModel> seleccionados) async {
    final actuales = state.orden?.itemsServicio ?? const [];
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      await _ordenRepo.actualizarServiciosOrden(ordenId, actuales, seleccionados);
      await cargarOrden();
      state = state.copyWith(
        successMessage: 'Servicios actualizados',
        ultimoCambioEnCola: false,
      );
      return true;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Error al actualizar servicios: ${mensajeDeError(e, accion: 'editar los servicios')}',
      );
      return false;
    }
  }

  /// Registra un cobro de uno o dos métodos (pago mixto, p. ej. efectivo +
  /// Yape). Con Yape o Plin cada parte lleva su número de operación.
  Future<bool> registrarCobro(List<PartePago> partes, {String? nota}) async {
    // El tope lo pone también la base, pero avisar aquí evita el viaje. Sin
    // conexión, la orden en pantalla ya descuenta los cobros en cola.
    final saldo = state.orden?.saldoPendiente ?? 0;
    final problema = validarCobro(partes, saldo);
    if (problema != null) {
      state = state.copyWith(errorMessage: problema);
      return false;
    }

    final total = partes.fold<double>(0, (s, p) => s + p.monto);
    return _guardar(
      () => _ordenRepo.registrarCobro(
        ordenId: ordenId,
        partes: partes,
        nota: nota,
        numeroOrden: state.orden?.numeroOrden,
      ),
      exito: 'Pago de ${CurrencyFormatter.format(total)} registrado correctamente',
      error: 'Error al registrar pago',
    );
  }
}

final detalleOrdenProvider = StateNotifierProvider.family<DetalleOrdenNotifier, DetalleOrdenState, int>((ref, ordenId) {
  final ordenRepo = ref.watch(ordenRepositoryProvider);
  return DetalleOrdenNotifier(ordenRepo, ordenId);
});
