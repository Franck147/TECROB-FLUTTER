import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/services/pdf_invoice_service.dart';
import '../../../core/services/sticker_label_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/models/orden_model.dart';
import '../../providers/app_providers.dart';
import '../../widgets/create_tecnico_dialog.dart';
import '../../widgets/ui_kit.dart';
import '../../widgets/vista_ticket.dart';
import 'ajustes_ticket_screen.dart';

/// Ajustes del taller: impresión de prueba y, para el administrador, el
/// equipo de técnicos. La cuenta y la apariencia viven en la pestaña "Más".
class ConfiguracionScreen extends ConsumerStatefulWidget {
  const ConfiguracionScreen({super.key});

  @override
  ConsumerState<ConfiguracionScreen> createState() => _ConfiguracionScreenState();
}

class _ConfiguracionScreenState extends ConsumerState<ConfiguracionScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _cargarTecnicosSiEsAdmin();
    });
  }

  void _cargarTecnicosSiEsAdmin() {
    final auth = ref.read(authProvider);
    if (auth.tecnico != null && auth.tecnico!.esAdmin) {
      ref.read(configuracionProvider.notifier).cargarTecnicos();
    }
  }

  /// Orden ficticia para las pruebas de impresión.
  OrdenModel get _ordenDePrueba => ordenDeMuestra();

  Future<void> _probarSticker() async {
    try {
      final items = StickerLabelService.generarListaStickers(_ordenDePrueba);
      await StickerLabelService.imprimirStickers(
        items: items.take(2).toList(),
        tituloTrabajo: 'Stickers_de_prueba_TecrobSys',
      );
    } catch (e) {
      if (mounted) mostrarAviso(context, 'Error en la impresión de prueba: $e', esError: true);
    }
  }

  Future<void> _probarTicket() async {
    try {
      await PdfInvoiceService.imprimirTicket(_ordenDePrueba);
    } catch (e) {
      if (mounted) mostrarAviso(context, 'Error en la impresión de prueba: $e', esError: true);
    }
  }

  void _abrirDialogoNuevoTecnico() {
    showDialog<void>(
      context: context,
      builder: (ctx) => CreateTecnicoDialog(
        onSave: ({
          required String nombre,
          required String apellido,
          required String email,
          required String password,
          required String rol,
        }) async {
          final ok = await ref.read(configuracionProvider.notifier).crearTecnico(
                nombre: nombre,
                apellido: apellido,
                email: email,
                password: password,
                rol: rol,
              );
          if (!mounted) return;
          mostrarAviso(
            context,
            ok
                ? 'Técnico creado con éxito'
                : (ref.read(configuracionProvider).errorMessage ?? 'No se pudo crear el técnico'),
            esExito: ok,
            esError: !ok,
          );
        },
      ),
    );
  }

  Future<void> _confirmarDesactivarTecnico(int tecnicoId, String nombreTecnico) async {
    final miId = ref.read(authProvider).tecnico?.id;
    if (miId == tecnicoId) {
      mostrarAviso(context, 'No puedes desactivar tu propia cuenta.', esError: true);
      return;
    }

    final confirmado = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Desactivar técnico'),
        content: Text('¿Dar de baja a "$nombreTecnico"? Ya no podrá ingresar al sistema.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text('Cancelar', style: TextStyle(color: AppColors.textoSecundarioOf(ctx))),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: AppColors.errorOf(ctx)),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Desactivar'),
          ),
        ],
      ),
    );

    if (confirmado != true) return;
    final ok = await ref.read(configuracionProvider.notifier).desactivarTecnico(tecnicoId);
    if (!mounted) return;
    mostrarAviso(
      context,
      ok
          ? 'Técnico desactivado'
          : (ref.read(configuracionProvider).errorMessage ?? 'No se pudo desactivar el técnico'),
      esExito: ok,
      esError: !ok,
    );
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authProvider);
    final configState = ref.watch(configuracionProvider);
    final esAdmin = authState.tecnico?.esAdmin ?? false;

    return Scaffold(
      backgroundColor: AppColors.fondoPrincipalOf(context),
      appBar: const BarraApp(
        titulo: 'Ajustes del taller',
        subtitulo: 'Impresión y equipo de trabajo',
      ),
      body: AnchoMaximo(child: ListView(
        padding: const EdgeInsets.fromLTRB(AppTheme.margen, 8, AppTheme.margen, 40),
        children: [
          EntradaAnimada(
            child: TarjetaApp(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      IconoCuadro(
                        icono: Icons.print_outlined,
                        color: AppColors.exitoOf(context),
                        fondo: AppColors.exitoOf(context).withValues(alpha: 0.12),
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
                            Text(
                              'Ticket de 80 mm y stickers con QR',
                              style: TextStyle(
                                fontSize: 12.5,
                                color: AppColors.textoSecundarioOf(context),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'La impresora se elige en el diálogo de impresión del sistema. '
                    'En Android, las térmicas Bluetooth funcionan a través de su '
                    'servicio de impresión (por ejemplo, RawBT).',
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.4,
                      color: AppColors.textoCuerpoOf(context),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: BotonApp(
                          texto: 'Sticker de prueba',
                          icono: Icons.qr_code_2_rounded,
                          tipo: TipoBoton.contorno,
                          alto: 46,
                          tamanoTexto: 13.5,
                          onPressed: _probarSticker,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: BotonApp(
                          texto: 'Ticket de prueba',
                          icono: Icons.receipt_long_outlined,
                          tipo: TipoBoton.tonal,
                          alto: 46,
                          tamanoTexto: 13.5,
                          onPressed: _probarTicket,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          if (esAdmin) ...[
            const SizedBox(height: 12),
            TarjetaApp(
              key: const Key('abrir-ajustes-ticket'),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const AjustesTicketScreen()),
              ),
              child: Row(
                children: [
                  IconoCuadro(
                    icono: Icons.tune_rounded,
                    color: AppColors.primarioOf(context),
                    fondo: AppColors.primarioContenedorOf(context),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Ticket y stickers',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textoPrincipalOf(context),
                          ),
                        ),
                        Text(
                          'Encabezado, términos y tamaño de stickers, con vista previa',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: AppColors.textoSecundarioOf(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    Icons.chevron_right_rounded,
                    color: AppColors.textoSecundarioOf(context),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            EncabezadoSeccion(
              titulo: 'Técnicos',
              accion: '+ Nuevo técnico',
              onAccion: _abrirDialogoNuevoTecnico,
            ),
            const SizedBox(height: 12),
            if (configState.isLoading && configState.tecnicos.isEmpty)
              const ListaEsqueleto(cantidad: 2, padding: EdgeInsets.zero)
            else if (configState.tecnicos.isEmpty)
              const TarjetaApp(
                child: EstadoVacio(
                  icono: Icons.engineering_outlined,
                  titulo: 'Sin técnicos adicionales',
                  mensaje: 'Agrega a tu equipo con "Nuevo técnico".',
                ),
              )
            else
              for (var i = 0; i < configState.tecnicos.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: EntradaAnimada(
                    indice: i + 1,
                    child: TarjetaApp(
                      padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
                      child: Row(
                        children: [
                          AvatarIniciales(
                            nombre: configState.tecnicos[i].nombreCompleto,
                            fondo: configState.tecnicos[i].esAdmin
                                ? AppColors.primarioOf(context)
                                : AppColors.primarioContenedorOf(context),
                            colorTexto: configState.tecnicos[i].esAdmin
                                ? Colors.white
                                : AppColors.primarioOf(context),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  configState.tecnicos[i].nombreCompleto,
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.textoPrincipalOf(context),
                                  ),
                                ),
                                Text(
                                  '${configState.tecnicos[i].email} · '
                                  '${configState.tecnicos[i].esAdmin ? 'Administrador' : 'Técnico'}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: AppColors.textoSecundarioOf(context),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: 'Desactivar',
                            icon: Icon(
                              Icons.person_remove_outlined,
                              color: AppColors.errorOf(context),
                              size: 21,
                            ),
                            onPressed: () => _confirmarDesactivarTecnico(
                              configState.tecnicos[i].id,
                              configState.tecnicos[i].nombreCompleto,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
          ],
        ],
      )),
    );
  }
}
