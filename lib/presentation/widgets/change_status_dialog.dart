import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/constants/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/status_helper.dart';
import 'ui_kit.dart';

/// Hoja inferior para cambiar el estado de una orden. Devuelve el estado
/// elegido, o null si se cierra sin elegir.
class CambiarEstadoSheet extends StatelessWidget {
  final String estadoActual;

  const CambiarEstadoSheet({super.key, required this.estadoActual});

  static Future<String?> mostrar(BuildContext context, String estadoActual) {
    return mostrarHoja<String>(
      context,
      builder: (_) => CambiarEstadoSheet(estadoActual: estadoActual),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.85),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const TituloHoja(
                titulo: 'Cambiar estado',
                subtitulo: 'El cambio queda en el seguimiento de la orden',
              ),
              for (final estado in StatusHelper.todosLosEstados)
                _OpcionEstado(
                  estado: estado,
                  actual: estado == estadoActual.toLowerCase(),
                  onTap: () {
                    HapticFeedback.selectionClick();
                    Navigator.of(context).pop(estado == estadoActual.toLowerCase() ? null : estado);
                  },
                ),
              const SizedBox(height: 12),
            ],
          ),
        ),
      ),
    );
  }
}

class _OpcionEstado extends StatelessWidget {
  final String estado;
  final bool actual;
  final VoidCallback onTap;

  const _OpcionEstado({required this.estado, required this.actual, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final oscuro = AppColors.isDark(context);
    final colorTexto = StatusHelper.obtenerColorTexto(estado, isDark: oscuro);
    final colorFondo = StatusHelper.obtenerColorFondo(estado, isDark: oscuro);

    return InkWell(
      onTap: onTap,
      child: AnimatedContainer(
        duration: AppTheme.duracionCorta,
        color: actual ? colorFondo.withValues(alpha: 0.5) : Colors.transparent,
        padding: const EdgeInsets.symmetric(horizontal: AppTheme.margen, vertical: 10),
        child: Row(
          children: [
            IconoCuadro(
              icono: StatusHelper.obtenerIconoEstado(estado),
              color: colorTexto,
              fondo: colorFondo,
              tamano: 38,
              tamanoIcono: 19,
              radio: 10,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                StatusHelper.obtenerTexto(estado),
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: actual ? FontWeight.w700 : FontWeight.w500,
                  color: AppColors.textoPrincipalOf(context),
                ),
              ),
            ),
            if (actual) ...[
              Text(
                'Actual',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: colorTexto,
                ),
              ),
              const SizedBox(width: 6),
              Icon(Icons.check_rounded, size: 18, color: colorTexto),
            ],
          ],
        ),
      ),
    );
  }
}
