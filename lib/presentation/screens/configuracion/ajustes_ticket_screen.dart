import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/services/pdf_invoice_service.dart';
import '../../../core/services/sticker_label_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/models/ajustes_ticket_model.dart';
import '../../../data/models/orden_model.dart';
import '../../providers/app_providers.dart';
import '../../widgets/custom_text_field.dart';
import '../../widgets/ui_kit.dart';
import '../../widgets/vista_ticket.dart';

/// Ajustes del ticket y los stickers, sólo para el administrador: encabezado,
/// términos y condiciones, mensaje final, firma y tamaño de los stickers, con
/// la vista previa al lado (o en su pestaña, en el celular) que cambia
/// mientras se escribe.
///
/// Lo guardado vale para todos los equipos del taller.
class AjustesTicketScreen extends ConsumerStatefulWidget {
  const AjustesTicketScreen({super.key});

  @override
  ConsumerState<AjustesTicketScreen> createState() => _AjustesTicketScreenState();
}

class _AjustesTicketScreenState extends ConsumerState<AjustesTicketScreen> {
  late AjustesTicket _borrador;

  /// El borrador cambió y todavía no se guardó.
  bool _modificado = false;
  int _pestana = 0;
  bool _imprimiendo = false;

  final _razonSocial = TextEditingController();
  final _ruc = TextEditingController();
  final _subtitulo = TextEditingController();
  final _direccion = TextEditingController();
  final _celular = TextEditingController();
  final _email = TextEditingController();
  final _terminos = TextEditingController();
  final _pie = TextEditingController();

  late final _orden = ordenDeMuestra();
  late final _stickers = StickerLabelService.generarListaStickers(_orden);

  List<TextEditingController> get _controles =>
      [_razonSocial, _ruc, _subtitulo, _direccion, _celular, _email, _terminos, _pie];

  @override
  void initState() {
    super.initState();
    _llenar(ref.read(ajustesTicketProvider).ajustes);
    // Lo último del servidor, por si otro administrador lo cambió. Si llega
    // mientras se edita, no pisa lo escrito.
    ref.listenManual(ajustesTicketProvider, (previo, actual) {
      if (!_modificado && previo?.ajustes != actual.ajustes) {
        setState(() => _llenar(actual.ajustes));
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.read(ajustesTicketProvider.notifier).cargar();
    });
  }

  @override
  void dispose() {
    for (final c in _controles) {
      c.dispose();
    }
    super.dispose();
  }

  void _llenar(AjustesTicket a) {
    _borrador = a;
    _razonSocial.text = a.razonSocial;
    _ruc.text = a.ruc;
    _subtitulo.text = a.subtitulo;
    _direccion.text = a.direccion;
    _celular.text = a.celular;
    _email.text = a.email;
    _terminos.text = a.terminos;
    _pie.text = a.mensajePie;
  }

  void _cambiar(AjustesTicket nuevo) {
    setState(() {
      _borrador = nuevo;
      _modificado = nuevo != ref.read(ajustesTicketProvider).ajustes;
    });
  }

  Future<void> _guardar() async {
    final ok = await ref.read(ajustesTicketProvider.notifier).guardar(_borrador);
    if (!mounted) return;
    if (ok) {
      HapticFeedback.mediumImpact();
      setState(() => _modificado = false);
      mostrarAviso(context, 'Ajustes del ticket guardados', esExito: true);
    } else {
      mostrarAviso(
        context,
        ref.read(ajustesTicketProvider).error ?? 'No se pudieron guardar los ajustes',
        esError: true,
      );
    }
  }

  Future<void> _restablecer() async {
    final confirmado = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Restablecer ticket'),
        content: const Text(
          'Se vuelve al encabezado, los términos y los stickers de fábrica. '
          'No se guarda hasta que pulses Guardar.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text('Cancelar', style: TextStyle(color: AppColors.textoSecundarioOf(ctx))),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Restablecer'),
          ),
        ],
      ),
    );
    if (confirmado != true || !mounted) return;
    setState(() => _llenar(AjustesTicket.porDefecto));
    _cambiar(AjustesTicket.porDefecto);
  }

  Future<void> _imprimirPrueba() async {
    setState(() => _imprimiendo = true);
    try {
      await PdfInvoiceService.imprimirTicket(_orden, ajustes: _borrador);
    } catch (e) {
      if (mounted) mostrarAviso(context, 'No se pudo imprimir: $e', esError: true);
    } finally {
      if (mounted) setState(() => _imprimiendo = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final esAdmin = ref.watch(authProvider).tecnico?.esAdmin ?? false;
    final estado = ref.watch(ajustesTicketProvider);

    if (!esAdmin) {
      return Scaffold(
        backgroundColor: AppColors.fondoPrincipalOf(context),
        appBar: const BarraApp(titulo: 'Ticket y stickers'),
        body: const Center(
          child: EstadoVacio(
            icono: Icons.lock_outline_rounded,
            titulo: 'Sólo para el administrador',
            mensaje: 'Pide a un administrador que cambie el ticket.',
          ),
        ),
      );
    }

    return PopScope(
      canPop: !_modificado,
      onPopInvokedWithResult: (salio, _) async {
        if (salio) return;
        final descartar = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Cambios sin guardar'),
            content: const Text('¿Salir sin guardar los cambios del ticket?'),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: const Text('Seguir editando'),
              ),
              TextButton(
                style: TextButton.styleFrom(foregroundColor: AppColors.errorOf(ctx)),
                onPressed: () => Navigator.of(ctx).pop(true),
                child: const Text('Salir sin guardar'),
              ),
            ],
          ),
        );
        if (descartar == true && context.mounted) {
          setState(() => _modificado = false);
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        backgroundColor: AppColors.fondoPrincipalOf(context),
        appBar: BarraApp(
          titulo: 'Ticket y stickers',
          subtitulo: _modificado ? 'Cambios sin guardar' : 'Encabezado, términos y stickers',
          acciones: [
            IconButton(
              tooltip: 'Imprimir ticket de prueba',
              icon: _imprimiendo
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.print_outlined),
              onPressed: _imprimiendo ? null : _imprimirPrueba,
            ),
          ],
        ),
        body: LayoutBuilder(
          builder: (context, caja) {
            final formulario = _Formulario(
              ajustes: _borrador,
              razonSocial: _razonSocial,
              ruc: _ruc,
              subtitulo: _subtitulo,
              direccion: _direccion,
              celular: _celular,
              email: _email,
              terminos: _terminos,
              pie: _pie,
              onCambio: _cambiar,
            );
            final vista = _VistaPrevia(ajustes: _borrador, orden: _orden, stickers: _stickers);
            final aviso = estado.error == null || _modificado
                ? null
                : Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: BannerAviso(
                      tono: TonoBanner.peligro,
                      icono: Icons.cloud_off_rounded,
                      texto: estado.error!,
                    ),
                  );

            if (caja.maxWidth >= 900) {
              return AnchoMaximo(
                ancho: 1200,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(AppTheme.margen, 8, 8, 32),
                        children: [if (aviso != null) aviso, formulario],
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(8, 8, AppTheme.margen, 32),
                        children: [vista],
                      ),
                    ),
                  ],
                ),
              );
            }

            return ListView(
              padding: const EdgeInsets.fromLTRB(AppTheme.margen, 8, AppTheme.margen, 32),
              children: [
                if (aviso != null) aviso,
                SelectorSegmentado(
                  opciones: const ['Editar', 'Vista previa'],
                  seleccionado: _pestana,
                  onCambio: (i) => setState(() => _pestana = i),
                ),
                const SizedBox(height: 16),
                if (_pestana == 0) formulario else vista,
              ],
            );
          },
        ),
        bottomNavigationBar: BarraAccionInferior(
          child: Row(
            children: [
              Expanded(
                child: BotonApp(
                  texto: 'Restablecer',
                  icono: Icons.restart_alt_rounded,
                  tipo: TipoBoton.contorno,
                  onPressed: estado.guardando ? null : _restablecer,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: BotonApp(
                  key: const Key('guardar-ajustes-ticket'),
                  texto: 'Guardar',
                  icono: Icons.check_rounded,
                  cargando: estado.guardando,
                  onPressed: _modificado ? _guardar : null,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Los campos del ticket y de los stickers.
class _Formulario extends StatelessWidget {
  final AjustesTicket ajustes;
  final TextEditingController razonSocial;
  final TextEditingController ruc;
  final TextEditingController subtitulo;
  final TextEditingController direccion;
  final TextEditingController celular;
  final TextEditingController email;
  final TextEditingController terminos;
  final TextEditingController pie;
  final ValueChanged<AjustesTicket> onCambio;

  const _Formulario({
    required this.ajustes,
    required this.razonSocial,
    required this.ruc,
    required this.subtitulo,
    required this.direccion,
    required this.celular,
    required this.email,
    required this.terminos,
    required this.pie,
    required this.onCambio,
  });

  @override
  Widget build(BuildContext context) {
    const separacion = SizedBox(height: 12);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Bloque(
          titulo: 'Encabezado',
          icono: Icons.storefront_outlined,
          children: [
            SwitchListTile.adaptive(
              key: const Key('ajuste-logo'),
              contentPadding: EdgeInsets.zero,
              value: ajustes.mostrarLogo,
              onChanged: (v) => onCambio(ajustes.copyWith(mostrarLogo: v)),
              title: const Text('Mostrar logo'),
              subtitle: const Text('Sin logo, la razón social va como título'),
            ),
            separacion,
            CustomTextField(
              key: const Key('ajuste-razon-social'),
              controller: razonSocial,
              label: 'Razón social o nombre del taller',
              prefixIcon: Icons.badge_outlined,
              onChanged: (v) => onCambio(ajustes.copyWith(razonSocial: v)),
            ),
            separacion,
            Row(
              children: [
                Expanded(
                  child: CustomTextField(
                    key: const Key('ajuste-ruc'),
                    controller: ruc,
                    label: 'RUC',
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(11),
                    ],
                    onChanged: (v) => onCambio(ajustes.copyWith(ruc: v)),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: CustomTextField(
                    key: const Key('ajuste-celular'),
                    controller: celular,
                    label: 'Celular',
                    keyboardType: TextInputType.phone,
                    onChanged: (v) => onCambio(ajustes.copyWith(celular: v)),
                  ),
                ),
              ],
            ),
            separacion,
            CustomTextField(
              key: const Key('ajuste-subtitulo'),
              controller: subtitulo,
              label: 'Lema o rubro',
              hint: 'Ej. Servicio Técnico Especializado',
              onChanged: (v) => onCambio(ajustes.copyWith(subtitulo: v)),
            ),
            separacion,
            CustomTextField(
              key: const Key('ajuste-direccion'),
              controller: direccion,
              label: 'Dirección',
              prefixIcon: Icons.place_outlined,
              onChanged: (v) => onCambio(ajustes.copyWith(direccion: v)),
            ),
            separacion,
            CustomTextField(
              key: const Key('ajuste-email'),
              controller: email,
              label: 'Correo',
              prefixIcon: Icons.alternate_email_rounded,
              keyboardType: TextInputType.emailAddress,
              onChanged: (v) => onCambio(ajustes.copyWith(email: v)),
            ),
            const SizedBox(height: 6),
            Text(
              'Lo que dejes vacío no sale en el ticket.',
              style: TextStyle(fontSize: 12, color: AppColors.textoMutedOf(context)),
            ),
          ],
        ),
        _Bloque(
          titulo: 'Términos y condiciones',
          icono: Icons.gavel_rounded,
          children: [
            CustomTextField(
              key: const Key('ajuste-terminos'),
              controller: terminos,
              label: 'Una condición por línea',
              maxLines: 7,
              onChanged: (v) => onCambio(ajustes.copyWith(terminos: v)),
            ),
            const SizedBox(height: 6),
            Text(
              'Cada línea sale como un punto en el ticket. Déjalo vacío para no '
              'imprimir términos.',
              style: TextStyle(fontSize: 12, color: AppColors.textoMutedOf(context)),
            ),
          ],
        ),
        _Bloque(
          titulo: 'Pie del ticket',
          icono: Icons.short_text_rounded,
          children: [
            SwitchListTile.adaptive(
              key: const Key('ajuste-firma'),
              contentPadding: EdgeInsets.zero,
              value: ajustes.mostrarFirma,
              onChanged: (v) => onCambio(ajustes.copyWith(mostrarFirma: v)),
              title: const Text('Línea para la firma del cliente'),
            ),
            separacion,
            CustomTextField(
              key: const Key('ajuste-pie'),
              controller: pie,
              label: 'Mensaje final',
              hint: 'La primera línea sale en negrita',
              maxLines: 3,
              onChanged: (v) => onCambio(ajustes.copyWith(mensajePie: v)),
            ),
          ],
        ),
        _Bloque(
          titulo: 'Stickers',
          icono: Icons.qr_code_2_rounded,
          children: [
            SelectorSegmentado(
              opciones: const ['Compacto: QR y N°', 'Completo'],
              seleccionado: ajustes.stickerCompacto ? 0 : 1,
              onCambio: (i) => onCambio(ajustes.copyWith(stickerCompacto: i == 0)),
            ),
            const SizedBox(height: 8),
            Text(
              ajustes.stickerCompacto
                  ? 'Sólo el QR, el número de orden y el código (EQUIPO, ACC-01). '
                      'Al pie del ticket salen de dos en dos.'
                  : 'Con la descripción del equipo o accesorio, el cliente y la fecha.',
              style: TextStyle(fontSize: 12, color: AppColors.textoMutedOf(context)),
            ),
            const SizedBox(height: 14),
            const TituloCampo('Medida de la etiqueta (rollo de stickers)'),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final clave in AjustesTicket.formatosSticker.keys)
                  ChoiceChip(
                    key: Key('formato-$clave'),
                    label: Text(AjustesTicket.etiquetaFormato(clave)),
                    selected: ajustes.formatoSticker == clave,
                    onSelected: (_) => onCambio(ajustes.copyWith(formatoSticker: clave)),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Debe coincidir con las etiquetas que tiene la impresora.',
              style: TextStyle(fontSize: 12, color: AppColors.textoMutedOf(context)),
            ),
          ],
        ),
      ],
    );
  }
}

/// Un grupo de campos con su título, dentro de una tarjeta.
class _Bloque extends StatelessWidget {
  final String titulo;
  final IconData icono;
  final List<Widget> children;

  const _Bloque({required this.titulo, required this.icono, required this.children});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: TarjetaApp(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(icono, size: 19, color: AppColors.primarioOf(context)),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    titulo,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textoPrincipalOf(context),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ...children,
          ],
        ),
      ),
    );
  }
}

/// El ticket de muestra y un sticker suelto, con el borrador sin guardar.
class _VistaPrevia extends StatelessWidget {
  final AjustesTicket ajustes;
  final OrdenModel orden;
  final List<StickerItem> stickers;

  const _VistaPrevia({required this.ajustes, required this.orden, required this.stickers});

  @override
  Widget build(BuildContext context) {
    final titulo = TextStyle(
      fontSize: 12,
      fontWeight: FontWeight.w600,
      letterSpacing: 0.6,
      color: AppColors.textoSecundarioOf(context),
    );
    final (ancho, alto) = ajustes.medidaSticker;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('VISTA PREVIA · TICKET DE 80 MM', style: titulo),
        const SizedBox(height: 12),
        VistaTicket(orden: orden, ajustes: ajustes, stickers: stickers),
        const SizedBox(height: 24),
        Text(
          'STICKER DEL ROLLO · ${AjustesTicket.etiquetaFormato(ajustes.formatoSticker).toUpperCase()}',
          style: titulo,
        ),
        const SizedBox(height: 12),
        // Proporcional a la medida elegida: 5 px por mm.
        Center(
          child: SizedBox(
            width: ancho * 5,
            height: alto * 5,
            child: FittedBox(
              fit: BoxFit.contain,
              child: SizedBox(
                width: ancho * 5,
                child: StickerImpreso(
                  item: stickers.first,
                  compacto: ajustes.stickerCompacto,
                  tamanoQr: (alto * 5) - 34,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
