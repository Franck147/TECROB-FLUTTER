import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/constants/app_colors.dart';
import 'core/constants/app_constants.dart';
import 'core/offline/almacen_local.dart';
import 'core/theme/app_theme.dart';
import 'presentation/providers/app_providers.dart';
import 'presentation/screens/auth/login_screen.dart';
import 'presentation/screens/main/main_layout_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Datos de idioma para intl: sin esto, todo DateFormat con locale 'es_PE'
  // lanza excepción y las fechas caen al formato de respaldo.
  await initializeDateFormatting('es_PE', null);

  // Inicialización de Supabase. La clave publicable puede viajar en la app:
  // lo que protege los datos son las políticas de seguridad por fila.
  await Supabase.initialize(
    url: AppConstants.supabaseUrl,
    publishableKey: AppConstants.supabaseAnonKey,
  );

  // Copia local y cola de cambios para trabajar sin internet. Se carga antes
  // de abrir la app para que la primera pantalla ya tenga los datos guardados.
  final offline = ServicioOffline(
    supabase: Supabase.instance.client,
    almacen: await AlmacenLocal.abrir(),
  );
  await offline.iniciar();

  runApp(
    ProviderScope(
      overrides: [
        servicioOfflineProvider.overrideWith((ref) => offline),
      ],
      child: const TecrobSysApp(),
    ),
  );
}

/// Permite arrastrar las listas también con mouse y trackpad.
class _DesplazamientoConMouse extends MaterialScrollBehavior {
  const _DesplazamientoConMouse();

  @override
  Set<PointerDeviceKind> get dragDevices => const {
        PointerDeviceKind.touch,
        PointerDeviceKind.mouse,
        PointerDeviceKind.trackpad,
        PointerDeviceKind.stylus,
        PointerDeviceKind.invertedStylus,
        PointerDeviceKind.unknown,
      };
}

class TecrobSysApp extends ConsumerWidget {
  const TecrobSysApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authProvider);
    final themeMode = ref.watch(themeModeProvider);

    return MaterialApp(
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      // En el navegador, Flutter no deja arrastrar las listas con el mouse:
      // los chips de filtros (que se deslizan de lado) y el "tirar para
      // recargar" quedarían inalcanzables sin pantalla táctil.
      scrollBehavior: const _DesplazamientoConMouse(),
      // Sin estos delegados, el calendario y los diálogos de Material caen al
      // inglés por defecto: los meses y los días de la semana salen en inglés
      // aunque los botones lleven texto propio en español.
      locale: const Locale('es', 'PE'),
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [
        Locale('es', 'PE'),
        Locale('es'),
      ],
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: themeMode,
      home: authState.restaurandoSesion
          ? Scaffold(
              backgroundColor: themeMode == ThemeMode.dark
                  ? AppColors.darkFondoPrincipal
                  : AppColors.lightFondoPrincipal,
              body: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 64,
                      height: 64,
                      decoration: BoxDecoration(
                        color: AppColors.primario,
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.primario.withValues(alpha: 0.3),
                            blurRadius: 20,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      child: const Icon(Icons.build_rounded, color: Colors.white, size: 30),
                    ),
                    const SizedBox(height: 24),
                    const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(strokeWidth: 2.4, color: AppColors.primario),
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      'Cargando TecrobSys...',
                      style: TextStyle(fontSize: 13),
                    ),
                  ],
                ),
              ),
            )
          : authState.isAuthenticated
              ? const MainLayoutScreen()
              : const LoginScreen(),
    );
  }
}
