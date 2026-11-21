import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/offline/servicio_offline.dart';
import '../models/tecnico_model.dart';

class AuthRepository {
  final SupabaseClient _supabase;
  final ServicioOffline _offline;

  AuthRepository(SupabaseClient supabase, [ServicioOffline? offline])
      : _supabase = supabase,
        _offline = offline ?? ServicioOffline(supabase: supabase);

  User? get currentAuthUser => _supabase.auth.currentUser;
  Session? get currentSession => _supabase.auth.currentSession;
  bool get isAuthenticated => currentSession != null;

  Future<AuthResponse> login(String email, String password) async {
    return await _supabase.auth.signInWithPassword(
      email: email,
      password: password,
    );
  }

  /// El perfil del técnico que hay detrás del usuario autenticado.
  ///
  /// Sólo devuelve técnicos activos: dar de baja a alguien tiene que cerrarle
  /// la puerta, no sólo sacarlo del listado de la pantalla de configuración.
  ///
  /// Se guarda una copia para poder abrir la app sin internet. Sólo sirve
  /// para el mismo usuario, y si el servidor dice que ya no está activo la
  /// copia se borra, así que una baja surte efecto en cuanto haya conexión.
  Future<TecnicoModel?> obtenerPerfilTecnico(String authUserId) async {
    final json = await _offline.leer<Map<String, dynamic>?>(
      remoto: () async {
        final response = await _supabase
            .from('tecnico')
            .select()
            .eq('auth_user_id', authUserId)
            .eq('activo', true)
            .maybeSingle()
            .retry(enabled: false);
        await _offline.guardarCopia(CopiaLocal.perfil, response);
        return response;
      },
      local: () async {
        final copia = await _offline.leerCopia(CopiaLocal.perfil);
        if (copia is Map && copia['auth_user_id'] == authUserId) {
          return Map<String, dynamic>.from(copia);
        }
        return null;
      },
    );

    return json == null ? null : TecnicoModel.fromJson(json);
  }

  Future<void> logout() async {
    await _supabase.auth.signOut();
  }
}
