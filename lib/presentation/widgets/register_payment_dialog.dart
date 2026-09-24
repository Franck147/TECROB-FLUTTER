import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/constants/app_colors.dart';
import '../../core/services/whatsapp_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/currency_formatter.dart';
import '../../core/utils/date_formatter.dart';
import '../../data/models/orden_model.dart';
import 'custom_text_field.dart';
import 'orden_extras.dart';
import 'selector_metodo_pago.dart';
import 'ui_kit.dart';

/// Margen para que los céntimos de redondeo no bloqueen un cobro que en la
/// práctica cancela la deuda.
const double _tolerancia = 0.01;

/// Pantalla de cobro, como en el diseño: el desglose de la orden, el método
/// de pago en recuadros, el monto y el aviso opcional por WhatsApp.
///
/// [onSave] puede devolver un `Future<bool>`: con false la pantalla sigue
/// abierta para corregir. Al guardar se cierra devolviendo true.
class RegistrarPagoScreen extends StatefulWidget {
  final double saldoPendiente;
  final Function(double monto, String metodo, String? nota) onSave;

  /// La orden que se cobra. Sin ella sólo se muestra el saldo.
  final OrdenModel? orden;

  const RegistrarPagoScreen({
    super.key,
    required this.saldoPendiente,
    required this.onSave,
    this.orden,
  });

  @override
  State<RegistrarPagoScreen> createState() => _RegistrarPagoScreenState();
}

class _RegistrarPagoScreenState extends State<RegistrarPagoScreen> {
  final _formKey = GlobalKey<FormState>();
  final _montoController = TextEditingController();
  final _notaController = TextEditingController();
  String _metodo = 'efectivo';
  bool _enviarWhatsapp = true;
  bool _guardando = false;

  String get _telefono => widget.orden?.cliente?.telefono?.trim() ?? '';

  @override
  void initState() {
    super.initState();
    // Se sugiere el saldo completo, que es el cobro más común.
    if (widget.saldoPendiente > 0) {
      _montoController.text = widget.saldoPendiente.toStringAsFixed(2);
    }
  }

  @override
  void dispose() {
    _montoController.dispose();
    _notaController.dispose();
    super.dispose();
  }

  double get _monto =>
      double.tryParse(_montoController.text.trim().replaceAll(',', '.')) ?? 0.0;

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) {
      HapticFeedback.mediumImpact();
      return;
    }
    final monto = _monto;
    if (monto <= 0) return;
    if (monto > widget.saldoPendiente + _tolerancia) return;

    final nota = _notaController.text.trim().isNotEmpty ? _notaController.text.trim() : null;

    setState(() => _guardando = true);
    var ok = true;
    final resultado = widget.onSave(monto, _metodo, nota);
    if (resultado is Future) {
      final valor = await resultado;
      if (valor is bool) ok = valor;
    }
    if (!mounted) return;
    setState(() => _guardando = false);
    if (!ok) return;

    HapticFeedback.mediumImpact();
    final orden = widget.orden;
    if (orden != null && _enviarWhatsapp && _telefono.isNotEmpty) {
      WhatsappService.abrirChat(
        telefono: _telefono,
        mensaje: WhatsappService.generarMensajePago(
          nombreCliente: orden.cliente?.nombre ?? 'cliente',
          numeroOrden: orden.codigoCorto,
          monto: monto,
          metodo: etiquetaMetodoPago(_metodo),
          saldo: widget.saldoPendiente - monto,
        ),
      );
    }
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final orden = widget.orden;

    return Scaffold(
      backgroundColor: AppColors.fondoPrincipalOf(context),
      appBar: BarraApp(
        titulo: 'Registrar pago',
        subtitulo: orden == null ? null : '${orden.codigoCorto} · ${orden.clienteNombreCompleto}',
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(AppTheme.margen, 8, AppTheme.margen, 24),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  EntradaAnimada(
                    child: _Desglose(orden: orden, saldo: widget.saldoPendiente),
                  ),
                  const SizedBox(height: 22),
                  const TituloCampo('Método de pago'),
                  SelectorMetodoPago(
                    seleccionado: _metodo,
                    onCambio: (metodo) => setState(() => _metodo = metodo),
                  ),
                  const SizedBox(height: 20),
                  CustomTextField(
                    controller: _montoController,
                    label: 'Monto recibido',
                    hint: '0.00',
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    prefixIcon: Icons.attach_money_rounded,
                    estiloTexto: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textoPrincipalOf(context),
                    ),
                    onChanged: (_) => setState(() {}),
                    validator: (val) {
                      if (val == null || val.trim().isEmpty) {
                        return 'Ingresa un monto';
                      }
                      final n = double.tryParse(val.trim().replaceAll(',', '.'));
                      if (n == null || n <= 0) {
                        return 'Monto inválido';
                      }
                      // Cobrar por encima del saldo deja la orden con saldo
                      // negativo, que es lo que aparecía en el panel como un
                      // importe en rojo sin explicación.
                      if (n > widget.saldoPendiente + _tolerancia) {
                        return 'No puedes cobrar más de '
                            '${CurrencyFormatter.format(widget.saldoPendiente)}';
                      }
                      return null;
                    },
                  ),
                  if ((_monto - widget.saldoPendiente).abs() > _tolerancia &&
                      widget.saldoPendiente > 0)
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: () => setState(() {
                          _montoController.text = widget.saldoPendiente.toStringAsFixed(2);
                        }),
                        child: Text('Cobrar todo (${CurrencyFormatter.format(widget.saldoPendiente)})'),
                      ),
                    ),
                  const SizedBox(height: 14),
                  CustomTextField(
                    controller: _notaController,
                    label: 'Nota o N° de operación (opcional)',
                    hint: 'Ej. operación Yape 123456',
                    prefixIcon: Icons.notes_rounded,
                    maxLines: 2,
                  ),
                  if (orden != null && _telefono.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    TarjetaApp(
                      padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
                      onTap: () => setState(() => _enviarWhatsapp = !_enviarWhatsapp),
                      child: Row(
                        children: [
                          IconoCuadro(
                            icono: Icons.chat_rounded,
                            color: AppColors.verdeWhatsappTextoOf(context),
                            fondo: AppColors.verdeWhatsappFondoOf(context),
                            tamano: 36,
                            tamanoIcono: 18,
                            radio: 10,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Comprobante por WhatsApp',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.textoPrincipalOf(context),
                                  ),
                                ),
                                Text(
                                  'Al $_telefono',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: AppColors.textoSecundarioOf(context),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Switch(
                            value: _enviarWhatsapp,
                            onChanged: (valor) => setState(() => _enviarWhatsapp = valor),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
      bottomNavigationBar: BarraAccionInferior(
        child: BotonApp(
          key: const Key('confirmar-pago'),
          texto: 'Confirmar pago · ${CurrencyFormatter.format(_monto)}',
          icono: Icons.check_rounded,
          cargando: _guardando,
          onPressed: _submit,
        ),
      ),
    );
  }
}

/// Desglose de la orden: servicios, total, pagos previos y saldo a cobrar.
class _Desglose extends StatelessWidget {
  final OrdenModel? orden;
  final double saldo;

  const _Desglose({required this.orden, required this.saldo});

  @override
  Widget build(BuildContext context) {
    final orden = this.orden;
    final filas = <Widget>[];

    if (orden != null) {
      for (final item in orden.itemsServicio) {
        filas.add(FilaDato(
          etiqueta: item.servicio?.nombre ?? 'Servicio',
          valor: CurrencyFormatter.format(item.subtotal),
        ));
      }
      if (orden.itemsServicio.isNotEmpty) {
        filas.add(Divider(height: 18, color: AppColors.bordeSuaveOf(context)));
      }
      if (orden.descuento > 0) {
        filas.add(FilaDato(
          etiqueta: 'Descuento',
          valor: '– ${CurrencyFormatter.format(orden.descuento)}',
        ));
      }
      filas.add(FilaDato(
        etiqueta: 'Total',
        valor: CurrencyFormatter.format(orden.total),
        destacado: true,
      ));
      for (final pago in orden.pagos) {
        filas.add(FilaDato(
          etiqueta: '${pago.metodoFormateado} · ${DateFormatter.formatearFechaCorta(pago.createdAt)}',
          valor: '– ${CurrencyFormatter.format(pago.monto)}',
          colorValor: AppColors.exitoOf(context),
        ));
      }
      filas.add(const Padding(
        padding: EdgeInsets.symmetric(vertical: 10),
        child: LineaPunteada(),
      ));
    }

    filas.add(FilaDato(
      etiqueta: 'Saldo a cobrar',
      valor: CurrencyFormatter.format(saldo),
      destacado: true,
      tamanoValor: 24,
      colorValor: AppColors.primarioOf(context),
    ));

    return TarjetaApp(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: filas,
      ),
    );
  }
}
