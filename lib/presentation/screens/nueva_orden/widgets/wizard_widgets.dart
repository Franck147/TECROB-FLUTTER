import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/theme/app_theme.dart';

/// Barra de progreso del asistente, como en el diseño: un segmento por paso
/// que se pinta de azul al avanzar, con su nombre debajo.
class BarraPasos extends StatelessWidget {
  final int pasoActual;
  final List<String> etiquetas;
  final ValueChanged<int>? onTocarPaso;

  const BarraPasos({
    super.key,
    required this.pasoActual,
    required this.etiquetas,
    this.onTocarPaso,
  });

  @override
  Widget build(BuildContext context) {
    final azul = AppColors.primarioOf(context);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < etiquetas.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: i <= pasoActual && onTocarPaso != null ? () => onTocarPaso!(i) : null,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(2),
                    child: Stack(
                      children: [
                        Container(height: 4, color: AppColors.fondoBordeOf(context)),
                        AnimatedFractionallySizedBox(
                          duration: AppTheme.duracionMedia,
                          curve: AppTheme.curvaSalida,
                          alignment: Alignment.centerLeft,
                          widthFactor: i <= pasoActual ? 1 : 0,
                          child: Container(height: 4, color: azul),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      if (i < pasoActual) ...[
                        Icon(Icons.check_rounded, size: 13, color: AppColors.textoPrincipalOf(context)),
                        const SizedBox(width: 3),
                      ],
                      Flexible(
                        child: Text(
                          etiquetas[i],
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: i == pasoActual ? FontWeight.w600 : FontWeight.w500,
                            color: i == pasoActual
                                ? azul
                                : i < pasoActual
                                    ? AppColors.textoPrincipalOf(context)
                                    : AppColors.textoSecundarioOf(context),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// Sección de un paso: título en negrita, explicación breve y los campos.
///
/// En el diseño los formularios van sobre fondo blanco, sin tarjetas; la
/// separación la marcan los títulos.
class TarjetaSeccion extends StatelessWidget {
  final String titulo;
  final String? subtitulo;
  final IconData icono;
  final Widget child;

  const TarjetaSeccion({
    super.key,
    required this.titulo,
    this.subtitulo,
    required this.icono,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          titulo,
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: AppColors.textoPrincipalOf(context),
          ),
        ),
        if (subtitulo != null)
          Padding(
            padding: const EdgeInsets.only(top: 3),
            child: Text(
              subtitulo!,
              style: TextStyle(fontSize: 13, color: AppColors.textoSecundarioOf(context)),
            ),
          ),
        const SizedBox(height: 16),
        child,
      ],
    );
  }
}

/// Bloque plegable para los campos opcionales, cerrado por defecto.
class BloquePlegable extends StatefulWidget {
  final String titulo;
  final IconData icono;
  final Widget child;

  const BloquePlegable({
    super.key,
    required this.titulo,
    this.icono = Icons.tune_rounded,
    required this.child,
  });

  @override
  State<BloquePlegable> createState() => _BloquePlegableState();
}

class _BloquePlegableState extends State<BloquePlegable> {
  bool _abierto = false;

  @override
  Widget build(BuildContext context) {
    final gris = AppColors.textoSecundarioOf(context);
    return Container(
      decoration: BoxDecoration(
        color: AppColors.fondoCampoOf(context),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.fondoBordeOf(context)),
      ),
      child: Column(
        children: [
          InkWell(
            onTap: () => setState(() => _abierto = !_abierto),
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
              child: Row(
                children: [
                  Icon(widget.icono, size: 18, color: gris),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      widget.titulo,
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: gris),
                    ),
                  ),
                  AnimatedRotation(
                    turns: _abierto ? 0.5 : 0,
                    duration: AppTheme.duracionMedia,
                    child: Icon(Icons.keyboard_arrow_down_rounded, size: 22, color: gris),
                  ),
                ],
              ),
            ),
          ),
          AnimatedSize(
            duration: AppTheme.duracionMedia,
            curve: AppTheme.curvaSalida,
            alignment: Alignment.topCenter,
            child: _abierto
                ? Padding(
                    padding: const EdgeInsets.fromLTRB(14, 0, 14, 16),
                    child: widget.child,
                  )
                : const SizedBox(width: double.infinity),
          ),
        ],
      ),
    );
  }
}

/// Aviso breve en línea. El tono decide el color: informativo, éxito o alerta.
enum TonoAviso { info, exito, alerta }

class AvisoEnLinea extends StatelessWidget {
  final String texto;
  final TonoAviso tono;

  const AvisoEnLinea({super.key, required this.texto, this.tono = TonoAviso.info});

  @override
  Widget build(BuildContext context) {
    Color color;
    IconData icono;

    if (tono == TonoAviso.exito) {
      color = AppColors.exitoOf(context);
      icono = Icons.check_circle_outline_rounded;
    } else if (tono == TonoAviso.alerta) {
      color = AppColors.avisoOf(context);
      icono = Icons.error_outline_rounded;
    } else {
      color = AppColors.primarioOf(context);
      icono = Icons.info_outline_rounded;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: AppColors.isDark(context) ? 0.16 : 0.09),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icono, size: 17, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              texto,
              style: TextStyle(
                fontSize: 13,
                height: 1.35,
                color: AppColors.isDark(context) ? color : Color.lerp(color, Colors.black, 0.3),
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Etiqueta en negrita que encabeza un grupo de campos.
class EtiquetaCampo extends StatelessWidget {
  final String texto;

  const EtiquetaCampo(this.texto, {super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Text(
        texto,
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: AppColors.textoPrincipalOf(context),
        ),
      ),
    );
  }
}
