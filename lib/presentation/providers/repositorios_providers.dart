/// Acceso a datos: el cliente de Supabase, la consulta de DNI y los
/// repositorios que usan los demás providers.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/services/dni_service.dart';
import '../../data/repositories/auth_repository.dart';
import '../../data/repositories/cliente_repository.dart';
import '../../data/repositories/orden_repository.dart';
import '../../data/repositories/servicio_repository.dart';
import '../../data/repositories/tecnico_repository.dart';

final supabaseClientProvider = Provider<SupabaseClient>((ref) {
  return Supabase.instance.client;
});

final dniServiceProvider = Provider<DniService>((ref) {
  return DniService();
});

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  final supabase = ref.watch(supabaseClientProvider);
  return AuthRepository(supabase);
});

final clienteRepositoryProvider = Provider<ClienteRepository>((ref) {
  final supabase = ref.watch(supabaseClientProvider);
  return ClienteRepository(supabase);
});

final servicioRepositoryProvider = Provider<ServicioRepository>((ref) {
  final supabase = ref.watch(supabaseClientProvider);
  return ServicioRepository(supabase);
});

final tecnicoRepositoryProvider = Provider<TecnicoRepository>((ref) {
  final supabase = ref.watch(supabaseClientProvider);
  return TecnicoRepository(supabase);
});

final ordenRepositoryProvider = Provider<OrdenRepository>((ref) {
  final supabase = ref.watch(supabaseClientProvider);
  return OrdenRepository(supabase);
});
