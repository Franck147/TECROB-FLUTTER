import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/utils/currency_formatter.dart';
import '../../core/utils/date_formatter.dart';
import '../../core/utils/status_helper.dart';
import '../../data/models/orden_model.dart';
import 'orden_extras.dart';
import 'status_badge.dart';
import 'ui_kit.dart';

/// Tarjeta de una orden en las listas, tal como en el diseño: ícono del
/// equipo, número, cliente, falla y una línea con la antigüedad y el técnico.
class OrdenCard extends StatelessWidget {
  final OrdenModel orden;
  final VoidCallback onTap;

  /// Etiqueta para la animación compartida con el detalle.
  final String? heroTag;

  const OrdenCard({
    super.key,
    required this.orden,
    required this.onTap,
    this.heroTag,
  });

  @override
  Widget build(BuildContext context) {
    final cliente = orden.cliente;
    final falla = orden.equipo?.desperfecto?.trim() ?? '';

    Widget icono = IconoCuadro(
      icono: StatusHelper.obtenerIconoEquipo(orden.equipo?.tipo),
      color: AppColors.primarioOf(context),
      fondo: AppColors.primarioContenedorOf(context),
    );
    if (heroTag != null) icono = Hero(tag: heroTag!, child: icono);

    return TarjetaApp(
      onTap: onTap,
      // En la rejilla todas las tarjetas de una fila miden lo mismo; el
      // espacio sobrante va entre el contenido y el pie, para que la línea
      // de antigüedad y saldo quede siempre alineada abajo.
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              icono,
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            orden.codigoCorto,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 0.3,
                              color: AppColors.primarioOf(context),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        StatusBadge(estado: orden.estado),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      cliente?.nombreCompleto ?? 'Cliente no asignado',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textoPrincipalOf(context),
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      orden.descripcionEquipo,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        color: AppColors.textoSecundarioOf(context),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (falla.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              falla,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13,
                height: 1.4,
                color: AppColors.textoCuerpoOf(context),
              ),
            ),
          ],
            ],
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
          const SizedBox(height: 12),
          Divider(height: 1, color: AppColors.bordeSuaveOf(context)),
          const SizedBox(height: 12),
          Row(
            children: [
              // Los dos datos ceden sitio (y se cortan con "…") antes que
              // desbordar: en una tarjeta estrecha o con letra grande no caben
              // enteros junto al saldo.
              Expanded(
                child: Row(
                  children: [
                    Flexible(
                      child: _Meta(
                        icono: Icons.schedule_rounded,
                        texto: DateFormatter.tiempoRelativo(orden.createdAt),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Flexible(
                      child: _Meta(icono: Icons.build_outlined, texto: orden.tecnicoCorto),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _Estado(orden: orden),
            ],
          ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Meta extends StatelessWidget {
  final IconData icono;
  final String texto;

  const _Meta({required this.icono, required this.texto});

  @override
  Widget build(BuildContext context) {
    final color = AppColors.textoSecundarioOf(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icono, size: 14, color: color),
        const SizedBox(width: 5),
        Flexible(
          child: Text(
            texto,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: color),
          ),
        ),
      ],
    );
  }
}

/// Lo que más urge de la orden, a la derecha de la línea inferior: el
/// retraso si ya pasó su fecha, o el saldo si queda algo por cobrar.
class _Estado extends StatelessWidget {
  final OrdenModel orden;

  const _Estado({required this.orden});

  @override
  Widget build(BuildContext context) {
    if (orden.estaVencida) {
      final color = AppColors.errorOf(context);
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: color.withValues(alpha: AppColors.isDark(context) ? 0.18 : 0.1),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          'Atrasada ${orden.diasDeRetraso}d',
          style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: color),
        ),
      );
    }

    if (!orden.estaCerrada && orden.saldoPendiente > 0.009) {
      return Text(
        'Saldo ${CurrencyFormatter.format(orden.saldoPendiente)}',
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: AppColors.avisoOf(context),
        ),
      );
    }

    return const SizedBox.shrink();
  }
}
