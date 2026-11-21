/// Equipo del taller: listar, crear y desactivar técnicos.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/tecnico_model.dart';
import '../../data/repositories/tecnico_repository.dart';
import 'repositorios_providers.dart';

class ConfiguracionState {
  final bool isLoading;
  final List<TecnicoModel> tecnicos;
  final String? errorMessage;
  final String? successMessage;

  ConfiguracionState({
    this.isLoading = false,
    this.tecnicos = const [],
    this.errorMessage,
    this.successMessage,
  });

  ConfiguracionState copyWith({
    bool? isLoading,
    List<TecnicoModel>? tecnicos,
    String? errorMessage,
    String? successMessage,
  }) {
    return ConfiguracionState(
      isLoading: isLoading ?? this.isLoading,
      tecnicos: tecnicos ?? this.tecnicos,
      errorMessage: errorMessage,
      successMessage: successMessage,
    );
  }
}

class ConfiguracionNotifier extends StateNotifier<ConfiguracionState> {
  final TecnicoRepository _tecnicoRepo;

  ConfiguracionNotifier(this._tecnicoRepo) : super(ConfiguracionState());

  Future<void> cargarTecnicos() async {
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      final lista = await _tecnicoRepo.listarTecnicos();
      state = state.copyWith(isLoading: false, tecnicos: lista);
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Error al cargar técnicos: ${mensajeDeError(e)}',
      );
    }
  }

  Future<bool> crearTecnico({
    required String nombre,
    required String apellido,
    required String email,
    required String password,
    required String rol,
  }) async {
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      final authRes = await _tecnicoRepo.registrarUsuarioAuth(email, password);
      final authUserId = authRes.user?.id;

      if (authUserId == null) {
        state = state.copyWith(
          isLoading: false,
          errorMessage: 'No se pudo crear la cuenta de usuario Auth.',
        );
        return false;
      }

      await _tecnicoRepo.crearTecnico({
        'auth_user_id': authUserId,
        'nombre': nombre,
        'apellido': apellido,
        'email': email,
        'rol': rol,
        'activo': true,
      });

      await cargarTecnicos();
      state = state.copyWith(successMessage: 'Técnico creado con éxito.');
      return true;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Error al crear técnico: ${mensajeDeError(e, accion: 'crear un técnico')}',
      );
      return false;
    }
  }

  Future<bool> desactivarTecnico(int id) async {
    state = state.copyWith(isLoading: true);
    try {
      await _tecnicoRepo.desactivarTecnico(id);
      await cargarTecnicos();
      state = state.copyWith(successMessage: 'Técnico desactivado con éxito.');
      return true;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Error al desactivar técnico: ${mensajeDeError(e, accion: 'desactivar un técnico')}',
      );
      return false;
    }
  }
}

final configuracionProvider = StateNotifierProvider<ConfiguracionNotifier, ConfiguracionState>((ref) {
  final tecnicoRepo = ref.watch(tecnicoRepositoryProvider);
  return ConfiguracionNotifier(tecnicoRepo);
});
