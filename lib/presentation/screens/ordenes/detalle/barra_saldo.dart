part of '../detalle_orden_screen.dart';

// Barra fija inferior con el saldo y la acción que toca.

/// El saldo y la acción que toca según el punto de la orden: cobrar,
/// entregar, marcar como lista o reimprimir.
class _BarraSaldo extends StatelessWidget {
  final OrdenModel orden;
  final bool ocupado;
  final VoidCallback onPagar;
  final VoidCallback onEntregar;
  final VoidCallback onMarcarLista;
  final VoidCallback onTicket;
  final VoidCallback onEstado;

  const _BarraSaldo({
    required this.orden,
    required this.ocupado,
    required this.onPagar,
    required this.onEntregar,
    required this.onMarcarLista,
    required this.onTicket,
    required this.onEstado,
  });

  @override
  Widget build(BuildContext context) {
    final saldo = orden.saldoPendiente;
    final estado = orden.estado.toLowerCase();

    final Widget boton;
    if (estado == 'entregado') {
      boton = BotonApp(
        texto: 'Ver ticket',
        icono: Icons.receipt_long_outlined,
        tipo: TipoBoton.contorno,
        onPressed: onTicket,
      );
    } else if (orden.estaCerrada) {
      boton = BotonApp(
        texto: 'Cambiar estado',
        icono: Icons.sync_rounded,
        tipo: TipoBoton.contorno,
        onPressed: ocupado ? null : onEstado,
      );
    } else if (saldo > 0.009) {
      boton = BotonApp(
        texto: 'Registrar pago',
        icono: Icons.payments_outlined,
        onPressed: ocupado ? null : onPagar,
      );
    } else if (estado == 'listo') {
      boton = BotonApp(
        texto: 'Entregar equipo',
        icono: Icons.task_alt_rounded,
        onPressed: ocupado ? null : onEntregar,
      );
    } else {
      boton = BotonApp(
        texto: 'Marcar lista',
        icono: Icons.check_circle_outline_rounded,
        tipo: TipoBoton.whatsapp,
        onPressed: ocupado ? null : onMarcarLista,
      );
    }

    return BarraAccionInferior(
      child: Row(
        children: [
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                saldo < -0.009 ? 'A favor del cliente' : 'Saldo pendiente',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: AppColors.textoSecundarioOf(context)),
              ),
              AnimatedSwitcher(
                duration: AppTheme.duracionMedia,
                transitionBuilder: (hijo, animacion) => FadeTransition(
                  opacity: animacion,
                  child: SlideTransition(
                    position: Tween<Offset>(begin: const Offset(0, 0.4), end: Offset.zero)
                        .animate(animacion),
                    child: hijo,
                  ),
                ),
                child: Text(
                  CurrencyFormatter.format(saldo.abs()),
                  key: ValueKey(saldo),
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textoPrincipalOf(context),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(width: 16),
          Expanded(child: boton),
        ],
      ),
    );
  }
}
