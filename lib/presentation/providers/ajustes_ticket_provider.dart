/// Ajustes del ticket y los stickers: los carga al entrar a la app y los
/// guarda cuando el administrador los cambia.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/ajustes_ticket_model.dart';
import '../../data/repositories/ajustes_repository.dart';
import 'repositorios_providers.dart';

class AjustesTicketState {
  final AjustesTicket ajustes;
  final bool cargando;
  final bool guardando;
  final String? error;

  const AjustesTicketState({
    this.ajustes = AjustesTicket.porDefecto,
    this.cargando = false,
    this.guardando = false,
    this.error,
  });

  AjustesTicketState copyWith({
    AjustesTicket? ajustes,
    bool? cargando,
    bool? guardando,
    String? error,
  }) {
    return AjustesTicketState(
      ajustes: ajustes ?? this.ajustes,
      cargando: cargando ?? this.cargando,
      guardando: guardando ?? this.guardando,
      error: error,
    );
  }
}

class AjustesTicketNotifier extends StateNotifier<AjustesTicketState> {
  /// Se pide recién al usarlo, dentro del try: así una base sin configurar
  /// (o una prueba sin Supabase) deja los ajustes de fábrica en vez de fallar.
  final AjustesRepository Function() _repo;

  AjustesTicketNotifier(this._repo)
      : super(AjustesTicketState(ajustes: AjustesTicket.vigentes.value));

  Future<void> cargar() async {
    state = state.copyWith(cargando: true);
    try {
      final ajustes = await _repo().leerTicket();
      AjustesTicket.vigentes.value = ajustes;
      if (mounted) state = state.copyWith(ajustes: ajustes, cargando: false);
    } catch (e) {
      // Se imprime con lo último que se tenía (o lo de fábrica).
      if (mounted) {
        state = state.copyWith(
          cargando: false,
          error: 'No se pudieron leer los ajustes del ticket: ${mensajeDeError(e)}',
        );
      }
    }
  }

  /// Guarda en la base. Devuelve false y deja el motivo en [AjustesTicketState.error]
  /// si no se pudo (sin internet, sin permiso o sin la migración db/12).
  Future<bool> guardar(AjustesTicket ajustes) async {
    state = state.copyWith(guardando: true);
    try {
      await _repo().guardarTicket(ajustes);
      AjustesTicket.vigentes.value = ajustes;
      if (mounted) state = state.copyWith(ajustes: ajustes, guardando: false);
      return true;
    } catch (e) {
      if (mounted) {
        state = state.copyWith(
          guardando: false,
          error: 'No se pudieron guardar los ajustes: '
              '${mensajeDeError(e, accion: 'guardar los ajustes del ticket')}',
        );
      }
      return false;
    }
  }
}

final ajustesTicketProvider =
    StateNotifierProvider<AjustesTicketNotifier, AjustesTicketState>((ref) {
  return AjustesTicketNotifier(() => ref.read(ajustesRepositoryProvider));
});
