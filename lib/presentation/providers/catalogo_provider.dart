/// Catálogo de servicios y repuestos, con su búsqueda y categorías.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/servicio_catalogo_model.dart';
import '../../data/repositories/servicio_repository.dart';
import 'repositorios_providers.dart';

class CatalogoState {
  final bool isLoading;
  final List<ServicioCatalogoModel> todosLosServicios;
  final List<ServicioCatalogoModel> serviciosFiltrados;
  final String? categoriaFiltro;
  final String busqueda;
  final String? errorMessage;
  final String? successMessage;

  CatalogoState({
    this.isLoading = false,
    this.todosLosServicios = const [],
    this.serviciosFiltrados = const [],
    this.categoriaFiltro,
    this.busqueda = '',
    this.errorMessage,
    this.successMessage,
  });

  CatalogoState copyWith({
    bool? isLoading,
    List<ServicioCatalogoModel>? todosLosServicios,
    List<ServicioCatalogoModel>? serviciosFiltrados,
    String? categoriaFiltro,
    bool clearCategoriaFiltro = false,
    String? busqueda,
    String? errorMessage,
    String? successMessage,
  }) {
    return CatalogoState(
      isLoading: isLoading ?? this.isLoading,
      todosLosServicios: todosLosServicios ?? this.todosLosServicios,
      serviciosFiltrados: serviciosFiltrados ?? this.serviciosFiltrados,
      categoriaFiltro: clearCategoriaFiltro ? null : (categoriaFiltro ?? this.categoriaFiltro),
      busqueda: busqueda ?? this.busqueda,
      errorMessage: errorMessage,
      successMessage: successMessage,
    );
  }
}

class CatalogoNotifier extends StateNotifier<CatalogoState> {
  final ServicioRepository _servicioRepo;

  CatalogoNotifier(this._servicioRepo) : super(CatalogoState());

  Future<void> cargarServicios() async {
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      final servicios = await _servicioRepo.listarServicios();
      state = state.copyWith(
        isLoading: false,
        todosLosServicios: servicios,
      );
      _aplicarFiltros();
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Error al cargar catálogo: ${mensajeDeError(e)}',
      );
    }
  }

  void setCategoria(String? categoria) {
    if (categoria == null) {
      state = state.copyWith(clearCategoriaFiltro: true);
    } else {
      state = state.copyWith(categoriaFiltro: categoria);
    }
    _aplicarFiltros();
  }

  void setBusqueda(String texto) {
    state = state.copyWith(busqueda: texto.trim().toLowerCase());
    _aplicarFiltros();
  }

  void _aplicarFiltros() {
    var lista = List<ServicioCatalogoModel>.from(state.todosLosServicios);

    if (state.categoriaFiltro != null && state.categoriaFiltro!.isNotEmpty) {
      lista = lista.where((s) => s.categoria == state.categoriaFiltro).toList();
    }

    if (state.busqueda.isNotEmpty) {
      final query = state.busqueda;
      lista = lista.where((s) {
        return s.nombre.toLowerCase().contains(query) ||
            (s.descripcion?.toLowerCase().contains(query) ?? false);
      }).toList();
    }

    state = state.copyWith(serviciosFiltrados: lista);
  }

  /// Crea el servicio y recarga el catálogo. Devuelve el servicio creado, o
  /// null si no se pudo (el motivo queda en errorMessage).
  Future<ServicioCatalogoModel?> agregarServicio(Map<String, dynamic> datos) async {
    state = state.copyWith(isLoading: true);
    try {
      datos['activo'] = true;
      final creado = await _servicioRepo.crearServicio(datos);
      await cargarServicios();
      state = state.copyWith(successMessage: 'Servicio agregado exitosamente');
      return creado;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Error al agregar servicio: ${mensajeDeError(e, accion: 'editar el catálogo')}',
      );
      return null;
    }
  }

  Future<bool> actualizarServicio(int id, Map<String, dynamic> datos) async {
    state = state.copyWith(isLoading: true);
    try {
      await _servicioRepo.actualizarServicio(id, datos);
      await cargarServicios();
      state = state.copyWith(successMessage: 'Servicio actualizado exitosamente');
      return true;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Error al actualizar servicio: ${mensajeDeError(e, accion: 'editar el catálogo')}',
      );
      return false;
    }
  }

  Future<bool> eliminarServicio(int id) async {
    state = state.copyWith(isLoading: true);
    try {
      await _servicioRepo.eliminarServicio(id);
      await cargarServicios();
      state = state.copyWith(successMessage: 'Servicio eliminado correctamente');
      return true;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Error al eliminar servicio: ${mensajeDeError(e, accion: 'editar el catálogo')}',
      );
      return false;
    }
  }
}

final catalogoProvider = StateNotifierProvider<CatalogoNotifier, CatalogoState>((ref) {
  final servicioRepo = ref.watch(servicioRepositoryProvider);
  return CatalogoNotifier(servicioRepo);
});
