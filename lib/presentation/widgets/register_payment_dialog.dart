import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/constants/app_colors.dart';
import '../../core/services/whatsapp_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/currency_formatter.dart';
import '../../core/utils/date_formatter.dart';
import '../../core/utils/validacion_pago.dart';
import '../../data/models/orden_model.dart';
import '../../data/models/pago_model.dart';
import 'custom_text_field.dart';
import 'orden_extras.dart';
import 'selector_metodo_pago.dart';
import 'ui_kit.dart';

/// Pantalla de cobro, como en el diseño: el desglose de la orden, el método
/// de pago en recuadros, el monto y el aviso opcional por WhatsApp.
///
/// Con Yape o Plin pide el número de operación. Se puede agregar un segundo
/// método (pago mixto, p. ej. efectivo + Yape): cada uno con su monto, y la
/// suma no puede pasar del saldo.
///
/// [onSave] recibe las partes del cobro (una o dos) y puede devolver un
/// `Future<bool>`: con false la pantalla sigue abierta para corregir. Al
/// guardar se cierra devolviendo true.
class RegistrarPagoScreen extends StatefulWidget {
  final double saldoPendiente;
  final Function(List<PartePago> partes, String? nota) onSave;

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
  final _operacionController = TextEditingController();
  final _monto2Controller = TextEditingController();
  final _operacion2Controller = TextEditingController();
  final _notaController = TextEditingController();
  String _metodo = 'efectivo';
  String _metodo2 = 'yape';
  bool _mixto = false;
  bool _enviarWhatsapp = true;
  bool _guardando = false;

  /// Problema del cobro en conjunto (la suma), que no es de un solo campo.
  String? _errorCobro;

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
    _operacionController.dispose();
    _monto2Controller.dispose();
    _operacion2Controller.dispose();
    _notaController.dispose();
    super.dispose();
  }

  double get _monto => leerMonto(_montoController.text) ?? 0.0;
  double get _monto2 => _mixto ? (leerMonto(_monto2Controller.text) ?? 0.0) : 0.0;
  double get _total => _monto + _monto2;

  List<PartePago> get _partes => [
        PartePago(
          monto: _monto,
          metodo: _metodo,
          numeroOperacion: requiereNumeroOperacion(_metodo)
              ? limpiarNumeroOperacion(_operacionController.text)
              : null,
        ),
        if (_mixto)
          PartePago(
            monto: _monto2,
            metodo: _metodo2,
            numeroOperacion: requiereNumeroOperacion(_metodo2)
                ? limpiarNumeroOperacion(_operacion2Controller.text)
                : null,
          ),
      ];

  /// Activa o quita el segundo método. Al activarlo se parte el saldo: lo
  /// que falte para completarlo pasa al segundo método.
  void _alternarMixto() {
    setState(() {
      _mixto = !_mixto;
      _errorCobro = null;
      if (_mixto) {
        _metodo2 = _metodo == 'efectivo' ? 'yape' : 'efectivo';
        final resto = widget.saldoPendiente - _monto;
        _monto2Controller.text = resto > toleranciaCobro ? resto.toStringAsFixed(2) : '';
      } else {
        _monto2Controller.clear();
        _operacion2Controller.clear();
      }
    });
  }

  String? _validarMonto(String? val) {
    final n = leerMonto(val);
    if (n == null) return (val ?? '').trim().isEmpty ? 'Ingresa un monto' : 'Monto inválido';
    if (n <= 0) return 'Monto inválido';
    // Cobrar por encima del saldo deja la orden con saldo negativo, que es lo
    // que aparecía en el panel como un importe en rojo sin explicación.
    if (n > widget.saldoPendiente + toleranciaCobro) {
      return 'No puedes cobrar más de ${CurrencyFormatter.format(widget.saldoPendiente)}';
    }
    return null;
  }

  Future<void> _submit() async {
    final camposOk = _formKey.currentState!.validate();
    final partes = _partes;
    final problema = camposOk ? validarCobro(partes, widget.saldoPendiente) : null;
    setState(() => _errorCobro = problema);
    if (!camposOk || problema != null) {
      HapticFeedback.mediumImpact();
      return;
    }

    final nota = _notaController.text.trim().isNotEmpty ? _notaController.text.trim() : null;
    final total = _total;

    setState(() => _guardando = true);
    var ok = true;
    final resultado = widget.onSave(partes, nota);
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
          monto: total,
          metodo: partes.map((p) => etiquetaMetodoPago(p.metodo)).join(' + '),
          saldo: widget.saldoPendiente - total,
        ),
      );
    }
    Navigator.of(context).pop(true);
  }

  /// Campo del número de operación, sólo para Yape y Plin.
  Widget _campoOperacion({
    required Key key,
    required TextEditingController controller,
    required String metodo,
  }) {
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: CustomTextField(
        key: key,
        controller: controller,
        label: 'N° de operación ${etiquetaMetodoPago(metodo)} *',
        hint: 'Ej. 01234567',
        prefixIcon: Icons.tag_rounded,
        keyboardType: TextInputType.visiblePassword,
        textCapitalization: TextCapitalization.characters,
        inputFormatters: [
          FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9\s\-]')),
          LengthLimitingTextInputFormatter(largoMaximoOperacion + 6),
        ],
        validator: (valor) => validarNumeroOperacion(metodo, valor),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final orden = widget.orden;
    final saldo = widget.saldoPendiente;
    final resto = saldo - _total;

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
                    child: _Desglose(orden: orden, saldo: saldo),
                  ),
                  const SizedBox(height: 22),
                  TituloCampo(_mixto ? 'Primer método de pago' : 'Método de pago'),
                  SelectorMetodoPago(
                    key: const Key('metodo-pago-1'),
                    seleccionado: _metodo,
                    onCambio: (metodo) => setState(() {
                      _metodo = metodo;
                      _errorCobro = null;
                    }),
                  ),
                  const SizedBox(height: 20),
                  CustomTextField(
                    key: const Key('monto-pago'),
                    controller: _montoController,
                    label: _mixto ? 'Monto en ${etiquetaMetodoPago(_metodo)}' : 'Monto recibido',
                    hint: '0.00',
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    prefixIcon: Icons.attach_money_rounded,
                    estiloTexto: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textoPrincipalOf(context),
                    ),
                    onChanged: (_) => setState(() => _errorCobro = null),
                    validator: _validarMonto,
                  ),
                  if (!_mixto && (_monto - saldo).abs() > toleranciaCobro && saldo > 0)
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: () => setState(() {
                          _montoController.text = saldo.toStringAsFixed(2);
                          _errorCobro = null;
                        }),
                        child: Text('Cobrar todo (${CurrencyFormatter.format(saldo)})'),
                      ),
                    ),
                  if (requiereNumeroOperacion(_metodo))
                    _campoOperacion(
                      key: const Key('operacion-pago'),
                      controller: _operacionController,
                      metodo: _metodo,
                    ),
                  const SizedBox(height: 14),
                  if (!_mixto)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        key: const Key('agregar-metodo'),
                        onPressed: _alternarMixto,
                        icon: const Icon(Icons.add_rounded, size: 18),
                        label: const Text('Agregar otro método (pago mixto)'),
                      ),
                    )
                  else ...[
                    TituloCampo(
                      'Segundo método de pago',
                      trailing: TextButton(
                        key: const Key('quitar-metodo'),
                        onPressed: _alternarMixto,
                        child: const Text('Quitar'),
                      ),
                    ),
                    SelectorMetodoPago(
                      key: const Key('metodo-pago-2'),
                      seleccionado: _metodo2,
                      onCambio: (metodo) => setState(() {
                        _metodo2 = metodo;
                        _errorCobro = null;
                      }),
                    ),
                    const SizedBox(height: 20),
                    CustomTextField(
                      key: const Key('monto-pago-2'),
                      controller: _monto2Controller,
                      label: 'Monto en ${etiquetaMetodoPago(_metodo2)}',
                      hint: '0.00',
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      prefixIcon: Icons.attach_money_rounded,
                      onChanged: (_) => setState(() => _errorCobro = null),
                      validator: _validarMonto,
                    ),
                    if (requiereNumeroOperacion(_metodo2))
                      _campoOperacion(
                        key: const Key('operacion-pago-2'),
                        controller: _operacion2Controller,
                        metodo: _metodo2,
                      ),
                    const SizedBox(height: 14),
                    TarjetaApp(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          FilaDato(
                            etiqueta: 'Total del cobro',
                            valor: CurrencyFormatter.format(_total),
                            destacado: true,
                          ),
                          FilaDato(
                            etiqueta: resto < -toleranciaCobro ? 'Excede el saldo en' : 'Queda por cobrar',
                            valor: CurrencyFormatter.format(resto.abs()),
                            colorValor: resto < -toleranciaCobro ? AppColors.errorOf(context) : null,
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (_errorCobro != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Text(
                        _errorCobro!,
                        key: const Key('error-cobro'),
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppColors.errorOf(context),
                        ),
                      ),
                    ),
                  const SizedBox(height: 14),
                  CustomTextField(
                    controller: _notaController,
                    label: 'Nota (opcional)',
                    hint: 'Ej. pagó la mitad con Yape',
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
          texto: 'Confirmar pago · ${CurrencyFormatter.format(_total)}',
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
          etiqueta: '${pago.metodoConOperacion} · ${DateFormatter.formatearFechaCorta(pago.createdAt)}',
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
