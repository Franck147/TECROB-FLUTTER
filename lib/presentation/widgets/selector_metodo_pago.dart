import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/constants/app_colors.dart';
import '../../core/theme/app_theme.dart';

/// Los métodos de pago que acepta la tabla de pagos, con su ícono.
const List<(String, String, IconData)> metodosDePago = [
  ('efectivo', 'Efectivo', Icons.payments_outlined),
  ('yape', 'Yape', Icons.qr_code_rounded),
  ('plin', 'Plin', Icons.smartphone_rounded),
  ('tarjeta', 'Tarjeta', Icons.credit_card_rounded),
  ('transferencia', 'Transferencia', Icons.account_balance_outlined),
];

/// Nombre legible de un método de pago.
String etiquetaMetodoPago(String id) {
  for (final metodo in metodosDePago) {
    if (metodo.$1 == id) return metodo.$2;
  }
  return id;
}

/// Recuadros de método de pago en dos columnas, con un círculo de selección
/// a la derecha, como en el diseño.
class SelectorMetodoPago extends StatelessWidget {
  final String seleccionado;
  final ValueChanged<String> onCambio;

  const SelectorMetodoPago({
    super.key,
    required this.seleccionado,
    required this.onCambio,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, restricciones) {
        const separacion = 10.0;
        final ancho = ((restricciones.maxWidth - separacion) / 2).floorToDouble();
        return Wrap(
          spacing: separacion,
          runSpacing: separacion,
          children: [
            for (final metodo in metodosDePago)
              SizedBox(
                width: ancho,
                child: _RecuadroMetodo(
                  icono: metodo.$3,
                  etiqueta: metodo.$2,
                  seleccionado: seleccionado == metodo.$1,
                  onTap: () => onCambio(metodo.$1),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _RecuadroMetodo extends StatelessWidget {
  final IconData icono;
  final String etiqueta;
  final bool seleccionado;
  final VoidCallback onTap;

  const _RecuadroMetodo({
    required this.icono,
    required this.etiqueta,
    required this.seleccionado,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final azul = AppColors.primarioOf(context);
    final radio = BorderRadius.circular(14);

    return AnimatedContainer(
      duration: AppTheme.duracionCorta,
      curve: Curves.easeOut,
      decoration: BoxDecoration(
        color: seleccionado ? AppColors.primarioContenedorOf(context) : AppColors.fondoTarjetaOf(context),
        borderRadius: radio,
        border: Border.all(
          color: seleccionado ? azul : AppColors.fondoBordeOf(context),
          width: seleccionado ? 1.5 : 1,
        ),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: radio,
          onTap: () {
            HapticFeedback.selectionClick();
            onTap();
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
            child: Row(
              children: [
                Icon(icono, size: 20, color: seleccionado ? azul : AppColors.textoSecundarioOf(context)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    etiqueta,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: seleccionado ? FontWeight.w600 : FontWeight.w500,
                      color: seleccionado ? azul : AppColors.textoCuerpoOf(context),
                    ),
                  ),
                ),
                AnimatedContainer(
                  duration: AppTheme.duracionCorta,
                  width: 18,
                  height: 18,
                  decoration: BoxDecoration(
                    color: AppColors.fondoTarjetaOf(context),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: seleccionado
                          ? azul
                          : (AppColors.isDark(context)
                              ? AppColors.darkFondoBorde
                              : const Color(0xFFCBD5E1)),
                      width: seleccionado ? 5 : 1.5,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
