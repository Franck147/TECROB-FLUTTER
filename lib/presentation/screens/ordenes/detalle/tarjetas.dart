part of '../detalle_orden_screen.dart';

// Tarjetas del detalle: resumen, cliente, equipo, cobro y observaciones.

class _TarjetaResumen extends StatelessWidget {
  final OrdenModel orden;
  final String? heroTag;
  final VoidCallback onEstado;
  final VoidCallback onWhatsapp;
  final VoidCallback onImprimir;

  const _TarjetaResumen({
    required this.orden,
    required this.heroTag,
    required this.onEstado,
    required this.onWhatsapp,
    required this.onImprimir,
  });

  @override
  Widget build(BuildContext context) {
    final equipo = orden.equipo;
    final serie = equipo?.numeroSerie?.trim() ?? '';
    final descripcion = [
      if (equipo != null) equipo.nombreCompleto else 'Sin equipo registrado',
      if (serie.isNotEmpty) 'S/N $serie',
    ].join(' · ');
    final telefono = orden.cliente?.telefono ?? '';
    final accesorios = orden.listaAccesorios.length;

    Widget icono = IconoCuadro(
      icono: StatusHelper.obtenerIconoEquipo(equipo?.tipo),
      color: AppColors.primarioOf(context),
      fondo: AppColors.primarioContenedorOf(context),
      tamano: 48,
      tamanoIcono: 24,
      radio: 14,
    );
    if (heroTag != null) icono = Hero(tag: heroTag!, child: icono);

    return TarjetaApp(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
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
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            orden.clienteNombreCompleto,
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textoPrincipalOf(context),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        StatusBadge(estado: orden.estado, onTap: orden.estaCerrada ? null : onEstado),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      descripcion,
                      style: TextStyle(fontSize: 13, color: AppColors.textoSecundarioOf(context)),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 16,
            runSpacing: 6,
            children: [
              if (telefono.isNotEmpty) _Meta(icono: Icons.phone_outlined, texto: telefono),
              _Meta(icono: Icons.build_outlined, texto: orden.tecnicoCorto),
              _Meta(
                icono: Icons.sell_outlined,
                texto: accesorios == 1 ? '1 accesorio' : '$accesorios accesorios',
              ),
              if ((orden.fechaPrometida ?? '').isNotEmpty)
                _Meta(
                  icono: Icons.event_outlined,
                  texto: 'Entrega ${DateFormatter.formatearFechaCorta(orden.fechaPrometida)}',
                ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: BotonApp(
                  texto: 'WhatsApp',
                  icono: Icons.chat_rounded,
                  tipo: TipoBoton.whatsapp,
                  alto: 44,
                  tamanoTexto: 13,
                  onPressed: onWhatsapp,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: BotonApp(
                  texto: 'Imprimir',
                  icono: Icons.print_outlined,
                  tipo: TipoBoton.contorno,
                  alto: 44,
                  tamanoTexto: 13,
                  onPressed: onImprimir,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: BotonApp(
                  texto: 'Estado',
                  icono: Icons.sync_rounded,
                  tipo: TipoBoton.tonal,
                  alto: 44,
                  tamanoTexto: 13,
                  onPressed: orden.estaCerrada ? null : onEstado,
                ),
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
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icono, size: 14, color: AppColors.textoSecundarioOf(context)),
        const SizedBox(width: 5),
        Text(
          texto,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w500,
            color: AppColors.textoCuerpoOf(context),
          ),
        ),
      ],
    );
  }
}

/// Título de una tarjeta del detalle.
class _TituloTarjeta extends StatelessWidget {
  final String texto;
  final Widget? trailing;

  const _TituloTarjeta(this.texto, {this.trailing});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Expanded(
            child: Text(
              texto,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: AppColors.textoPrincipalOf(context),
              ),
            ),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}


class _TarjetaCliente extends StatelessWidget {
  final OrdenModel orden;

  const _TarjetaCliente({required this.orden});

  @override
  Widget build(BuildContext context) {
    final cliente = orden.cliente;
    final telefono = cliente?.telefono ?? '';
    final detalle = [
      if ((cliente?.dni ?? '').isNotEmpty) 'DNI ${cliente!.dni}',
      if (telefono.isNotEmpty) telefono,
      if ((cliente?.email ?? '').isNotEmpty) cliente!.email!,
    ].join(' · ');

    return TarjetaApp(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _TituloTarjeta('Cliente'),
          Row(
            children: [
              AvatarIniciales(
                nombre: cliente?.nombreCompleto ?? '?',
                tamano: 42,
                fondo: AppColors.primarioContenedorOf(context),
                colorTexto: AppColors.primarioOf(context),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      cliente?.nombreCompleto ?? 'Sin asignar',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textoPrincipalOf(context),
                      ),
                    ),
                    if (detalle.isNotEmpty)
                      Text(
                        detalle,
                        style: TextStyle(fontSize: 12.5, color: AppColors.textoSecundarioOf(context)),
                      ),
                  ],
                ),
              ),
              if (telefono.isNotEmpty) ...[
                BotonIcono(
                  icono: Icons.phone_rounded,
                  tooltip: 'Llamar',
                  tamano: 40,
                  color: AppColors.primarioOf(context),
                  onPressed: () => WhatsappService.realizarLlamada(telefono),
                ),
                const SizedBox(width: 8),
                BotonIcono(
                  icono: Icons.chat_rounded,
                  tooltip: 'WhatsApp',
                  tamano: 40,
                  conBorde: false,
                  color: Colors.white,
                  fondo: AppColors.verdeWhatsapp,
                  onPressed: () => WhatsappService.abrirChat(telefono: telefono),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _TarjetaEquipo extends StatelessWidget {
  final OrdenModel orden;

  const _TarjetaEquipo({required this.orden});

  @override
  Widget build(BuildContext context) {
    final equipo = orden.equipo;
    if (equipo == null) {
      return const _TarjetaTexto(titulo: 'Equipo', texto: 'Sin equipo registrado');
    }

    final accesorios = orden.listaAccesorios;
    final falla = equipo.desperfecto?.trim() ?? '';
    final observaciones = equipo.descripcionGeneral?.trim() ?? '';
    final pin = orden.contrasenaEquipo?.trim() ?? '';

    return TarjetaApp(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _TituloTarjeta('Equipo'),
          FilaDato(etiqueta: 'Tipo', valor: equipo.tipoFormateado),
          FilaDato(etiqueta: 'Marca y modelo', valor: equipo.nombreCompleto),
          if ((equipo.numeroSerie ?? '').trim().isNotEmpty)
            FilaDato(etiqueta: 'N° de serie', valor: equipo.numeroSerie!.trim()),
          for (final (etiqueta, valor) in EspecificacionesPc.leer(equipo.especificaciones))
            FilaDato(etiqueta: etiqueta, valor: valor),
          if (pin.isNotEmpty) FilaDato(etiqueta: 'PIN o clave', valor: pin),
          if (falla.isNotEmpty) ...[
            const SizedBox(height: 10),
            _Parrafo(titulo: 'Falla reportada', texto: falla),
          ],
          if (observaciones.isNotEmpty) ...[
            const SizedBox(height: 10),
            _Parrafo(titulo: 'Observaciones de recepción', texto: observaciones),
          ],
          const SizedBox(height: 12),
          Text(
            'Accesorios',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppColors.textoSecundarioOf(context),
            ),
          ),
          const SizedBox(height: 8),
          if (accesorios.isEmpty)
            Text(
              'Sin accesorios',
              style: TextStyle(fontSize: 13.5, color: AppColors.textoCuerpoOf(context)),
            )
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (var i = 0; i < accesorios.length; i++)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: AppColors.primarioContenedorOf(context),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: '${codigoAccesorio(i)}  ',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          TextSpan(text: accesorios[i]),
                        ],
                      ),
                      style: TextStyle(fontSize: 12.5, color: AppColors.primarioSobreContenedorOf(context)),
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

class _Parrafo extends StatelessWidget {
  final String titulo;
  final String texto;

  const _Parrafo({required this.titulo, required this.texto});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.fondoCampoOf(context),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.bordeSuaveOf(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            titulo,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppColors.textoSecundarioOf(context),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            texto,
            style: TextStyle(fontSize: 14, height: 1.4, color: AppColors.textoPrincipalOf(context)),
          ),
        ],
      ),
    );
  }
}

class _TarjetaCobro extends StatelessWidget {
  final OrdenModel orden;
  final VoidCallback? onEditarServicios;

  const _TarjetaCobro({required this.orden, this.onEditarServicios});

  @override
  Widget build(BuildContext context) {
    final saldo = orden.saldoPendiente;
    final Color colorSaldo;
    if (saldo > 0.009) {
      colorSaldo = AppColors.avisoOf(context);
    } else if (saldo < -0.009) {
      colorSaldo = AppColors.primarioOf(context);
    } else {
      colorSaldo = AppColors.exitoOf(context);
    }

    return TarjetaApp(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _TituloTarjeta(
            'Servicios y pagos',
            trailing: onEditarServicios == null
                ? null
                : TextButton.icon(
                    onPressed: onEditarServicios,
                    icon: Icon(
                      orden.itemsServicio.isEmpty ? Icons.add_rounded : Icons.edit_outlined,
                      size: 16,
                    ),
                    label: Text(orden.itemsServicio.isEmpty ? 'Agregar' : 'Editar'),
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                    ),
                  ),
          ),
          if (orden.itemsServicio.isEmpty)
            Text(
              'Sin servicios cotizados todavía.',
              style: TextStyle(fontSize: 13.5, color: AppColors.textoSecundarioOf(context)),
            )
          else
            for (final item in orden.itemsServicio)
              FilaDato(
                etiqueta: item.cantidad > 1
                    ? '${item.cantidad} × ${item.servicio?.nombre ?? 'Servicio'}'
                    : (item.servicio?.nombre ?? 'Servicio'),
                valor: CurrencyFormatter.format(item.subtotal),
              ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 10),
            child: LineaPunteada(),
          ),
          if (orden.descuento > 0) ...[
            FilaDato(etiqueta: 'Subtotal', valor: CurrencyFormatter.format(orden.subtotal)),
            FilaDato(
              etiqueta: 'Descuento',
              valor: '– ${CurrencyFormatter.format(orden.descuento)}',
            ),
          ],
          FilaDato(
            etiqueta: 'Total',
            valor: CurrencyFormatter.format(orden.total),
            destacado: true,
          ),
          for (final pago in orden.pagos)
            FilaDato(
              etiqueta: '${pago.metodoConOperacion} · ${DateFormatter.formatearFechaCorta(pago.createdAt)}',
              valor: '– ${CurrencyFormatter.format(pago.monto)}',
              colorValor: AppColors.exitoOf(context),
            ),
          Divider(height: 20, color: AppColors.bordeSuaveOf(context)),
          FilaDato(
            etiqueta: saldo < -0.009 ? 'A favor del cliente' : 'Saldo pendiente',
            valor: CurrencyFormatter.format(saldo.abs()),
            destacado: true,
            tamanoValor: 18,
            colorValor: colorSaldo,
          ),
        ],
      ),
    );
  }
}

class _TarjetaTexto extends StatelessWidget {
  final String titulo;
  final String texto;

  const _TarjetaTexto({required this.titulo, required this.texto});

  @override
  Widget build(BuildContext context) {
    return TarjetaApp(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _TituloTarjeta(titulo),
          Text(
            texto,
            style: TextStyle(fontSize: 14, height: 1.4, color: AppColors.textoCuerpoOf(context)),
          ),
        ],
      ),
    );
  }
}
