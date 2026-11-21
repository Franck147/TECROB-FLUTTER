import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/constants/app_constants.dart';
import '../../core/offline/servicio_offline.dart';
import '../models/tecnico_model.dart';

class TecnicoRepository {
  final SupabaseClient _supabase;
  final ServicioOffline _offline;

  TecnicoRepository(SupabaseClient supabase, [ServicioOffline? offline])
      : _supabase = supabase,
        _offline = offline ?? ServicioOffline(supabase: supabase);

  Future<List<TecnicoModel>> listarTecnicos() {
    return _offline.leer(
      remoto: () async {
        final List<dynamic> response = await _supabase
            .from('tecnico')
            .select()
            .eq('activo', true)
            .order('nombre', ascending: true)
            .retry(enabled: false);
        await _offline.guardarCopia(CopiaLocal.tecnicos, response);

        return response
            .map((json) => TecnicoModel.fromJson(json as Map<String, dynamic>))
            .toList();
      },
      local: () async {
        final copia = await _offline.leerCopia(CopiaLocal.tecnicos);
        if (copia is! List) return null;
        return [
          for (final t in copia)
            if (t is Map) TecnicoModel.fromJson(Map<String, dynamic>.from(t)),
        ];
      },
    );
  }

  /// Crea la cuenta de acceso de un técnico nuevo.
  ///
  /// Se hace con un cliente aparte y desechable, no con el de la app: si el
  /// proyecto no exige confirmar el correo, `signUp` devuelve una sesión y el
  /// cliente que lo llama queda conectado como el usuario recién creado. Con
  /// el cliente de la app eso sacaba al administrador de su sesión a mitad
  /// del alta, y la fila de `tecnico` que viene después la rechazaba la base
  /// porque el usuario nuevo todavía no es un técnico activo.
  Future<AuthResponse> registrarUsuarioAuth(String email, String password) async {
    final temporal = SupabaseClient(
      AppConstants.supabaseUrl,
      AppConstants.supabaseAnonKey,
      authOptions: const AuthClientOptions(
        // Sin refresco ni almacenamiento: la sesión del técnico nuevo vive
        // sólo en memoria y se descarta al terminar.
        autoRefreshToken: false,
        authFlowType: AuthFlowType.implicit,
      ),
    );
    try {
      return await _offline.soloEnLinea(
        () => temporal.auth.signUp(email: email, password: password),
      );
    } finally {
      await temporal.dispose();
    }
  }

  Future<TecnicoModel> crearTecnico(Map<String, dynamic> datos) async {
    final response = await _offline.soloEnLinea(
      () => _supabase.from('tecnico').insert(datos).select().single(),
    );

    return TecnicoModel.fromJson(response);
  }

  Future<void> desactivarTecnico(int id) async {
    await _offline.soloEnLinea(
      () => _supabase.from('tecnico').update({'activo': false}).eq('id', id),
    );
  }
}
