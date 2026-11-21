/// Sesión del usuario: restaurarla al abrir, iniciar y cerrar sesión.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/tecnico_model.dart';
import '../../data/repositories/auth_repository.dart';
import 'repositorios_providers.dart';

class AuthState {
  /// Hay una llamada de inicio de sesión en curso. Sólo afecta al formulario.
  final bool isLoading;

  /// Se está comprobando la sesión guardada al abrir la app.
  ///
  /// Va aparte de [isLoading] porque la app sustituye la pantalla entera
  /// mientras dura. Si lo hiciera también durante el login, destruiría la
  /// pantalla de acceso a mitad de la llamada y el error nunca llegaría a
  /// mostrarse: el usuario sólo vería el formulario reaparecer vacío.
  final bool restaurandoSesion;
  final bool isAuthenticated;
  final TecnicoModel? tecnico;
  final String? errorMessage;

  AuthState({
    this.isLoading = false,
    this.restaurandoSesion = false,
    this.isAuthenticated = false,
    this.tecnico,
    this.errorMessage,
  });

  AuthState copyWith({
    bool? isLoading,
    bool? restaurandoSesion,
    bool? isAuthenticated,
    TecnicoModel? tecnico,
    String? errorMessage,
  }) {
    return AuthState(
      isLoading: isLoading ?? this.isLoading,
      restaurandoSesion: restaurandoSesion ?? this.restaurandoSesion,
      isAuthenticated: isAuthenticated ?? this.isAuthenticated,
      tecnico: tecnico ?? this.tecnico,
      errorMessage: errorMessage,
    );
  }
}

class AuthNotifier extends StateNotifier<AuthState> {
  final AuthRepository _authRepo;
  final ServicioOffline _offline;

  AuthNotifier(this._authRepo, [ServicioOffline? offline])
      : _offline = offline ?? ServicioOffline(),
        super(AuthState()) {
    checkInitialSession();
  }

  Future<void> checkInitialSession() async {
    final user = _authRepo.currentAuthUser;
    if (user != null) {
      state = state.copyWith(restaurandoSesion: true);
      try {
        final perfil = await _authRepo.obtenerPerfilTecnico(user.id);
        if (perfil != null) {
          state = state.copyWith(
            restaurandoSesion: false,
            isAuthenticated: true,
            tecnico: perfil,
          );
          return;
        }
      } catch (e) {
        debugPrint('Error al restaurar sesión: $e');
      }
    }
    state = state.copyWith(restaurandoSesion: false, isAuthenticated: false);
  }

  /// Inicia sesión.
  ///
  /// Con [soloAdministrador] la cuenta tiene que ser de administrador: es lo
  /// que pide la pestaña "Administrador" de la pantalla de acceso. Un
  /// administrador puede entrar también por la pestaña "Técnico".
  Future<bool> login(
    String email,
    String password, {
    bool soloAdministrador = false,
  }) async {
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      final response = await _authRepo.login(email.trim(), password.trim());
      if (response.user != null) {
        final perfil = await _authRepo.obtenerPerfilTecnico(response.user!.id);
        if (perfil != null && soloAdministrador && !perfil.esAdmin) {
          try {
            await _authRepo.logout();
          } catch (e) {
            debugPrint('Aviso: no se pudo cerrar la sesión rechazada: $e');
          }
          state = state.copyWith(
            isLoading: false,
            errorMessage: 'Esta cuenta es de técnico. Elige «Técnico» para ingresar.',
          );
          return false;
        }
        if (perfil != null) {
          state = state.copyWith(
            isLoading: false,
            isAuthenticated: true,
            tecnico: perfil,
          );
          return true;
        } else {
          state = state.copyWith(
            isLoading: false,
            errorMessage: 'No se encontró el perfil de técnico asociado.',
          );
          return false;
        }
      }
      state = state.copyWith(isLoading: false, errorMessage: 'Error de autenticación.');
      return false;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: e.toString().contains('Invalid login credentials')
            ? 'Credenciales incorrectas. Verifica tu email y contraseña.'
            : 'Error al iniciar sesión: ${e.toString()}',
      );
      return false;
    }
  }

  /// Cierra la sesión y borra del equipo la copia de datos y los cambios que
  /// no se subieron: el próximo usuario no debe verlos ni heredarlos. La
  /// pantalla avisa antes si hay cambios pendientes.
  Future<void> logout() async {
    try {
      await _authRepo.logout();
    } catch (e) {
      // Sin conexión el servidor no se entera, pero la sesión del equipo
      // igual se cierra.
      debugPrint('Aviso al cerrar sesión: $e');
    }
    await _offline.borrarTodo();
    state = AuthState();
  }
}

final authProvider = StateNotifierProvider<AuthNotifier, AuthState>((ref) {
  final authRepo = ref.watch(authRepositoryProvider);
  return AuthNotifier(authRepo, ref.watch(servicioOfflineProvider.notifier));
});
