import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/offline/servicio_offline.dart';
import '../models/servicio_catalogo_model.dart';

class ServicioRepository {
  final SupabaseClient _supabase;
  final ServicioOffline _offline;

  ServicioRepository(SupabaseClient supabase, [ServicioOffline? offline])
      : _supabase = supabase,
        _offline = offline ?? ServicioOffline(supabase: supabase);

  /// La copia guarda sólo los servicios activos, que son los que se ofrecen
  /// al crear o cobrar una orden.
  Future<List<ServicioCatalogoModel>?> _copia() async {
    final copia = await _offline.leerCopia(CopiaLocal.servicios);
    if (copia is! List) return null;
    return [
      for (final s in copia)
        if (s is Map) ServicioCatalogoModel.fromJson(Map<String, dynamic>.from(s)),
    ];
  }

  Future<List<ServicioCatalogoModel>> listarServicios({
    bool soloActivos = true,
  }) {
    return _offline.leer(
      remoto: () async {
        var query = _supabase.from('servicio_catalogo').select();

        if (soloActivos) {
          query = query.eq('activo', true);
        }

        final List<dynamic> response =
            await query.order('nombre', ascending: true).retry(enabled: false);
        if (soloActivos) await _offline.guardarCopia(CopiaLocal.servicios, response);

        return response
            .map((json) => ServicioCatalogoModel.fromJson(json as Map<String, dynamic>))
            .toList();
      },
      local: _copia,
    );
  }

  Future<List<ServicioCatalogoModel>> listarPorCategoria(String categoria) {
    return _offline.leer(
      remoto: () async {
        final List<dynamic> response = await _supabase
            .from('servicio_catalogo')
            .select()
            .eq('categoria', categoria)
            .eq('activo', true)
            .order('nombre', ascending: true)
            .retry(enabled: false);

        return response
            .map((json) => ServicioCatalogoModel.fromJson(json as Map<String, dynamic>))
            .toList();
      },
      local: () async =>
          (await _copia())?.where((s) => s.categoria == categoria).toList(),
    );
  }

  // Editar el catálogo es tarea del administrador y necesita internet.

  static bool _faltaColumnaTipoEquipo(Object e) {
    if (e is! PostgrestException) return false;
    return e.code == 'PGRST204' || e.message.contains('tipo_equipo');
  }

  Future<ServicioCatalogoModel> crearServicio(Map<String, dynamic> datos) async {
    try {
      final response = await _offline.soloEnLinea(
        () => _supabase.from('servicio_catalogo').insert(datos).select().single(),
      );
      return ServicioCatalogoModel.fromJson(response);
    } catch (e) {
      if (!datos.containsKey('tipo_equipo') || !_faltaColumnaTipoEquipo(e)) rethrow;
      final sinTipo = Map<String, dynamic>.from(datos)..remove('tipo_equipo');
      final response = await _offline.soloEnLinea(
        () => _supabase.from('servicio_catalogo').insert(sinTipo).select().single(),
      );
      return ServicioCatalogoModel.fromJson(response);
    }
  }

  Future<ServicioCatalogoModel> actualizarServicio(
    int id,
    Map<String, dynamic> datos,
  ) async {
    try {
      final response = await _offline.soloEnLinea(
        () => _supabase
            .from('servicio_catalogo')
            .update(datos)
            .eq('id', id)
            .select()
            .single(),
      );
      return ServicioCatalogoModel.fromJson(response);
    } catch (e) {
      if (!datos.containsKey('tipo_equipo') || !_faltaColumnaTipoEquipo(e)) rethrow;
      final sinTipo = Map<String, dynamic>.from(datos)..remove('tipo_equipo');
      final response = await _offline.soloEnLinea(
        () => _supabase
            .from('servicio_catalogo')
            .update(sinTipo)
            .eq('id', id)
            .select()
            .single(),
      );
      return ServicioCatalogoModel.fromJson(response);
    }
  }

  Future<void> eliminarServicio(int id) async {
    await _offline.soloEnLinea(
      () => _supabase.from('servicio_catalogo').delete().eq('id', id),
    );
  }
}
