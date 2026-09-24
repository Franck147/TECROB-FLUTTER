import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/services/pdf_invoice_service.dart';
import '../../../core/services/whatsapp_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/utils/date_formatter.dart';
import '../../../core/utils/status_helper.dart';
import '../../../data/models/orden_model.dart';
import '../../providers/app_providers.dart';
import '../../widgets/change_status_dialog.dart';
import '../../widgets/edit_orden_dialog.dart';
import '../../widgets/imprimir_stickers_dialog.dart';
import '../../widgets/orden_extras.dart';
import '../../widgets/register_payment_dialog.dart';
import '../../widgets/status_badge.dart';
import '../../widgets/ui_kit.dart';

/// Detalle de una orden, como en el diseño: resumen con acciones rápidas,
/// línea de tiempo del estado, datos del cliente y del equipo, cobro y una
/// barra fija con el saldo pendiente.
class DetalleOrdenScreen extends ConsumerStatefulWidget {
  final int ordenId;

  /// Etiqueta de la animación compartida con la tarjeta de la lista.
  final String? heroTag;

  const DetalleOrdenScreen({super.key, required this.ordenId, this.heroTag});

  @override
  ConsumerState<DetalleOrdenScreen> createState() => _DetalleOrdenScreenState();
}

class _DetalleOrdenScreenState extends ConsumerState<DetalleOrdenScreen> {
  DetalleOrdenNotifier get _notifier => ref.read(detalleOrdenProvider(widget.ordenId).notifier);

  String? get _error => ref.read(detalleOrdenProvider(widget.ordenId)).errorMessage;

  // ── Estado ──

  Future<void> _cambiarEstado(OrdenModel orden) async {
    final nuevo = await CambiarEstadoSheet.mostrar(context, orden.estado);
    if (nuevo == null || !mounted) return;

    final ok = await _notifier.actualizarEstado(nuevo);
    if (!mounted) return;
    if (!ok) {
      mostrarAviso(context, _error ?? 'No se pudo cambiar el estado', esError: true);
      return;
    }

    HapticFeedback.mediumImpact();
    final telefono = orden.cliente?.telefono ?? '';
    mostrarAviso(
      context,
      'Estado cambiado a ${StatusHelper.obtenerTexto(nuevo)}',
      esExito: true,
      accion: telefono.isEmpty ? null : 'Avisar',
      onAccion: () => WhatsappService.enviarNotificacionEstado(
        telefono: telefono,
        nombreCliente: orden.cliente?.nombre ?? 'cliente',
        numeroOrden: orden.codigoCorto,
        estado: nuevo,
      ),
    );
  }

  Future<void> _marcarListoYAvisar(OrdenModel orden) async {
    final mensaje = WhatsappService.generarMensajeOrdenLista(
      nombreCliente: orden.cliente?.nombre ?? 'cliente',
      equipo: orden.equipo?.nombreCompleto ?? 'equipo',
      numeroOrden: orden.codigoCorto,
    );

    final confirmado = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Marcar como lista'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('La orden pasará a LISTO y se abrirá WhatsApp con este mensaje:'),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.verdeWhatsappFondoOf(ctx),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(mensaje, style: const TextStyle(fontSize: 13, height: 1.4)),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text('Cancelar', style: TextStyle(color: AppColors.textoSecundarioOf(ctx))),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: AppColors.verdeWhatsappTextoOf(ctx)),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Confirmar y enviar'),
          ),
        ],
      ),
    );

    if (confirmado != true || !mounted) return;
    final ok = await _notifier.actualizarEstado('listo');
    if (!mounted) return;
    if (!ok) {
      mostrarAviso(context, _error ?? 'No se pudo cambiar el estado', esError: true);
      return;
    }
    HapticFeedback.mediumImpact();
    final tel = orden.cliente?.telefono ?? '';
    if (tel.isNotEmpty) await WhatsappService.abrirChat(telefono: tel, mensaje: mensaje);
  }

  Future<void> _entregar(OrdenModel orden) async {
    final confirmado = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Entregar equipo'),
        content: Text(
          '¿Confirmas que ${orden.clienteNombreCompleto} recogió su '
          '${orden.equipo?.nombreCompleto ?? 'equipo'} con todos sus accesorios?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text('Cancelar', style: TextStyle(color: AppColors.textoSecundarioOf(ctx))),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Sí, entregado'),
          ),
        ],
      ),
    );
    if (confirmado != true || !mounted) return;
    final ok = await _notifier.actualizarEstado('entregado');
    if (!mounted) return;
    if (ok) {
      HapticFeedback.mediumImpact();
      mostrarAviso(context, 'Orden entregada', esExito: true);
    } else {
      mostrarAviso(context, _error ?? 'No se pudo entregar la orden', esError: true);
    }
  }

  // ── Cobro, edición e impresión ──

  Future<void> _registrarPago(OrdenModel orden) async {
    final pagado = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => RegistrarPagoScreen(
          orden: orden,
          saldoPendiente: orden.saldoPendiente,
          onSave: (monto, metodo, nota) async {
            final ok = await _notifier.registrarPago(monto: monto, metodo: metodo, nota: nota);
            if (!ok && mounted) {
              mostrarAviso(context, _error ?? 'No se pudo registrar el pago', esError: true);
            }
            return ok;
          },
        ),
      ),
    );
    if (pagado == true && mounted) {
      mostrarAviso(context, 'Pago registrado', esExito: true);
    }
  }

  void _editar(OrdenModel orden) {
    showDialog<void>(
      context: context,
      builder: (ctx) => EditOrdenDialog(
        orden: orden,
        onGuardar: (cambios) async {
          final ok = await _notifier.actualizarOrden(cambios);
          if (mounted && ok) mostrarAviso(context, 'Orden actualizada', esExito: true);
          return ok;
        },
      ),
    );
  }

  void _imprimir(OrdenModel orden, {int pestana = 0}) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ImprimirScreen(orden: orden, pestanaInicial: pestana),
      ),
    );
  }

  Future<void> _compartirTicket(OrdenModel orden) async {
    try {
      await PdfInvoiceService.compartirTicket(orden);
    } catch (e) {
      if (mounted) mostrarAviso(context, 'No se pudo generar el ticket: $e', esError: true);
    }
  }

  // ── Hojas de opciones ──

  void _opcionesWhatsapp(OrdenModel orden) {
    final telefono = orden.cliente?.telefono ?? '';
    if (telefono.isEmpty) {
      mostrarAviso(context, 'El cliente no tiene celular registrado', esError: true);
      return;
    }
    final estado = orden.estado.toLowerCase();

    mostrarHoja<void>(
      context,
      builder: (ctx) {
        final verde = AppColors.verdeWhatsappTextoOf(ctx);
        void cerrarY(VoidCallback accion) {
          Navigator.of(ctx).pop();
          accion();
        }

        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TituloHoja(titulo: 'WhatsApp', subtitulo: '${orden.clienteNombreCompleto} · $telefono'),
              if (!orden.estaCerrada && estado != 'listo')
                OpcionHoja(
                  icono: Icons.check_circle_outline_rounded,
                  color: verde,
                  titulo: 'Marcar lista y avisar',
                  subtitulo: 'Cambia el estado a Listo y envía el aviso',
                  onTap: () => cerrarY(() => _marcarListoYAvisar(orden)),
                ),
              if (estado == 'listo')
                OpcionHoja(
                  icono: Icons.notifications_active_outlined,
                  color: verde,
                  titulo: 'Recordar que está listo',
                  subtitulo: 'Aviso para que pase a recoger su equipo',
                  onTap: () => cerrarY(
                    () => WhatsappService.abrirChat(
                      telefono: telefono,
                      mensaje: WhatsappService.generarMensajeOrdenLista(
                        nombreCliente: orden.cliente?.nombre ?? 'cliente',
                        equipo: orden.equipo?.nombreCompleto ?? 'equipo',
                        numeroOrden: orden.codigoCorto,
                      ),
                    ),
                  ),
                ),
              OpcionHoja(
                icono: Icons.info_outline_rounded,
                color: verde,
                titulo: 'Enviar estado actual',
                subtitulo: 'Estado: ${StatusHelper.obtenerTexto(orden.estado)}',
                onTap: () => cerrarY(
                  () => WhatsappService.enviarNotificacionEstado(
                    telefono: telefono,
                    nombreCliente: orden.cliente?.nombre ?? 'cliente',
                    numeroOrden: orden.codigoCorto,
                    estado: orden.estado,
                  ),
                ),
              ),
              OpcionHoja(
                icono: Icons.receipt_long_outlined,
                color: verde,
                titulo: 'Enviar ticket en PDF',
                subtitulo: 'Se elige el chat en la hoja de compartir',
                onTap: () => cerrarY(() => _compartirTicket(orden)),
              ),
              OpcionHoja(
                icono: Icons.chat_outlined,
                color: verde,
                titulo: 'Abrir chat',
                onTap: () => cerrarY(() => WhatsappService.abrirChat(telefono: telefono)),
              ),
              const SizedBox(height: 12),
            ],
          ),
        );
      },
    );
  }

  void _masOpciones(OrdenModel orden) {
    mostrarHoja<void>(
      context,
      builder: (ctx) {
        void cerrarY(VoidCallback accion) {
          Navigator.of(ctx).pop();
          accion();
        }

        final telefono = orden.cliente?.telefono ?? '';
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TituloHoja(titulo: 'Orden ${orden.codigoCorto}'),
              OpcionHoja(
                icono: Icons.tune_rounded,
                titulo: 'Editar prioridad, plazo y descuento',
                onTap: () => cerrarY(() => _editar(orden)),
              ),
              OpcionHoja(
                icono: Icons.sync_rounded,
                titulo: 'Cambiar estado',
                subtitulo: 'Ahora: ${StatusHelper.obtenerTexto(orden.estado)}',
                onTap: () => cerrarY(() => _cambiarEstado(orden)),
              ),
              OpcionHoja(
                icono: Icons.receipt_long_outlined,
                titulo: 'Ticket de la orden (80 mm)',
                onTap: () => cerrarY(() => _imprimir(orden)),
              ),
              OpcionHoja(
                icono: Icons.qr_code_2_rounded,
                titulo: 'Stickers de accesorios',
                subtitulo: '${orden.listaAccesorios.length + 1} stickers con QR',
                onTap: () => cerrarY(() => _imprimir(orden, pestana: 1)),
              ),
              if (telefono.isNotEmpty)
                OpcionHoja(
                  icono: Icons.phone_rounded,
                  titulo: 'Llamar al cliente',
                  subtitulo: telefono,
                  onTap: () => cerrarY(() => WhatsappService.realizarLlamada(telefono)),
                ),
              const SizedBox(height: 12),
            ],
          ),
        );
      },
    );
  }

  // ── Construcción ──

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(detalleOrdenProvider(widget.ordenId));
    final orden = state.orden;

    return Scaffold(
      backgroundColor: AppColors.fondoPrincipalOf(context),
      appBar: BarraApp(
        titulo: orden?.codigoCorto ?? 'Orden',
        subtitulo: orden == null
            ? null
            : 'Recibida ${DateFormatter.formatearDiaHoraIso(orden.createdAt)}',
        acciones: [
          if (orden != null)
            BotonIcono(
              icono: Icons.more_vert_rounded,
              tooltip: 'Más opciones',
              onPressed: () => _masOpciones(orden),
            ),
        ],
      ),
      body: orden == null
          ? (state.isLoading
              ? const Center(child: CircularProgressIndicator())
              : Center(
                  child: EstadoVacio(
                    icono: Icons.cloud_off_rounded,
                    titulo: 'No se pudo cargar la orden',
                    mensaje: state.errorMessage,
                    accion: BotonApp(
                      texto: 'Reintentar',
                      icono: Icons.refresh_rounded,
                      tipo: TipoBoton.tonal,
                      alto: 46,
                      onPressed: () => _notifier.cargarOrden(),
                    ),
                  ),
                ))
          : RefreshIndicator(
              onRefresh: () => _notifier.cargarOrden(),
              color: AppColors.primarioOf(context),
              backgroundColor: AppColors.fondoTarjetaOf(context),
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(AppTheme.margen, 8, AppTheme.margen, 24),
                children: [
                  Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 760),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          EntradaAnimada(
                            child: _TarjetaResumen(
                              orden: orden,
                              heroTag: widget.heroTag,
                              onEstado: () => _cambiarEstado(orden),
                              onWhatsapp: () => _opcionesWhatsapp(orden),
                              onImprimir: () => _imprimir(orden),
                            ),
                          ),
                          if (orden.estaVencida) ...[
                            const SizedBox(height: 12),
                            EntradaAnimada(
                              indice: 1,
                              child: BannerAviso(
                                tono: TonoBanner.peligro,
                                icono: Icons.warning_amber_rounded,
                                texto: 'Atrasada ${orden.diasDeRetraso} '
                                    '${orden.diasDeRetraso == 1 ? 'día' : 'días'}: se prometió para el '
                                    '${DateFormatter.formatearFechaCorta(orden.fechaPrometida)}.',
                                accion: 'Editar',
                                onAccion: () => _editar(orden),
                              ),
                            ),
                          ],
                          const SizedBox(height: 14),
                          EntradaAnimada(indice: 1, child: _TarjetaSeguimiento(orden: orden)),
                          const SizedBox(height: 14),
                          EntradaAnimada(indice: 2, child: _TarjetaCliente(orden: orden)),
                          const SizedBox(height: 14),
                          EntradaAnimada(indice: 3, child: _TarjetaEquipo(orden: orden)),
                          const SizedBox(height: 14),
                          EntradaAnimada(indice: 4, child: _TarjetaCobro(orden: orden)),
                          if ((orden.observaciones ?? '').trim().isNotEmpty) ...[
                            const SizedBox(height: 14),
                            EntradaAnimada(
                              indice: 5,
                              child: _TarjetaTexto(
                                titulo: 'Observaciones',
                                texto: orden.observaciones!.trim(),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
      bottomNavigationBar: orden == null
          ? null
          : _BarraSaldo(
              orden: orden,
              ocupado: state.isLoading,
              onPagar: () => _registrarPago(orden),
              onEntregar: () => _entregar(orden),
              onMarcarLista: () => _marcarListoYAvisar(orden),
              onTicket: () => _imprimir(orden),
              onEstado: () => _cambiarEstado(orden),
            ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════
//  Tarjetas del detalle
// ═══════════════════════════════════════════════════════════════════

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
                        StatusBadge(estado: orden.estado, onTap: onEstado),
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
                  onPressed: onEstado,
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

// ── Línea de tiempo ──

enum _TipoPaso { completado, actual, pendiente, cerrado }

class _Paso {
  final String titulo;
  final String? meta;
  final String? nota;
  final _TipoPaso tipo;

  const _Paso({required this.titulo, required this.tipo, this.meta, this.nota});
}

/// El recorrido de la orden por sus estados, con la fecha de cada paso según
/// el historial. El estado actual late suave.
class _TarjetaSeguimiento extends StatelessWidget {
  final OrdenModel orden;

  const _TarjetaSeguimiento({required this.orden});

  List<_Paso> _construirPasos() {
    const flujo = StatusHelper.flujoPrincipal;
    final estado = orden.estado.toLowerCase();

    // Última fecha registrada para cada estado.
    final fechas = <String, DateTime>{};
    for (final paso in orden.historial) {
      final fecha = paso.fecha;
      if (fecha == null) continue;
      final clave = paso.estadoNuevo.toLowerCase();
      final previa = fechas[clave];
      if (previa == null || fecha.isAfter(previa)) fechas[clave] = fecha;
    }
    final creada = DateTime.tryParse(orden.createdAt ?? '')?.toLocal();
    if (creada != null) fechas.putIfAbsent('pendiente', () => creada);

    final accesorios = orden.listaAccesorios;
    String? notaDe(String paso) {
      if (paso == 'pendiente') {
        return accesorios.isEmpty
            ? 'Ingresó sin accesorios'
            : 'Ingresó con ${accesorios.join(', ').toLowerCase()}';
      }
      if (paso == 'entregado' && orden.estaCerrada) return 'Equipo entregado al cliente';
      return null;
    }

    String? metaDe(String paso) {
      final fecha = fechas[paso];
      return fecha == null ? null : DateFormatter.formatearDiaHora(fecha);
    }

    final anormal = estado == 'cancelado' || estado == 'sin_reparacion';
    final pasos = <_Paso>[];

    if (anormal) {
      // Se muestran los pasos que la orden alcanzó y, al final, el cierre.
      var alcanzado = 0;
      for (var i = 0; i < flujo.length; i++) {
        if (fechas.containsKey(flujo[i])) alcanzado = math.max(alcanzado, i);
      }
      for (var i = 0; i <= alcanzado; i++) {
        pasos.add(_Paso(
          titulo: StatusHelper.obtenerTextoPaso(flujo[i]),
          tipo: _TipoPaso.completado,
          meta: metaDe(flujo[i]),
          nota: notaDe(flujo[i]),
        ));
      }
      pasos.add(_Paso(
        titulo: StatusHelper.obtenerTexto(estado),
        tipo: _TipoPaso.cerrado,
        meta: metaDe(estado),
      ));
      return pasos;
    }

    var actual = flujo.indexOf(estado);
    if (actual < 0) actual = 0;
    final terminado = estado == 'entregado';

    for (var i = 0; i < flujo.length; i++) {
      final _TipoPaso tipo;
      if (i < actual || (terminado && i == actual)) {
        tipo = _TipoPaso.completado;
      } else if (i == actual) {
        tipo = _TipoPaso.actual;
      } else {
        tipo = _TipoPaso.pendiente;
      }

      String? meta = tipo == _TipoPaso.pendiente ? null : metaDe(flujo[i]);
      if (tipo == _TipoPaso.actual && meta == null) {
        meta = 'Ahora · ${orden.tecnicoCorto}';
      } else if (tipo == _TipoPaso.actual) {
        meta = '$meta · ${orden.tecnicoCorto}';
      }

      pasos.add(_Paso(
        titulo: StatusHelper.obtenerTextoPaso(flujo[i]),
        tipo: tipo,
        meta: meta,
        nota: tipo == _TipoPaso.pendiente ? null : notaDe(flujo[i]),
      ));
    }
    return pasos;
  }

  @override
  Widget build(BuildContext context) {
    final pasos = _construirPasos();
    final prometida = orden.fechaPrometida ?? '';

    return TarjetaApp(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _TituloTarjeta(
            'Seguimiento',
            trailing: prometida.isEmpty
                ? null
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.event_outlined, size: 14, color: AppColors.textoSecundarioOf(context)),
                      const SizedBox(width: 4),
                      Text(
                        'Entrega ${DateFormatter.formatearFechaCorta(prometida)}',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: orden.estaVencida
                              ? AppColors.errorOf(context)
                              : AppColors.textoSecundarioOf(context),
                        ),
                      ),
                    ],
                  ),
          ),
          for (var i = 0; i < pasos.length; i++)
            _FilaPaso(
              paso: pasos[i],
              ultimo: i == pasos.length - 1,
              siguienteCompletado:
                  i < pasos.length - 1 && pasos[i + 1].tipo != _TipoPaso.pendiente,
            ),
        ],
      ),
    );
  }
}

class _FilaPaso extends StatelessWidget {
  final _Paso paso;
  final bool ultimo;
  final bool siguienteCompletado;

  const _FilaPaso({
    required this.paso,
    required this.ultimo,
    required this.siguienteCompletado,
  });

  @override
  Widget build(BuildContext context) {
    final oscuro = AppColors.isDark(context);
    final verde = StatusHelper.obtenerColorPunto('listo', isDark: oscuro);
    final rojo = AppColors.errorOf(context);
    final azul = AppColors.primarioOf(context);

    Widget punto;
    switch (paso.tipo) {
      case _TipoPaso.completado:
        punto = Container(
          width: 22,
          height: 22,
          decoration: BoxDecoration(color: verde, shape: BoxShape.circle),
          child: const Icon(Icons.check_rounded, size: 13, color: Colors.white),
        );
      case _TipoPaso.actual:
        punto = PuntoPulsante(
          color: azul,
          colorAnillo: AppColors.isDark(context)
              ? AppColors.primarioContenedor
              : const Color(0xFFC7D4FA),
        );
      case _TipoPaso.cerrado:
        punto = Container(
          width: 22,
          height: 22,
          decoration: BoxDecoration(color: rojo, shape: BoxShape.circle),
          child: const Icon(Icons.close_rounded, size: 13, color: Colors.white),
        );
      case _TipoPaso.pendiente:
        punto = Container(
          width: 22,
          height: 22,
          decoration: BoxDecoration(
            color: AppColors.fondoTarjetaOf(context),
            shape: BoxShape.circle,
            border: Border.all(
              color: oscuro ? AppColors.darkFondoBorde : const Color(0xFFCBD5E1),
              width: 1.5,
            ),
          ),
        );
    }

    final colorTitulo = switch (paso.tipo) {
      _TipoPaso.actual => azul,
      _TipoPaso.cerrado => rojo,
      _TipoPaso.pendiente => AppColors.textoMutedOf(context),
      _TipoPaso.completado => AppColors.textoPrincipalOf(context),
    };

    final lineaVerde = paso.tipo == _TipoPaso.completado && siguienteCompletado;

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 22,
            child: Column(
              children: [
                punto,
                if (!ultimo)
                  Expanded(
                    child: Center(
                      child: AnimatedContainer(
                        duration: AppTheme.duracionLarga,
                        width: 2,
                        color: lineaVerde ? verde : AppColors.fondoBordeOf(context),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: ultimo ? 0 : 16, top: 1),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    paso.titulo,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: paso.tipo == _TipoPaso.actual ? FontWeight.w700 : FontWeight.w600,
                      color: colorTitulo,
                    ),
                  ),
                  if (paso.meta != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        paso.meta!,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: AppColors.textoSecundarioOf(context),
                        ),
                      ),
                    ),
                  if (paso.nota != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        paso.nota!,
                        style: TextStyle(fontSize: 13, color: AppColors.textoCuerpoOf(context)),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Cliente, equipo y cobro ──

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

  const _TarjetaCobro({required this.orden});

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
          const _TituloTarjeta('Servicios y pagos'),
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
              etiqueta: '${pago.metodoFormateado} · ${DateFormatter.formatearFechaCorta(pago.createdAt)}',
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

// ── Barra fija inferior ──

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
