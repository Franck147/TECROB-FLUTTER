import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_constants.dart';
import '../../core/constants/especificaciones_pc.dart';
import '../../core/services/pdf_invoice_service.dart';
import '../../core/services/sticker_label_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/currency_formatter.dart';
import '../../core/utils/date_formatter.dart';
import '../../data/models/orden_model.dart';
import 'orden_extras.dart';
import 'ui_kit.dart';

/// Pantalla de impresión, como en el diseño: el ticket de la orden en 80 mm
/// y los stickers de 50 × 30 mm del equipo y de cada accesorio.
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
                              _VistaTicket(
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
                  'Ticket de 80 mm · stickers de 50 × 30 mm. Elige la impresora en el siguiente paso.',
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
          'VISTA PREVIA · 50 × 30 MM',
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

  static const Color _tinta = Color(0xFF111827);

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
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: _tinta, width: 1.5),
                boxShadow: AppColors.sombraTarjeta(context),
              ),
              child: Row(
                children: [
                  const Icon(Icons.qr_code_2_rounded, size: 84, color: _tinta),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Image.asset(
                          AppConstants.logoImpresionAsset,
                          height: 24,
                          filterQuality: FilterQuality.medium,
                          semanticLabel: 'TecrobSys',
                          errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                        ),
                        const SizedBox(height: 6),
                        // Código y etiqueta en líneas separadas, como en el
                        // sticker impreso.
                        Text(
                          item.ordenCodigo,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w700,
                            color: _tinta,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                          decoration: BoxDecoration(
                            color: _tinta,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            item.codigo,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.4,
                              color: Colors.white,
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          item.subtitulo,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: _tinta,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          item.clienteNombre,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12, color: Color(0xFF475569)),
                        ),
                        Text(
                          item.fecha,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: _tinta,
                          ),
                        ),
                        const Text(
                          AppConstants.empresaEmail,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 11, color: Color(0xFF475569)),
                        ),
                      ],
                    ),
                  ),
                ],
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

// ═══════════════════════════════════════════════════════════════════
//  Vista previa del ticket de 80 mm
// ═══════════════════════════════════════════════════════════════════

/// Réplica en pantalla del ticket que genera [PdfInvoiceService], para ver
/// lo que se va a imprimir antes de mandarlo a la impresora.
class _VistaTicket extends StatelessWidget {
  final OrdenModel orden;

  /// Los stickers recortables que van al pie; vacío si no se incluyen.
  final List<StickerItem> stickers;

  const _VistaTicket({required this.orden, this.stickers = const []});

  static const Color _tinta = Color(0xFF111827);
  static const Color _tinta2 = Color(0xFF4B5563);

  @override
  Widget build(BuildContext context) {
    final cliente = orden.cliente;
    final equipo = orden.equipo;
    final accesorios = orden.listaAccesorios;

    return Center(
      child: Container(
        constraints: const BoxConstraints(maxWidth: 320),
        padding: const EdgeInsets.fromLTRB(22, 24, 22, 24),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(4),
          boxShadow: const [
            BoxShadow(color: Color(0x1A000000), blurRadius: 24, offset: Offset(0, 8)),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Image.asset(
                AppConstants.logoImpresionAsset,
                width: 184,
                filterQuality: FilterQuality.medium,
                semanticLabel: 'TecrobSys',
                errorBuilder: (_, __, ___) => const Text(
                  'TECROBSYS',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 2,
                    color: _tinta,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            const Text(
              AppConstants.empresaRazonSocial,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: _tinta),
            ),
            const SizedBox(height: 2),
            const Text(
              'RUC: ${AppConstants.empresaRuc}\n'
              '${AppConstants.empresaSubtitulo}\n'
              '${AppConstants.empresaDireccion}\n'
              'Cel: ${AppConstants.empresaCelular} · ${AppConstants.empresaEmail}',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 11, height: 1.45, color: _tinta2),
            ),
            const _Guiones(),
            const Text(
              'ORDEN DE SERVICIO',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                letterSpacing: 1,
                color: _tinta,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              orden.codigoCorto,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w700, color: _tinta),
            ),
            Text(
              '${DateFormatter.formatearFechaHora(orden.createdAt)} · ${orden.tecnicoCorto}',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 11, color: _tinta2),
            ),
            const SizedBox(height: 8),
            const Center(child: Icon(Icons.qr_code_2_rounded, size: 120, color: _tinta)),
            const SizedBox(height: 4),
            Text(
              'Entrega estimada: ${(orden.fechaPrometida ?? '').trim().isEmpty ? 'Por definir' : DateFormatter.formatearFechaCorta(orden.fechaPrometida)}',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: _tinta),
            ),
            const _Guiones(),
            const _Seccion('CLIENTE'),
            _Fila('Nombre', cliente?.nombreCompleto ?? '—'),
            if ((cliente?.dni ?? '').isNotEmpty) _Fila('DNI', cliente!.dni!),
            _Fila('Celular', cliente?.telefono ?? '—'),
            const _Seccion('EQUIPO'),
            _Fila('Tipo', equipo?.tipoFormateado ?? '—'),
            _Fila('Marca / modelo', equipo?.nombreCompleto ?? '—'),
            if ((equipo?.numeroSerie ?? '').isNotEmpty) _Fila('N° de serie', equipo!.numeroSerie!),
            for (final (etiqueta, valor) in EspecificacionesPc.leer(equipo?.especificaciones))
              _Fila(etiqueta, valor),
            if ((equipo?.descripcionGeneral ?? '').trim().isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  'Estado al recibir: ${equipo!.descripcionGeneral!.trim()}',
                  style: const TextStyle(fontSize: 11.5, height: 1.35, color: _tinta2),
                ),
              ),
            const _Seccion('FALLA REPORTADA'),
            Text(
              (equipo?.desperfecto ?? '').trim().isEmpty ? '—' : equipo!.desperfecto!.trim(),
              style: const TextStyle(fontSize: 12, height: 1.4, color: _tinta),
            ),
            const _Seccion('ACCESORIOS (CON STICKER)'),
            if (accesorios.isEmpty)
              const Text('Sin accesorios', style: TextStyle(fontSize: 12, color: _tinta))
            else
              for (var i = 0; i < accesorios.length; i++)
                _Fila(codigoAccesorio(i), accesorios[i]),
            const _Seccion('SERVICIO Y PRESUPUESTO'),
            if (orden.itemsServicio.isEmpty)
              const Text(
                'Se cotiza después del diagnóstico.',
                style: TextStyle(fontSize: 12, color: _tinta),
              )
            else
              for (final item in orden.itemsServicio)
                _Fila(
                  item.cantidad > 1
                      ? '${item.cantidad} × ${item.servicio?.nombre ?? 'Servicio'}'
                      : (item.servicio?.nombre ?? 'Servicio'),
                  CurrencyFormatter.format(item.subtotal),
                ),
            if (orden.descuento > 0) ...[
              _Fila('Subtotal', CurrencyFormatter.format(orden.subtotal)),
              _Fila('Descuento', '- ${CurrencyFormatter.format(orden.descuento)}'),
            ],
            _Fila('Total', CurrencyFormatter.format(orden.total)),
            if (orden.totalPagado > 0)
              _Fila('Pagado', '- ${CurrencyFormatter.format(orden.totalPagado)}'),
            _Fila(
              orden.saldoPendiente < -0.009 ? 'A FAVOR' : 'SALDO',
              CurrencyFormatter.format(orden.saldoPendiente.abs()),
              negrita: true,
            ),
            if ((orden.observaciones ?? '').trim().isNotEmpty) ...[
              const _Seccion('OBSERVACIONES'),
              Text(
                orden.observaciones!.trim(),
                style: const TextStyle(fontSize: 12, height: 1.4, color: _tinta),
              ),
            ],
            const _Guiones(),
            const Text(
              '• Garantía de 30 días sobre el trabajo realizado.\n'
              '• Equipos no retirados en 60 días se consideran en abandono.\n'
              '• No nos responsabilizamos por información no respaldada.',
              style: TextStyle(fontSize: 10, height: 1.45, color: _tinta2),
            ),
            const SizedBox(height: 28),
            Center(child: Container(width: 180, height: 1, color: _tinta)),
            const SizedBox(height: 4),
            const Text(
              'Firma del cliente',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 10, color: _tinta2),
            ),
            if (stickers.isNotEmpty) ...[
              const SizedBox(height: 14),
              const _Guiones(),
              const Text(
                'STICKERS DEL EQUIPO Y ACCESORIOS',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: _tinta),
              ),
              const Text(
                'Recortar por la línea punteada y pegar en cada pieza',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 10, color: _tinta2),
              ),
              const SizedBox(height: 10),
              for (final item in stickers) ...[
                _StickerRecortable(item: item),
                const _Guiones(),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

/// Réplica en pantalla del sticker recortable que va al pie del ticket.
class _StickerRecortable extends StatelessWidget {
  final StickerItem item;

  const _StickerRecortable({required this.item});

  static const Color _tinta = Color(0xFF111827);

  @override
  Widget build(BuildContext context) {
    final pie = [item.fecha, if ((item.clienteTelefono ?? '').trim().isNotEmpty) item.clienteTelefono!.trim()];
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: _tinta, width: 1.2),
      ),
      child: Row(
        children: [
          const Icon(Icons.qr_code_2_rounded, size: 76, color: _tinta),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.ordenCodigo,
                  maxLines: 1,
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: _tinta),
                ),
                const SizedBox(height: 3),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(color: _tinta, borderRadius: BorderRadius.circular(4)),
                  child: Text(
                    item.codigo,
                    style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: Colors.white),
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  item.subtitulo,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: _tinta),
                ),
                Text(
                  item.clienteNombre,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11, color: Color(0xFF475569)),
                ),
                Text(
                  pie.join(' · '),
                  maxLines: 1,
                  style: const TextStyle(fontSize: 11, color: Color(0xFF475569)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Guiones extends StatelessWidget {
  const _Guiones();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 12),
      child: LineaPunteada(color: Color(0xFF9CA3AF)),
    );
  }
}

class _Seccion extends StatelessWidget {
  final String texto;

  const _Seccion(this.texto);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 10, bottom: 5),
      child: Text(
        texto,
        style: const TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.8,
          color: Color(0xFF6B7280),
        ),
      ),
    );
  }
}

class _Fila extends StatelessWidget {
  final String etiqueta;
  final String valor;
  final bool negrita;

  const _Fila(this.etiqueta, this.valor, {this.negrita = false});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            etiqueta,
            style: TextStyle(
              fontSize: 12,
              fontWeight: negrita ? FontWeight.w700 : FontWeight.w400,
              color: negrita ? _VistaTicket._tinta : _VistaTicket._tinta2,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              valor,
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: negrita ? 14 : 12,
                fontWeight: FontWeight.w700,
                color: _VistaTicket._tinta,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
