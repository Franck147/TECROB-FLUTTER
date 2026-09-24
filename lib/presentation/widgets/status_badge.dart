import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/status_helper.dart';

/// Chip del estado de una orden: píldora de color con un punto vivo.
///
/// Al cambiar de estado el color se funde y la etiqueta entra con un leve
/// crecimiento, para que el cambio se note sin ser brusco.
class StatusBadge extends StatelessWidget {
  final String estado;
  final VoidCallback? onTap;
  final bool mostrarIcono;
  final bool grande;

  const StatusBadge({
    super.key,
    required this.estado,
    this.onTap,
    this.mostrarIcono = false,
    this.grande = false,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark(context);
    final fondo = StatusHelper.obtenerColorFondo(estado, isDark: isDark);
    final colorTexto = StatusHelper.obtenerColorTexto(estado, isDark: isDark);
    final colorPunto = StatusHelper.obtenerColorPunto(estado, isDark: isDark);
    final texto = StatusHelper.obtenerTexto(estado);

    final contenido = Row(
      key: ValueKey(estado),
      mainAxisSize: MainAxisSize.min,
      children: [
        if (mostrarIcono)
          Icon(StatusHelper.obtenerIconoEstado(estado), color: colorTexto, size: 13)
        else
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: colorPunto, shape: BoxShape.circle),
          ),
        const SizedBox(width: 6),
        Text(
          texto,
          maxLines: 1,
          style: TextStyle(
            color: colorTexto,
            fontSize: grande ? 13 : 12,
            fontWeight: FontWeight.w600,
          ),
        ),
        if (onTap != null) ...[
          const SizedBox(width: 2),
          Icon(Icons.expand_more_rounded, size: 15, color: colorTexto),
        ],
      ],
    );

    final chip = AnimatedContainer(
      duration: AppTheme.duracionMedia,
      curve: Curves.easeOut,
      padding: EdgeInsets.symmetric(horizontal: grande ? 12 : 10, vertical: grande ? 6 : 5),
      decoration: BoxDecoration(
        color: fondo,
        borderRadius: BorderRadius.circular(999),
      ),
      child: AnimatedSize(
        duration: AppTheme.duracionMedia,
        curve: AppTheme.curvaSalida,
        child: AnimatedSwitcher(
          duration: AppTheme.duracionMedia,
          transitionBuilder: (hijo, animacion) => FadeTransition(
            opacity: animacion,
            child: ScaleTransition(
              scale: Tween<double>(begin: 0.85, end: 1).animate(animacion),
              child: hijo,
            ),
          ),
          child: contenido,
        ),
      ),
    );

    if (onTap == null) return chip;

    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: chip,
      ),
    );
  }
}
