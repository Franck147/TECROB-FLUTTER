import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/cliente_model.dart';
import '../../data/repositories/cliente_repository.dart';
import 'app_providers.dart';

/// Directorio de clientes de la pestaña "Clientes".
class ClientesState {
  final bool isLoading;
  final bool cargado;
  final List<ClienteModel> clientes;
  final String? errorMessage;

  const ClientesState({
    this.isLoading = false,
    this.cargado = false,
    this.clientes = const [],
    this.errorMessage,
  });

  ClientesState copyWith({
    bool? isLoading,
    bool? cargado,
    List<ClienteModel>? clientes,
    String? errorMessage,
  }) {
    return ClientesState(
      isLoading: isLoading ?? this.isLoading,
      cargado: cargado ?? this.cargado,
      clientes: clientes ?? this.clientes,
      errorMessage: errorMessage,
    );
  }
}

class ClientesNotifier extends StateNotifier<ClientesState> {
  final ClienteRepository _repo;

  ClientesNotifier(this._repo) : super(const ClientesState());

  Future<void> cargar() async {
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      final lista = await _repo.listarClientes();
      state = state.copyWith(isLoading: false, cargado: true, clientes: lista);
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        cargado: true,
        errorMessage: 'No se pudo cargar la lista de clientes: $e',
      );
    }
  }

  /// Crea un cliente y lo deja en la lista. Devuelve null si falla.
  Future<ClienteModel?> crear(Map<String, dynamic> datos) async {
    try {
      final nuevo = await _repo.crearCliente(datos);
      final lista = [...state.clientes, nuevo]
        ..sort((a, b) => a.nombreCompleto.toLowerCase().compareTo(b.nombreCompleto.toLowerCase()));
      state = state.copyWith(clientes: lista);
      return nuevo;
    } catch (e) {
      state = state.copyWith(errorMessage: 'No se pudo crear el cliente: $e');
      return null;
    }
  }

  /// Corrige los datos de contacto de un cliente.
  Future<bool> actualizar(ClienteModel cliente, Map<String, dynamic> datos) async {
    try {
      await _repo.actualizarCliente(cliente.id, datos);
      // Se arma entero y no con copyWith: un campo vaciado llega como null y
      // copyWith conservaría el valor anterior.
      final actualizado = ClienteModel(
        id: cliente.id,
        nombre: datos['nombre'] as String? ?? cliente.nombre,
        apellido: datos['apellido'] as String?,
        dni: datos['dni'] as String?,
        telefono: datos['telefono'] as String?,
        email: datos['email'] as String?,
        direccion: cliente.direccion,
        createdAt: cliente.createdAt,
      );
      state = state.copyWith(
        clientes: [
          for (final c in state.clientes) c.id == cliente.id ? actualizado : c,
        ],
      );
      return true;
    } catch (e) {
      state = state.copyWith(errorMessage: 'No se pudo actualizar el cliente: $e');
      return false;
    }
  }
}

final clientesProvider = StateNotifierProvider<ClientesNotifier, ClientesState>((ref) {
  return ClientesNotifier(ref.watch(clienteRepositoryProvider));
});
