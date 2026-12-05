import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/especificaciones_pc.dart';
import '../../../core/services/pdf_invoice_service.dart';
import '../../../core/services/whatsapp_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/utils/date_formatter.dart';
import '../../../core/utils/status_helper.dart';
import '../../../data/models/orden_model.dart';
import '../../../data/models/servicio_catalogo_model.dart';
import '../../providers/app_providers.dart';
import '../../widgets/aviso_conexion.dart';
import '../../widgets/change_status_dialog.dart';
import '../../widgets/create_service_dialog.dart';
import '../../widgets/edit_orden_dialog.dart';
import '../../widgets/imprimir_stickers_dialog.dart';
import '../../widgets/orden_extras.dart';
import '../../widgets/register_payment_dialog.dart';
import '../../widgets/selector_servicios_sheet.dart';
import '../../widgets/status_badge.dart';
import '../../widgets/ui_kit.dart';

part 'detalle/barra_saldo.dart';
part 'detalle/seguimiento.dart';
part 'detalle/tarjetas.dart';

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

  /// El aviso de éxito, con la advertencia de que se subirá después si el
  /// cambio se guardó sin conexión.
  String _exito(String texto) => ref.read(detalleOrdenProvider(widget.ordenId)).ultimoCambioEnCola
      ? '$texto${DetalleOrdenNotifier.avisoSinConexion}'
      : texto;

  // ── Estado ──

  Future<void> _cambiarEstado(OrdenModel orden) async {
    // Una orden entregada, cancelada o sin reparación queda cerrada.
    if (!StatusHelper.admiteCambioDeEstado(orden.estado)) {
      mostrarAviso(
        context,
        'La orden está ${StatusHelper.obtenerTexto(orden.estado).toLowerCase()} '
        'y quedó cerrada: su estado ya no se puede cambiar',
      );
      return;
    }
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
      _exito('Estado cambiado a ${StatusHelper.obtenerTexto(nuevo)}'),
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
      mostrarAviso(context, _exito('Orden entregada'), esExito: true);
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
          onSave: (partes, nota) async {
            final ok = await _notifier.registrarCobro(partes, nota: nota);
            if (!ok && mounted) {
              mostrarAviso(context, _error ?? 'No se pudo registrar el pago', esError: true);
            }
            return ok;
          },
        ),
      ),
    );
    if (pagado == true && mounted) {
      mostrarAviso(context, _exito('Pago registrado'), esExito: true);
    }
  }

  void _editar(OrdenModel orden) {
    showDialog<void>(
      context: context,
      builder: (ctx) => EditOrdenDialog(
        orden: orden,
        onGuardar: (cambios) async {
          final ok = await _notifier.actualizarOrden(cambios);
          if (!mounted) return ok;
          if (ok) {
            mostrarAviso(context, _exito('Orden actualizada'), esExito: true);
          } else {
            mostrarAviso(context, _error ?? 'No se pudo actualizar la orden', esError: true);
          }
          return ok;
        },
      ),
    );
  }

  Future<void> _editarServicios(OrdenModel orden, {Set<int>? seleccion}) async {
    final idsIniciales = seleccion ??
        orden.itemsServicio.map((i) => i.servicioId).whereType<int>().toSet();
    final resultado = await mostrarHoja<ResultadoSelectorServicios>(
      context,
      builder: (_) => SelectorServiciosSheet(
        seleccionInicial: idsIniciales,
        tipoEquipo: orden.equipo?.tipo,
      ),
    );
    if (!mounted || resultado == null) return;

    if (resultado.crearNuevo) {
      // Se espera a que el diálogo se cierre: si la hoja se abriera desde
      // onSave, el pop del diálogo la cerraría a ella.
      ServicioCatalogoModel? creado;
      await showDialog<bool>(
        context: context,
        builder: (ctx) => CreateServiceDialog(
          tipoEquipoInicial: orden.equipo?.tipo,
          onSave: (nuevo) async {
            creado = await ref.read(catalogoProvider.notifier).agregarServicio(nuevo);
            if (creado == null && mounted) {
              mostrarAviso(
                context,
                ref.read(catalogoProvider).errorMessage ?? 'No se pudo crear el servicio',
                esError: true,
              );
            }
            return creado != null;
          },
        ),
      );
      if (!mounted) return;
      // Vuelve a la lista con lo que ya estaba marcado y el servicio nuevo.
      final nuevo = creado;
      await _editarServicios(
        orden,
        seleccion: {...resultado.seleccion, if (nuevo != null) nuevo.id},
      );
      return;
    }

    final todos = ref.read(catalogoProvider).todosLosServicios;
    final elegidos = todos.where((s) => resultado.seleccion.contains(s.id)).toList();
    final ok = await _notifier.actualizarServicios(elegidos);
    if (!mounted) return;
    if (ok) {
      HapticFeedback.mediumImpact();
      mostrarAviso(context, 'Servicios actualizados', esExito: true);
    } else {
      mostrarAviso(context, _error ?? 'No se pudieron actualizar los servicios', esError: true);
    }
  }

  /// Sólo el administrador: pasa la orden a otro técnico.
  Future<void> _asignarTecnico(OrdenModel orden) async {
    final config = ref.read(configuracionProvider.notifier);
    if (ref.read(configuracionProvider).tecnicos.isEmpty) await config.cargarTecnicos();
    if (!mounted) return;

    final elegido = await mostrarHoja<int>(
      context,
      builder: (ctx) {
        final tecnicos = ref.read(configuracionProvider).tecnicos;
        final actual = orden.tecnicoId ?? orden.tecnico?.id;
        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * 0.8),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const TituloHoja(
                    titulo: 'Asignar técnico',
                    subtitulo: 'La orden aparecerá en las órdenes de quien elijas',
                  ),
                  if (tecnicos.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(AppTheme.margen),
                      child: Text('No se pudo cargar la lista de técnicos.'),
                    ),
                  for (final t in tecnicos)
                    OpcionHoja(
                      icono: t.id == actual ? Icons.check_circle_rounded : Icons.person_outline_rounded,
                      titulo: t.nombreCompleto,
                      subtitulo: [
                        t.esAdmin ? 'Administrador' : 'Técnico',
                        if (t.id == actual) 'asignado ahora',
                      ].join(' · '),
                      onTap: () => Navigator.of(ctx).pop(t.id),
                    ),
                  const SizedBox(height: 12),
                ],
              ),
            ),
          ),
        );
      },
    );

    if (elegido == null || elegido == (orden.tecnicoId ?? orden.tecnico?.id)) return;
    final ok = await _notifier.actualizarOrden({'tecnico_id': elegido});
    if (!mounted) return;
    if (ok) {
      mostrarAviso(context, _exito('Técnico asignado'), esExito: true);
    } else {
      mostrarAviso(
        context,
        ref.read(detalleOrdenProvider(widget.ordenId)).errorMessage ?? 'No se pudo asignar el técnico',
        esError: true,
      );
    }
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
              if (!orden.estaCerrada)
                OpcionHoja(
                  icono: Icons.build_circle_outlined,
                  titulo: orden.itemsServicio.isEmpty ? 'Agregar servicios' : 'Editar servicios',
                  onTap: () => cerrarY(() => _editarServicios(orden)),
                ),
              if (StatusHelper.admiteCambioDeEstado(orden.estado))
                OpcionHoja(
                  icono: Icons.sync_rounded,
                  titulo: 'Cambiar estado',
                  subtitulo: 'Ahora: ${StatusHelper.obtenerTexto(orden.estado)}',
                  onTap: () => cerrarY(() => _cambiarEstado(orden)),
                ),
              if (ref.read(authProvider).tecnico?.esAdmin ?? false)
                OpcionHoja(
                  icono: Icons.engineering_outlined,
                  titulo: 'Asignar técnico',
                  subtitulo: 'Ahora: ${orden.tecnicoCorto}',
                  onTap: () => cerrarY(() => _asignarTecnico(orden)),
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

    // Al subir los cambios o volver la conexión, se trae la orden real.
    ref.listen<int>(
      servicioOfflineProvider.select((s) => s.version),
      (_, __) => _notifier.cargarOrden(),
    );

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
      body: AvisoConexion(
        ordenId: widget.ordenId,
        child: orden == null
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
                  LayoutBuilder(
                    builder: (context, caja) {
                      const separacion = SizedBox(height: 14);

                      // Lo que identifica la orden y su avance.
                      final principal = <Widget>[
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
                        separacion,
                        EntradaAnimada(indice: 1, child: _TarjetaSeguimiento(orden: orden)),
                      ];

                      // Los datos de consulta: cliente, equipo y cobro.
                      final datos = <Widget>[
                        EntradaAnimada(indice: 2, child: _TarjetaCliente(orden: orden)),
                        separacion,
                        EntradaAnimada(indice: 3, child: _TarjetaEquipo(orden: orden)),
                        separacion,
                        EntradaAnimada(
                          indice: 4,
                          child: _TarjetaCobro(
                            orden: orden,
                            onEditarServicios:
                                orden.estaCerrada ? null : () => _editarServicios(orden),
                          ),
                        ),
                        if ((orden.observaciones ?? '').trim().isNotEmpty) ...[
                          separacion,
                          EntradaAnimada(
                            indice: 5,
                            child: _TarjetaTexto(
                              titulo: 'Observaciones',
                              texto: orden.observaciones!.trim(),
                            ),
                          ),
                        ],
                      ];

                      // En un monitor van lado a lado; en el celular, apilados.
                      if (caja.maxWidth >= 940) {
                        return AnchoMaximo(
                          ancho: 1200,
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: principal,
                                ),
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: datos,
                                ),
                              ),
                            ],
                          ),
                        );
                      }

                      return AnchoMaximo(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [...principal, separacion, ...datos],
                        ),
                      );
                    },
                  ),
                ],
              ),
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
            ),
    );
  }
}
