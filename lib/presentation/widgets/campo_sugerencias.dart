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
  });

  @override
  State<CampoSugerencias> createState() => _CampoSugerenciasState();
}

class _CampoSugerenciasState extends State<CampoSugerencias> {
  final _foco = FocusNode();

  @override
  void dispose() {
    _foco.dispose();
    super.dispose();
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

  @override
  Widget build(BuildContext context) {
    final hayOpciones = widget.opciones.isNotEmpty;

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
        LayoutBuilder(
          builder: (context, caja) => RawAutocomplete<String>(
            textEditingController: widget.controller,
            focusNode: _foco,
            optionsBuilder: _filtrar,
            displayStringForOption: (opcion) =>
                widget.soloMayusculas ? opcion.toUpperCase() : opcion,
            onSelected: (opcion) => widget.onChanged?.call(
              widget.soloMayusculas ? opcion.toUpperCase() : opcion,
            ),
            fieldViewBuilder: (context, controlador, foco, alEnviar) {
              return TextFormField(
                controller: controlador,
                focusNode: foco,
                textCapitalization: widget.soloMayusculas
                    ? TextCapitalization.characters
                    : widget.textCapitalization,
                inputFormatters: [
                  if (widget.soloMayusculas) const UpperCaseTextFormatter(),
                  ...?widget.inputFormatters,
                ],
                textInputAction: TextInputAction.next,
                validator: widget.validator,
                onChanged: widget.onChanged,
                onFieldSubmitted: (_) => alEnviar(),
                style: TextStyle(fontSize: 15, color: AppColors.textoPrincipalOf(context)),
                decoration: InputDecoration(
                  hintText: widget.hint,
                  // La flecha avisa de que hay una lista para elegir.
                  suffixIcon: hayOpciones
                      ? IconButton(
                          tooltip: 'Ver opciones',
                          icon: const Icon(Icons.expand_more_rounded, size: 22),
                          onPressed: foco.requestFocus,
                        )
                      : null,
                ),
              );
            },
            optionsViewBuilder: (context, alElegir, opciones) {
              return Align(
                alignment: Alignment.topLeft,
                child: Padding(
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
                      constraints: BoxConstraints(maxHeight: 232, maxWidth: caja.maxWidth),
                      child: ListView.builder(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        shrinkWrap: true,
                        itemCount: opciones.length,
                        itemBuilder: (context, i) {
                          final opcion = opciones.elementAt(i);
                          final resaltada = AutocompleteHighlightedOption.of(context) == i;
                          final elegida =
                              opcion.toLowerCase() == widget.controller.text.trim().toLowerCase();
                          return InkWell(
                            onTap: () => alElegir(opcion),
                            child: Container(
                              color: resaltada ? AppColors.primarioContenedorOf(context) : null,
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      widget.soloMayusculas ? opcion.toUpperCase() : opcion,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 14.5,
                                        fontWeight: elegida ? FontWeight.w600 : FontWeight.w500,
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
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
