import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../providers/app_providers.dart';
import '../../providers/clientes_provider.dart';
import '../../widgets/ui_kit.dart';
import '../catalogo/catalogo_screen.dart';
import '../configuracion/configuracion_screen.dart';
import '../tecnicos/tecnicos_screen.dart';

/// Pestaña "Más": la cuenta, el catálogo, los ajustes del taller, la
/// apariencia y el cierre de sesión.
class MasScreen extends ConsumerWidget {
  const MasScreen({super.key});

  static const List<ThemeMode> _modos = [ThemeMode.light, ThemeMode.dark, ThemeMode.system];

  Future<void> _confirmarCerrarSesion(BuildContext context, WidgetRef ref) async {
    // Lo hecho sin conexión vive sólo en este equipo y se borra al salir.
    final pendientes = ref.read(servicioOfflineProvider).pendientes.length;
    final confirmado = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cerrar sesión'),
        content: Text(
          pendientes == 0
              ? '¿Seguro que quieres salir de TecrobSys en este dispositivo?'
              : 'Tienes $pendientes ${pendientes == 1 ? 'cambio hecho' : 'cambios hechos'} '
                  'sin conexión que todavía no se subieron. Si cierras sesión ahora '
                  '${pendientes == 1 ? 'se perderá' : 'se perderán'}.\n\n'
                  'Espera a tener internet para que se suban solos.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(
              'Cancelar',
              style: TextStyle(color: AppColors.textoSecundarioOf(ctx)),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: TextButton.styleFrom(foregroundColor: AppColors.errorOf(ctx)),
            child: Text(pendientes == 0 ? 'Cerrar sesión' : 'Salir y perderlos'),
          ),
        ],
      ),
    );

    if (confirmado != true) return;
    await ref.read(authProvider.notifier).logout();
    ref.invalidate(ordenesProvider);
    ref.invalidate(dashboardProvider);
    ref.invalidate(clientesProvider);
    ref.invalidate(catalogoProvider);
    ref.invalidate(configuracionProvider);
    if (!context.mounted) return;
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tecnico = ref.watch(authProvider).tecnico;
    final modo = ref.watch(themeModeProvider);
    final esAdmin = tecnico?.esAdmin ?? false;
    final nombre = tecnico?.nombreCompleto ?? 'Usuario';

    return Scaffold(
      backgroundColor: AppColors.fondoPrincipalOf(context),
      body: SafeArea(
        bottom: false,
        // En un monitor las tarjetas de ajustes no se estiran: quedan en una
        // columna de lectura alineada con el título.
        child: AnchoMaximo(
          alineacion: Alignment.topLeft,
          child: ListView(
          padding: const EdgeInsets.only(bottom: 40),
          children: [
            const CabeceraPestana(
              titulo: 'Más',
              subtitulo: 'Tu cuenta y la configuración del taller',
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppTheme.margen),
              child: EntradaAnimada(
                child: TarjetaApp(
                  child: Row(
                    children: [
                      AvatarIniciales(nombre: nombre, tamano: 56),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              nombre,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textoPrincipalOf(context),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              tecnico?.email ?? '',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13,
                                color: AppColors.textoSecundarioOf(context),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: esAdmin
                                    ? AppColors.primarioContenedorOf(context)
                                    : AppColors.fondoSuperficieOf(context),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                esAdmin ? 'Administrador' : 'Técnico',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: esAdmin
                                      ? AppColors.primarioOf(context)
                                      : AppColors.textoCuerpoOf(context),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            _Grupo(
              titulo: 'Taller',
              indice: 1,
              children: [
                OpcionHoja(
                  icono: Icons.inventory_2_outlined,
                  titulo: 'Catálogo de servicios',
                  subtitulo: 'Servicios, repuestos y precios base',
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(builder: (_) => const CatalogoScreen()),
                  ),
                ),
                if (esAdmin)
                  OpcionHoja(
                    icono: Icons.engineering_outlined,
                    titulo: 'Técnicos y sus órdenes',
                    subtitulo: 'Qué tiene cada técnico en el taller',
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(builder: (_) => const TecnicosScreen()),
                    ),
                  ),
                OpcionHoja(
                  icono: esAdmin ? Icons.manage_accounts_outlined : Icons.print_outlined,
                  titulo: 'Ajustes del taller',
                  subtitulo: esAdmin
                      ? 'Técnicos, ticket, impresora y stickers'
                      : 'Impresora y stickers de prueba',
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(builder: (_) => const ConfiguracionScreen()),
                  ),
                ),
              ],
            ),
            _Grupo(
              titulo: 'Apariencia',
              indice: 2,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(AppTheme.margen, 4, AppTheme.margen, 12),
                  child: SelectorSegmentado(
                    opciones: const ['Claro', 'Oscuro', 'Sistema'],
                    seleccionado: _modos.contains(modo) ? _modos.indexOf(modo) : 0,
                    onCambio: (i) => ref.read(themeModeProvider.notifier).setThemeMode(_modos[i]),
                  ),
                ),
              ],
            ),
            _Grupo(
              titulo: 'Cuenta',
              indice: 3,
              children: [
                OpcionHoja(
                  icono: Icons.logout_rounded,
                  color: AppColors.errorOf(context),
                  titulo: 'Cerrar sesión',
                  subtitulo: 'Salir de TecrobSys en este dispositivo',
                  onTap: () => _confirmarCerrarSesion(context, ref),
                ),
              ],
            ),
            const SizedBox(height: 24),
            Text(
              AppConstants.empresaRazonSocial,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 11.5, color: AppColors.textoMutedOf(context)),
            ),
            const SizedBox(height: 2),
            Text(
              'TecrobSys v1.0 · Sistema de gestión técnica',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 11, color: AppColors.textoMutedOf(context)),
            ),
          ],
          ),
        ),
      ),
    );
  }
}

/// Grupo de opciones con su título, dentro de una tarjeta.
class _Grupo extends StatelessWidget {
  final String titulo;
  final int indice;
  final List<Widget> children;

  const _Grupo({required this.titulo, required this.indice, required this.children});

  @override
  Widget build(BuildContext context) {
    return EntradaAnimada(
      indice: indice,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(AppTheme.margen, 22, AppTheme.margen, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(left: 4, bottom: 10),
              child: Text(
                titulo.toUpperCase(),
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.8,
                  color: AppColors.textoSecundarioOf(context),
                ),
              ),
            ),
            TarjetaApp(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Column(children: children),
            ),
          ],
        ),
      ),
    );
  }
}
