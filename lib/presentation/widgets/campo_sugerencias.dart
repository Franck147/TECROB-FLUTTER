import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/constants/app_colors.dart';
import '../../core/utils/uppercase_formatter.dart';

/// Campo de texto que despliega una lista de sugerencias, como un "select"
/// en el que además se puede escribir.
///
/// Al tocarlo muestra todas las [opciones]; al escribir, sólo las que
/// contienen lo escrito. Si ninguna sirve, el texto escrito a mano vale igual:
/// así el técnico elige rápido las marcas de siempre sin quedar atado a ellas.
class CampoSugerencias extends StatefulWidget {
  final TextEditingController controller;
  final String label;
  final String? hint;
  final List<String> opciones;
  final String? Function(String?)? validator;

  /// Se llama al escribir y al elegir una sugerencia.
  final ValueChanged<String>? onChanged;

  /// Formateadores opcionales para la entrada de texto.
  final List<TextInputFormatter>? inputFormatters;

  /// Modo de capitalización para teclados en pantalla.
  final TextCapitalization textCapitalization;

  /// Si es true, todo lo digitado o seleccionado se fuerza a mayúsculas.
  final bool soloMayusculas;

  /// Estilo compacto con etiqueta flotante (`labelText`) y `isDense: true`.
  final bool denso;

  /// Permite deshabilitar la edición si es necesario.
  final bool habilitado;

  /// Clave opcional para el `TextFormField` interno.
  final Key? fieldKey;

  const CampoSugerencias({
    super.key,
    required this.controller,
    required this.label,
    required this.opciones,
    this.hint,
    this.validator,
    this.onChanged,
    this.inputFormatters,
    this.textCapitalization = TextCapitalization.words,
    this.soloMayusculas = false,
    this.denso = false,
    this.habilitado = true,
    this.fieldKey,
  });

  @override
  State<CampoSugerencias> createState() => _CampoSugerenciasState();
}

class _CampoSugerenciasState extends State<CampoSugerencias> {
  final _foco = FocusNode();
  final _portalController = OverlayPortalController();
  bool _ocultoPorSeleccion = false;
  bool _actualizandoInternamente = false;

  @override
  void initState() {
    super.initState();
    _foco.addListener(_alCambiarFoco);
    widget.controller.addListener(_alCambiarTexto);
  }

  @override
  void didUpdateWidget(covariant CampoSugerencias oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_alCambiarTexto);
      widget.controller.addListener(_alCambiarTexto);
    }
    if (!listEquals(oldWidget.opciones, widget.opciones) ||
        oldWidget.habilitado != widget.habilitado) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _sincronizarOverlay();
      });
    }
  }

  @override
  void dispose() {
    _foco.removeListener(_alCambiarFoco);
    widget.controller.removeListener(_alCambiarTexto);
    _foco.dispose();
    super.dispose();
  }

  void _alCambiarFoco() {
    if (_foco.hasFocus) {
      _ocultoPorSeleccion = false;
    }
    _sincronizarOverlay();
  }

  void _alCambiarTexto() {
    if (!_actualizandoInternamente) {
      _ocultoPorSeleccion = false;
    }
    _sincronizarOverlay();
  }

  void _sincronizarOverlay() {
    if (!mounted) return;
    final mostrar = widget.habilitado &&
        _foco.hasFocus &&
        !_ocultoPorSeleccion &&
        _filtrar(widget.controller.value).isNotEmpty;
    if (mostrar) {
      if (!_portalController.isShowing) _portalController.show();
    } else {
      if (_portalController.isShowing) _portalController.hide();
    }
  }

  void _seleccionar(String opcion) {
    final texto = widget.soloMayusculas ? opcion.toUpperCase() : opcion;
    _actualizandoInternamente = true;
    _ocultoPorSeleccion = true;
    widget.controller.value = TextEditingValue(
      text: texto,
      selection: TextSelection.collapsed(offset: texto.length),
    );
    _actualizandoInternamente = false;
    _sincronizarOverlay();
    _foco.unfocus();
    widget.onChanged?.call(texto);
  }

  Iterable<String> _filtrar(TextEditingValue valor) {
    final q = valor.text.trim().toLowerCase();
    if (q.isEmpty) return widget.opciones;
    // Si lo escrito ya es exactamente una opción, se ofrece la lista entera:
    // quien vuelve al campo quiere cambiar de opción, no ver una sola.
    if (widget.opciones.any((o) => o.toLowerCase() == q)) return widget.opciones;
    final empiezan = <String>[];
    final contienen = <String>[];
    for (final opcion in widget.opciones) {
      final o = opcion.toLowerCase();
      if (o.startsWith(q)) {
        empiezan.add(opcion);
      } else if (o.contains(q)) {
        contienen.add(opcion);
      }
    }
    return [...empiezan, ...contienen];
  }

  Widget _construirOverlay(BuildContext context, OverlayChildLayoutInfo layoutInfo) {
    if (layoutInfo.childPaintTransform.determinant() == 0.0) {
      return const SizedBox.shrink();
    }

    final fieldSize = layoutInfo.childSize;
    final invertTransform = layoutInfo.childPaintTransform.clone()..invert();
    final mediaQueryPadding = MediaQuery.paddingOf(context);
    final viewInsets = MediaQuery.viewInsetsOf(context);
    final overlayRect = mediaQueryPadding.deflateRect(
      viewInsets.deflateRect(Offset.zero & layoutInfo.overlaySize),
    );
    final overlayRectInField = MatrixUtils.transformRect(invertTransform, overlayRect);
    final spaceBelow = overlayRectInField.bottom - fieldSize.height;
    final maxHeight = math.min(232.0, math.max(spaceBelow, 120.0));
    final transform = layoutInfo.childPaintTransform.clone()
      ..translateByDouble(0.0, fieldSize.height, 0, 1);

    return Transform(
      transform: transform,
      child: Align(
        alignment: Alignment.topLeft,
        child: TextFieldTapRegion(
          child: ExcludeFocus(
            child: ValueListenableBuilder<TextEditingValue>(
              valueListenable: widget.controller,
              builder: (context, valorActual, _) {
                final opciones = _filtrar(valorActual).toList();
                if (opciones.isEmpty) return const SizedBox.shrink();

                return Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Material(
                    color: AppColors.fondoTarjetaOf(context),
                    elevation: 8,
                    shadowColor: Colors.black.withValues(alpha: 0.25),
                    clipBehavior: Clip.antiAlias,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: BorderSide(color: AppColors.fondoBordeOf(context)),
                    ),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        maxHeight: maxHeight,
                        maxWidth: math.max(fieldSize.width, 160),
                      ),
                      child: ListView.builder(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        shrinkWrap: true,
                        itemCount: opciones.length,
                        itemBuilder: (context, i) {
                          final opcion = opciones[i];
                          final elegida =
                              opcion.toLowerCase() == valorActual.text.trim().toLowerCase();
                          return InkWell(
                            onTap: () => _seleccionar(opcion),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 11,
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      widget.soloMayusculas ? opcion.toUpperCase() : opcion,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 14.5,
                                        fontWeight:
                                            elegida ? FontWeight.w600 : FontWeight.w500,
                                        color: elegida
                                            ? AppColors.primarioOf(context)
                                            : AppColors.textoPrincipalOf(context),
                                      ),
                                    ),
                                  ),
                                  if (elegida)
                                    Icon(
                                      Icons.check_rounded,
                                      size: 17,
                                      color: AppColors.primarioOf(context),
                                    ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hayOpciones = widget.opciones.isNotEmpty;

    final campo = OverlayPortal.overlayChildLayoutBuilder(
      controller: _portalController,
      overlayChildBuilder: _construirOverlay,
      child: TextFormField(
        key: widget.fieldKey,
        controller: widget.controller,
        focusNode: _foco,
        enabled: widget.habilitado,
        textCapitalization: widget.soloMayusculas
            ? TextCapitalization.characters
            : widget.textCapitalization,
        inputFormatters: [
          if (widget.soloMayusculas) const UpperCaseTextFormatter(),
          ...?widget.inputFormatters,
        ],
        textInputAction: TextInputAction.next,
        validator: widget.validator,
        onTap: () {
          if (_ocultoPorSeleccion) {
            _ocultoPorSeleccion = false;
            _sincronizarOverlay();
          }
        },
        onChanged: (valor) {
          _ocultoPorSeleccion = false;
          _sincronizarOverlay();
          widget.onChanged?.call(valor);
        },
        style: TextStyle(
          fontSize: widget.denso ? 14 : 15,
          color: AppColors.textoPrincipalOf(context),
        ),
        decoration: InputDecoration(
          labelText: widget.denso ? widget.label : null,
          hintText: widget.hint,
          isDense: widget.denso,
          suffixIconConstraints: widget.denso
              ? const BoxConstraints(minWidth: 32, minHeight: 32)
              : null,
          // La flecha avisa de que hay una lista para elegir.
          suffixIcon: hayOpciones
              ? IconButton(
                  tooltip: 'Ver opciones',
                  icon: Icon(
                    Icons.expand_more_rounded,
                    size: widget.denso ? 20 : 22,
                  ),
                  onPressed: widget.habilitado
                      ? () {
                          if (!_foco.hasFocus) {
                            _ocultoPorSeleccion = false;
                            _foco.requestFocus();
                          } else if (_portalController.isShowing) {
                            _ocultoPorSeleccion = true;
                            _sincronizarOverlay();
                          } else {
                            _ocultoPorSeleccion = false;
                            _sincronizarOverlay();
                          }
                        }
                      : null,
                )
              : null,
        ),
      ),
    );

    if (widget.denso) return campo;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Text(
            widget.label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: AppColors.textoSecundarioOf(context),
            ),
          ),
        ),
        campo,
      ],
    );
  }
}
