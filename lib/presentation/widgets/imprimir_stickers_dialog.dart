import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/services/pdf_invoice_service.dart';
import '../../core/services/sticker_label_service.dart';
import '../../core/theme/app_theme.dart';
import '../../data/models/ajustes_ticket_model.dart';
import '../../data/models/orden_model.dart';
import 'orden_extras.dart';
import 'ui_kit.dart';
import 'vista_ticket.dart';

/// Pantalla de impresión, como en el diseño: el ticket de la orden en 80 mm
/// y los stickers del equipo y de cada accesorio, con la medida y el
/// contenido que fijó el administrador.
class ImprimirScreen extends StatefulWidget {
  final OrdenModel orden;

  /// 0 abre el ticket y 1 los stickers.
  final int pestanaInicial;

  const ImprimirScreen({super.key, required this.orden, this.pestanaInicial = 0});

  @override
  State<ImprimirScreen> createState() => _ImprimirScreenState();
}

class _ImprimirScreenState extends State<ImprimirScreen> {
  late int _pestana = widget.pestanaInicial == 1 ? 1 : 0;
  late final List<StickerItem> _items = StickerLabelService.generarListaStickers(widget.orden);
  late final Set<int> _seleccion = {for (var i = 0; i < _items.length; i++) i};
  int _copias = 1;
  bool _imprimiendo = false;

  /// Si el ticket lleva al pie los stickers recortables.
  bool _conStickers = true;

  bool get _todosMarcados => _seleccion.length == _items.length;

  Future<void> _ejecutar(Future<void> Function() accion) async {
    setState(() => _imprimiendo = true);
    try {
      await accion();
    } catch (e) {
      if (mounted) mostrarAviso(context, 'No se pudo imprimir: $e', esError: true);
    } finally {
      if (mounted) setState(() => _imprimiendo = false);
    }
  }

  Future<void> _imprimirStickers() async {
    if (_seleccion.isEmpty) {
      mostrarAviso(context, 'Marca al menos un sticker para imprimir');
      return;
    }
    final indices = _seleccion.toList()..sort();
    final aImprimir = [
      for (final i in indices)
        for (var c = 0; c < _copias; c++) _items[i],
    ];
    await _ejecutar(
      () => StickerLabelService.imprimirStickers(
        items: aImprimir,
        tituloTrabajo: 'Stickers_${widget.orden.codigoCorto}',
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cantidad = _seleccion.length * _copias;

    return Scaffold(
      backgroundColor: AppColors.fondoPrincipalOf(context),
      appBar: BarraApp(
        titulo: 'Imprimir',
        subtitulo: '${widget.orden.codigoCorto} · ${widget.orden.clienteNombreCompleto}',
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(AppTheme.margen, 8, AppTheme.margen, 24),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const _TarjetaImpresora(),
                  const SizedBox(height: 16),
                  SelectorSegmentado(
                    opciones: ['Orden de servicio', 'Stickers (${_items.length})'],
                    seleccionado: _pestana,
                    onCambio: (i) => setState(() => _pestana = i),
                  ),
                  const SizedBox(height: 18),
                  AnimatedSwitcher(
                    duration: AppTheme.duracionMedia,
                    switchInCurve: AppTheme.curvaSalida,
                    transitionBuilder: (hijo, animacion) => FadeTransition(
                      opacity: animacion,
                      child: SlideTransition(
                        position: Tween<Offset>(
                          begin: const Offset(0, 0.03),
                          end: Offset.zero,
                        ).animate(animacion),
                        child: hijo,
                      ),
                    ),
                    layoutBuilder: (actual, anteriores) => Stack(
                      alignment: Alignment.topCenter,
                      children: [...anteriores, if (actual != null) actual],
                    ),
                    child: _pestana == 0
                        ? Column(
                            key: const ValueKey('ticket'),
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              TarjetaApp(
                                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                                child: SwitchListTile.adaptive(
                                  key: const Key('ticket-con-stickers'),
                                  value: _conStickers,
                                  onChanged: (v) => setState(() => _conStickers = v),
                                  title: const Text('Incluir stickers al final'),
                                  subtitle: Text(
                                    '${_items.length} recortables: equipo y accesorios, en la misma impresión',
                                  ),
                                ),
                              ),
                              const SizedBox(height: 18),
                              VistaTicket(
                                orden: widget.orden,
                                stickers: _conStickers ? _items : const [],
                              ),
                            ],
                          )
                        : _VistaStickers(
                            key: const ValueKey('stickers'),
                            items: _items,
                            seleccion: _seleccion,
                            copias: _copias,
                            onAlternar: (i) => setState(() {
                              if (!_seleccion.remove(i)) _seleccion.add(i);
                            }),
                            onCopias: (n) => setState(() => _copias = n),
                          ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: BarraAccionInferior(
        child: _pestana == 0
            ? Row(
                children: [
                  Expanded(
                    child: BotonApp(
                      texto: 'Compartir',
                      icono: Icons.share_outlined,
                      tipo: TipoBoton.contorno,
                      onPressed: _imprimiendo
                          ? null
                          : () => _ejecutar(() => PdfInvoiceService.compartirTicket(widget.orden)),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: BotonApp(
                      texto: 'Imprimir ticket',
                      icono: Icons.print_rounded,
                      cargando: _imprimiendo,
                      onPressed: () => _ejecutar(
                        () => PdfInvoiceService.imprimirTicket(widget.orden, conStickers: _conStickers),
                      ),
                    ),
                  ),
                ],
              )
            : Row(
                children: [
                  Expanded(
                    child: BotonApp(
                      texto: _todosMarcados ? 'Ninguno' : 'Todo',
                      tipo: TipoBoton.contorno,
                      onPressed: () => setState(() {
                        if (_todosMarcados) {
                          _seleccion.clear();
                        } else {
                          _seleccion.addAll([for (var i = 0; i < _items.length; i++) i]);
                        }
                      }),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: BotonApp(
                      texto: cantidad == 1 ? 'Imprimir 1 sticker' : 'Imprimir $cantidad stickers',
                      icono: Icons.print_rounded,
                      cargando: _imprimiendo,
                      onPressed: cantidad == 0 ? null : _imprimirStickers,
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

/// Aviso de cómo se elige la impresora.
class _TarjetaImpresora extends StatelessWidget {
  const _TarjetaImpresora();

  @override
  Widget build(BuildContext context) {
    final verde = AppColors.exitoOf(context);
    return TarjetaApp(
      child: Row(
        children: [
          IconoCuadro(
            icono: Icons.print_outlined,
            color: verde,
            fondo: verde.withValues(alpha: AppColors.isDark(context) ? 0.18 : 0.12),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Impresora térmica',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textoPrincipalOf(context),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Ticket de 80 mm · stickers de ${AjustesTicket.etiquetaFormato(AjustesTicket.vigentes.value.formatoSticker)}. Elige la impresora en el siguiente paso.',
                  style: TextStyle(fontSize: 12.5, color: AppColors.textoSecundarioOf(context)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════
//  Vista previa de los stickers
// ═══════════════════════════════════════════════════════════════════

class _VistaStickers extends StatelessWidget {
  final List<StickerItem> items;
  final Set<int> seleccion;
  final int copias;
  final ValueChanged<int> onAlternar;
  final ValueChanged<int> onCopias;

  const _VistaStickers({
    super.key,
    required this.items,
    required this.seleccion,
    required this.copias,
    required this.onAlternar,
    required this.onCopias,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'VISTA PREVIA · ${AjustesTicket.etiquetaFormato(AjustesTicket.vigentes.value.formatoSticker).toUpperCase()}',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.6,
            color: AppColors.textoSecundarioOf(context),
          ),
        ),
        const SizedBox(height: 10),
        for (var i = 0; i < items.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: EntradaAnimada(
              indice: i,
              child: _StickerPrevio(
                item: items[i],
                seleccionado: seleccion.contains(i),
                onTap: () => onAlternar(i),
              ),
            ),
          ),
        const SizedBox(height: 4),
        Row(
          children: [
            Expanded(
              child: Text(
                'Copias por sticker',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: AppColors.textoCuerpoOf(context),
                ),
              ),
            ),
            Container(
              decoration: BoxDecoration(
                color: AppColors.fondoTarjetaOf(context),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.fondoBordeOf(context)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: 'Menos copias',
                    icon: const Icon(Icons.remove_rounded, size: 18),
                    color: AppColors.primarioOf(context),
                    onPressed: copias > 1 ? () => onCopias(copias - 1) : null,
                  ),
                  SizedBox(
                    width: 28,
                    child: Text(
                      '$copias',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textoPrincipalOf(context),
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Más copias',
                    icon: const Icon(Icons.add_rounded, size: 18),
                    color: AppColors.primarioOf(context),
                    onPressed: copias < 9 ? () => onCopias(copias + 1) : null,
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// Un sticker tal como sale impreso: siempre negro sobre blanco, también en
/// el tema oscuro, porque representa el papel.
class _StickerPrevio extends StatelessWidget {
  final StickerItem item;
  final bool seleccionado;
  final VoidCallback onTap;

  const _StickerPrevio({
    required this.item,
    required this.seleccionado,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          AnimatedOpacity(
            duration: AppTheme.duracionCorta,
            opacity: seleccionado ? 1 : 0.45,
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                boxShadow: AppColors.sombraTarjeta(context),
              ),
              child: StickerImpreso(
                item: item,
                compacto: AjustesTicket.vigentes.value.stickerCompacto,
              ),
            ),
          ),
          Positioned(
            top: -8,
            right: -8,
            child: AnimatedScale(
              scale: seleccionado ? 1 : 0,
              duration: AppTheme.duracionCorta,
              curve: Curves.easeOutBack,
              child: Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  color: AppColors.primarioOf(context),
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.fondoPrincipalOf(context), width: 2),
                ),
                child: const Icon(Icons.check_rounded, size: 14, color: Colors.white),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

