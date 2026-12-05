/// Acceso a datos: el cliente de Supabase, la consulta de DNI, el trabajo sin
/// conexión y los repositorios que usan los demás providers.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/offline/servicio_offline.dart';
import '../../core/services/dni_service.dart';
import '../../data/repositories/ajustes_repository.dart';
import '../../data/repositories/auth_repository.dart';
import '../../data/repositories/cliente_repository.dart';
import '../../data/repositories/orden_repository.dart';
import '../../data/repositories/servicio_repository.dart';
import '../../data/repositories/tecnico_repository.dart';

export '../../core/offline/errores_conexion.dart';
export '../../core/offline/operacion_pendiente.dart' show OperacionPendiente;
export '../../core/offline/servicio_offline.dart' show Guardado, ServicioOffline;

final supabaseClientProvider = Provider<SupabaseClient>((ref) {
  return Supabase.instance.client;
});

/// Conexión, copia local y cambios pendientes de subir.
///
/// `main()` lo reemplaza por uno que guarda en disco y ya leyó lo guardado.
/// El de aquí, en memoria, es el que usan las pruebas. Las pantallas lo
/// observan para mostrar el aviso de conexión; los repositorios lo leen con
/// `.notifier` para no rehacerse con cada aviso.
final servicioOfflineProvider = ChangeNotifierProvider<ServicioOffline>((ref) {
  return ServicioOffline();
});

final dniServiceProvider = Provider<DniService>((ref) {
  return DniService();
});

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  final supabase = ref.watch(supabaseClientProvider);
  return AuthRepository(supabase, ref.watch(servicioOfflineProvider.notifier));
});

final clienteRepositoryProvider = Provider<ClienteRepository>((ref) {
  final supabase = ref.watch(supabaseClientProvider);
  return ClienteRepository(supabase, ref.watch(servicioOfflineProvider.notifier));
});

final servicioRepositoryProvider = Provider<ServicioRepository>((ref) {
  final supabase = ref.watch(supabaseClientProvider);
  return ServicioRepository(supabase, ref.watch(servicioOfflineProvider.notifier));
});

final tecnicoRepositoryProvider = Provider<TecnicoRepository>((ref) {
  final supabase = ref.watch(supabaseClientProvider);
  return TecnicoRepository(supabase, ref.watch(servicioOfflineProvider.notifier));
});

final ajustesRepositoryProvider = Provider<AjustesRepository>((ref) {
  final supabase = ref.watch(supabaseClientProvider);
  return AjustesRepository(supabase, ref.watch(servicioOfflineProvider.notifier));
});

final ordenRepositoryProvider = Provider<OrdenRepository>((ref) {
  final supabase = ref.watch(supabaseClientProvider);
  return OrdenRepository(supabase, ref.watch(servicioOfflineProvider.notifier));
});
