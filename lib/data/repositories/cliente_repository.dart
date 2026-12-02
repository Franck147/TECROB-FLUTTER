import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/offline/errores_conexion.dart';
import '../../core/offline/operacion_pendiente.dart';
import '../../core/offline/servicio_offline.dart';
import '../models/cliente_model.dart';

class ClienteRepository {
  final SupabaseClient _supabase;
  final ServicioOffline _offline;

  ClienteRepository(SupabaseClient supabase, [ServicioOffline? offline])
      : _supabase = supabase,
        _offline = offline ?? ServicioOffline(supabase: supabase);

  Future<List<ClienteModel>?> _copia() async {
    final copia = await _offline.leerCopia(CopiaLocal.clientes);
    if (copia is! List) return null;
    return [
      for (final c in copia)
        if (c is Map) ClienteModel.fromJson(Map<String, dynamic>.from(c)),
    ];
  }

  Future<List<ClienteModel>> listarClientes() {
    return _offline.leer(
      remoto: () async {
        final List<dynamic> response = await _supabase
            .from('cliente')
            .select()
            .order('nombre', ascending: true)
            .retry(enabled: false);
        await _offline.guardarCopia(CopiaLocal.clientes, response);
        return response
            .map((json) => ClienteModel.fromJson(json as Map<String, dynamic>))
            .toList();
      },
      local: _copia,
    );
  }

  Future<ClienteModel?> buscarClientePorDni(String dni) {
    return _offline.leer<ClienteModel?>(
      remoto: () async {
        final response = await _supabase
            .from('cliente')
            .select()
            .eq('dni', dni)
            .maybeSingle()
            .retry(enabled: false);
        return response == null ? null : ClienteModel.fromJson(response);
      },
      local: () async {
        final copia = await _copia();
        if (copia == null) return null;
        for (final c in copia) {
          if (c.dni == dni) return c;
        }
        return null;
      },
      // Sin conexión ni copia: se sigue como cliente nuevo, igual que si no
      // estuviera registrado.
    ).catchError((Object _) => null, test: (e) => e is SinConexionException);
  }

  Future<List<ClienteModel>> buscarClientes(String query) {
    final limpio = query.replaceAll(RegExp(r'[,()]'), ' ').trim();
    if (limpio.isEmpty) return listarClientes();
    return _offline.leer(
      remoto: () async {
        final List<dynamic> response = await _supabase
            .from('cliente')
            .select()
            .or('nombre.ilike.%$limpio%,apellido.ilike.%$limpio%,dni.ilike.%$limpio%,telefono.ilike.%$limpio%')
            .order('nombre', ascending: true)
            .retry(enabled: false);
        return response
            .map((json) => ClienteModel.fromJson(json as Map<String, dynamic>))
            .toList();
      },
      local: () async {
        final copia = await _copia();
        if (copia == null) return null;
        final texto = limpio.toLowerCase();
        return copia.where((c) {
          return [c.nombre, c.apellido, c.dni, c.telefono]
              .any((campo) => (campo ?? '').toLowerCase().contains(texto));
        }).toList();
      },
    );
  }

  /// Necesita internet: el id del cliente lo da el servidor.
  Future<ClienteModel> crearCliente(Map<String, dynamic> datos) async {
    final response = await _offline.soloEnLinea(
      () => _supabase.from('cliente').insert(datos).select().single(),
    );
    await _offline.modificarCopia(CopiaLocal.clientes, (filas) => filas.add(response));
    return ClienteModel.fromJson(response);
  }

  Future<Guardado> actualizarTelefono(int clienteId, String nuevoTelefono, {String? nombreCliente}) {
    return actualizarCliente(clienteId, {'telefono': nuevoTelefono}, nombreCliente: nombreCliente);
  }

  Future<Guardado> actualizarCliente(
    int clienteId,
    Map<String, dynamic> datos, {
    String? nombreCliente,
  }) {
    return _offline.guardar(OperacionPendiente.editarCliente(
      clienteId: clienteId,
      cambios: datos,
      nombreCliente: nombreCliente,
    ));
  }
}
