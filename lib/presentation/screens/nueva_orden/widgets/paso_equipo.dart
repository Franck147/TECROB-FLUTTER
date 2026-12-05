import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/catalogo_equipos.dart';
import '../../../../core/constants/especificaciones_pc.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/status_helper.dart';
import '../../../../core/utils/uppercase_formatter.dart';
import '../../../widgets/campo_sugerencias.dart';
import '../../../widgets/custom_text_field.dart';
import '../../../widgets/escaner_codigo_screen.dart';
import '../../../widgets/ui_kit.dart';
import '../nueva_orden_formulario.dart';
import 'wizard_widgets.dart';

/// Paso 2: el equipo que se recibe y la falla que reporta el cliente.
class PasoEquipo extends StatelessWidget {
  final NuevaOrdenFormulario datos;
  final VoidCallback onCambio;

  const PasoEquipo({super.key, required this.datos, required this.onCambio});

  /// Los mismos tipos que acepta la columna equipo.tipo.
  static const List<String> _tipos = [
    'laptop',
    'computadora',
    'impresora',
    'fotocopiadora',
    'tablet',
    'celular',
    'parlante',
    'otro',
  ];

  /// Nombre corto para que quepa en el recuadro.
  static String _etiquetaCorta(String tipo) {
    if (tipo == 'computadora') return 'PC';
    if (tipo == 'fotocopiadora') return 'Copiadora';
    return StatusHelper.obtenerTipoEquipoTexto(tipo);
  }

  /// Abre la cámara y deja en el campo el código leído de la etiqueta.
  Future<void> _leerSerie(BuildContext context) async {
    FocusScope.of(context).unfocus();
    final codigo = await EscanerCodigoScreen.abrir(
      context,
      titulo: 'Leer N° de serie',
      ayuda: 'Apunta al código de barras de la etiqueta del equipo',
    );
    if (codigo == null || codigo.isEmpty) return;

    datos.serie.text = codigo.toUpperCase();
    onCambio();
    if (context.mounted) mostrarAviso(context, 'N° de serie leído: ${codigo.toUpperCase()}', esExito: true);
  }

  List<String> _partesFalla() {
    return datos.desperfecto.text
        .split(',')
        .map((p) => p.trim())
        .where((p) => p.isNotEmpty)
        .toList();
  }

  bool _contieneFalla(String falla) {
    final objetivo = falla.trim().toUpperCase();
    return _partesFalla().any((p) => p.toUpperCase() == objetivo);
  }

  void _alternarFalla(String falla) {
    HapticFeedback.selectionClick();
    final objetivo = falla.trim().toUpperCase();
    final partes = _partesFalla();
    final indice = partes.indexWhere((p) => p.toUpperCase() == objetivo);
    if (indice >= 0) {
      partes.removeAt(indice);
    } else {
      partes.add(objetivo);
    }
    final nuevo = partes.join(', ');
    datos.desperfecto.value = TextEditingValue(
      text: nuevo,
      selection: TextSelection.collapsed(offset: nuevo.length),
    );
    onCambio();
  }

  @override
  Widget build(BuildContext context) {
    final marcas = CatalogoEquipos.marcas(datos.tipoEquipo);
    final modelos = CatalogoEquipos.modelos(datos.tipoEquipo, datos.marca.text);
    final fallasComunes = CatalogoEquipos.fallasComunes(datos.tipoEquipo);

    return Form(
      key: datos.claveFormEquipo,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      child: TarjetaSeccion(
        titulo: 'Equipo recibido',
        subtitulo: 'Qué entra al taller y con qué falla llega',
        icono: Icons.devices_other_rounded,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const EtiquetaCampo('Tipo de equipo'),
            LayoutBuilder(
              builder: (context, restricciones) {
                const separacion = 10.0;
                // Se redondea hacia abajo para que los decimales no manden el
                // cuarto recuadro a la fila siguiente.
                final ancho = ((restricciones.maxWidth - separacion * 3) / 4).floorToDouble();
                return Wrap(
                  spacing: separacion,
                  runSpacing: separacion,
                  children: [
                    for (final tipo in _tipos)
                      SizedBox(
                        width: ancho,
                        child: _RecuadroTipo(
                          icono: StatusHelper.obtenerIconoEquipo(tipo),
                          etiqueta: _etiquetaCorta(tipo),
                          seleccionado: datos.tipoEquipo == tipo,
                          onTap: () {
                            if (datos.tipoEquipo != tipo) {
                              FocusScope.of(context).unfocus();
                              datos.cambiarTipoEquipo(tipo);
                              onCambio();
                            }
                          },
                        ),
                      ),
                  ],
                );
              },
            ),
            const SizedBox(height: 20),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Marca y modelo se eligen de las más comunes para el tipo
                // marcado arriba; lo que no esté en la lista se escribe.
                Expanded(
                  child: CampoSugerencias(
                    controller: datos.marca,
                    label: 'Marca *',
                    hint: marcas.isEmpty ? 'Escribir' : 'Elegir',
                    opciones: marcas,
                    soloMayusculas: true,
                    onChanged: (_) {
                      if (datos.modelo.text.isNotEmpty) datos.modelo.clear();
                      onCambio();
                    },
                    validator: (valor) =>
                        (valor == null || valor.trim().isEmpty) ? 'Ingresa la marca' : null,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: CampoSugerencias(
                    controller: datos.modelo,
                    label: 'Modelo',
                    hint: modelos.isEmpty ? 'Opcional' : 'Elegir',
                    opciones: modelos,
                    soloMayusculas: true,
                    onChanged: (_) => onCambio(),
                  ),
                ),
              ],
            ),
            if (EspecificacionesPc.aplica(datos.tipoEquipo)) ...[
              const SizedBox(height: 14),
              _BloqueEspecificaciones(specs: datos.especificaciones, onCambio: onCambio),
            ],
            const SizedBox(height: 14),
            CustomTextField(
              controller: datos.serie,
              label: 'N° de serie',
              hint: EscanerCodigoScreen.disponible ? 'Escríbelo o léelo con la cámara' : 'Opcional',
              textCapitalization: TextCapitalization.characters,
              inputFormatters: const [UpperCaseTextFormatter()],
              prefixIcon: Icons.qr_code_2_rounded,
              suffixIcon: EscanerCodigoScreen.disponible
                  ? IconButton(
                      key: const Key('leer-serie'),
                      tooltip: 'Leer código de barras con la cámara',
                      icon: Icon(
                        Icons.qr_code_scanner_rounded,
                        size: 22,
                        color: AppColors.primarioOf(context),
                      ),
                      onPressed: () => _leerSerie(context),
                    )
                  : null,
            ),
            const SizedBox(height: 16),
            const EtiquetaCampo('Fallas comunes'),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final falla in fallasComunes)
                  ChipOpcion(
                    texto: falla,
                    seleccionado: _contieneFalla(falla),
                    onTap: () => _alternarFalla(falla),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            CustomTextField(
              controller: datos.desperfecto,
              label: 'Falla reportada por el cliente *',
              hint: 'Describe con las palabras del cliente...',
              textCapitalization: TextCapitalization.characters,
              inputFormatters: const [UpperCaseTextFormatter()],
              maxLines: 3,
              onChanged: (_) => onCambio(),
              validator: (valor) => (valor == null || valor.trim().isEmpty)
                  ? 'Describe la falla que reporta el cliente'
                  : null,
            ),
            const SizedBox(height: 16),
            BloquePlegable(
              titulo: 'PIN y observaciones',
              icono: Icons.lock_outline_rounded,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  CustomTextField(
                    controller: datos.contrasena,
                    label: 'PIN o contraseña del equipo',
                    hint: 'Necesaria para poder probarlo',
                    prefixIcon: Icons.password_rounded,
                    textCapitalization: TextCapitalization.characters,
                    inputFormatters: const [UpperCaseTextFormatter()],
                  ),
                  const SizedBox(height: 14),
                  CustomTextField(
                    controller: datos.descripcion,
                    label: 'Observaciones de recepción',
                    hint: 'Ej. Carcasa rayada, falta una tecla...',
                    textCapitalization: TextCapitalization.characters,
                    inputFormatters: const [UpperCaseTextFormatter()],
                    maxLines: 3,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Procesador, memoria RAM y almacenamiento de una PC o laptop. Todo es
/// opcional; se elige de la lista o se escribe a mano si no está, y lo elegido
/// sale en el ticket.
class _BloqueEspecificaciones extends StatefulWidget {
  final EspecificacionesPc specs;
  final VoidCallback onCambio;

  const _BloqueEspecificaciones({required this.specs, required this.onCambio});

  @override
  State<_BloqueEspecificaciones> createState() => _BloqueEspecificacionesState();
}

class _BloqueEspecificacionesState extends State<_BloqueEspecificaciones> {
  late final TextEditingController _familiaCtrl;
  late final TextEditingController _gamaCtrl;
  late final TextEditingController _placaCtrl;
  late final TextEditingController _ramCapCtrl;
  late final TextEditingController _ramTipoCtrl;
  final List<(TextEditingController, TextEditingController)> _discosCtrls = [];

  EspecificacionesPc get _specs => widget.specs;

  @override
  void initState() {
    super.initState();
    _familiaCtrl = TextEditingController(text: _specs.familiaProcesador ?? '');
    _gamaCtrl = TextEditingController(text: _specs.gamaProcesador ?? '');
    _placaCtrl = TextEditingController(text: _specs.placaMadre ?? '');
    _ramCapCtrl = TextEditingController(text: _specs.capacidadRam ?? '');
    _ramTipoCtrl = TextEditingController(text: _specs.tipoRam ?? '');
    _reconstruirDiscos();
  }

  @override
  void didUpdateWidget(covariant _BloqueEspecificaciones oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sincronizar(_familiaCtrl, _specs.familiaProcesador);
    _sincronizar(_gamaCtrl, _specs.gamaProcesador);
    _sincronizar(_placaCtrl, _specs.placaMadre);
    _sincronizar(_ramCapCtrl, _specs.capacidadRam);
    _sincronizar(_ramTipoCtrl, _specs.tipoRam);

    if (_discosCtrls.length != _specs.almacenamientos.length) {
      _reconstruirDiscos();
    } else {
      for (var i = 0; i < _specs.almacenamientos.length; i++) {
        _sincronizar(_discosCtrls[i].$1, _specs.almacenamientos[i].tipo);
        _sincronizar(_discosCtrls[i].$2, _specs.almacenamientos[i].capacidad);
      }
    }
  }

  void _sincronizar(TextEditingController ctrl, String? valor) {
    final texto = valor ?? '';
    if (ctrl.text != texto) ctrl.text = texto;
  }

  void _reconstruirDiscos() {
    for (final (tipoCtrl, capCtrl) in _discosCtrls) {
      tipoCtrl.dispose();
      capCtrl.dispose();
    }
    _discosCtrls
      ..clear()
      ..addAll([
        for (final unidad in _specs.almacenamientos)
          (
            TextEditingController(text: unidad.tipo ?? ''),
            TextEditingController(text: unidad.capacidad ?? ''),
          ),
      ]);
  }

  @override
  void dispose() {
    _familiaCtrl.dispose();
    _gamaCtrl.dispose();
    _placaCtrl.dispose();
    _ramCapCtrl.dispose();
    _ramTipoCtrl.dispose();
    for (final (tipoCtrl, capCtrl) in _discosCtrls) {
      tipoCtrl.dispose();
      capCtrl.dispose();
    }
    super.dispose();
  }

  static String? _valorOpcional(String texto) => texto.isEmpty ? null : texto;

  @override
  Widget build(BuildContext context) {
    final gris = AppColors.textoSecundarioOf(context);
    final gamas = EspecificacionesPc.gamasPara(_specs.familiaProcesador);

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 13, 14, 14),
      decoration: BoxDecoration(
        color: AppColors.fondoCampoOf(context),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.fondoBordeOf(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.memory_rounded, size: 18, color: gris),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Especificaciones',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: gris),
                ),
              ),
              Text(
                'Opcional',
                style: TextStyle(fontSize: 12, color: AppColors.textoMutedOf(context)),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: CampoSugerencias(
                  fieldKey: const Key('spec-procesador'),
                  controller: _familiaCtrl,
                  label: 'Procesador',
                  hint: 'Elegir o escribir',
                  denso: true,
                  opciones: EspecificacionesPc.procesadores.keys.toList(),
                  onChanged: (v) {
                    _specs.cambiarFamilia(_valorOpcional(v));
                    _sincronizar(_gamaCtrl, _specs.gamaProcesador);
                    widget.onCambio();
                  },
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: CampoSugerencias(
                  fieldKey: const Key('spec-gama'),
                  controller: _gamaCtrl,
                  label: 'Gama',
                  hint: gamas.isEmpty ? 'Escribir' : 'Elegir o escribir',
                  denso: true,
                  opciones: gamas,
                  onChanged: (v) {
                    _specs.gamaProcesador = _valorOpcional(v);
                    widget.onCambio();
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          CampoSugerencias(
            fieldKey: const Key('spec-placa-madre'),
            controller: _placaCtrl,
            label: 'Placa madre',
            hint: 'Marca y modelo, ej. ASUS PRIME H510M-E',
            denso: true,
            opciones: EspecificacionesPc.marcasPlacaMadre,
            onChanged: (v) {
              _specs.placaMadre = _valorOpcional(v);
              widget.onCambio();
            },
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: CampoSugerencias(
                  fieldKey: const Key('spec-ram-capacidad'),
                  controller: _ramCapCtrl,
                  label: 'Memoria RAM',
                  hint: 'Elegir o escribir',
                  denso: true,
                  opciones: EspecificacionesPc.capacidadesRam,
                  onChanged: (v) {
                    _specs.capacidadRam = _valorOpcional(v);
                    widget.onCambio();
                  },
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: CampoSugerencias(
                  fieldKey: const Key('spec-ram-tipo'),
                  controller: _ramTipoCtrl,
                  label: 'Tipo de RAM',
                  hint: 'Elegir o escribir',
                  denso: true,
                  opciones: EspecificacionesPc.tiposRam,
                  onChanged: (v) {
                    _specs.tipoRam = _valorOpcional(v);
                    widget.onCambio();
                  },
                ),
              ),
            ],
          ),
          for (var i = 0; i < _specs.almacenamientos.length; i++) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: CampoSugerencias(
                    fieldKey: Key('spec-almacenamiento-tipo-$i'),
                    controller: _discosCtrls[i].$1,
                    label: _specs.almacenamientos.length > 1
                        ? 'Almacenamiento ${i + 1}'
                        : 'Almacenamiento',
                    hint: 'Elegir o escribir',
                    denso: true,
                    opciones: EspecificacionesPc.tiposAlmacenamiento,
                    onChanged: (v) {
                      _specs.almacenamientos[i].tipo = _valorOpcional(v);
                      widget.onCambio();
                    },
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: CampoSugerencias(
                    fieldKey: Key('spec-almacenamiento-cap-$i'),
                    controller: _discosCtrls[i].$2,
                    label: 'Capacidad',
                    hint: 'Elegir o escribir',
                    denso: true,
                    opciones: EspecificacionesPc.capacidadesAlmacenamiento,
                    onChanged: (v) {
                      _specs.almacenamientos[i].capacidad = _valorOpcional(v);
                      widget.onCambio();
                    },
                  ),
                ),
                if (i > 0)
                  IconButton(
                    tooltip: 'Quitar este almacenamiento',
                    icon: Icon(Icons.close_rounded, size: 20, color: gris),
                    onPressed: () {
                      _specs.quitarAlmacenamiento(i);
                      _reconstruirDiscos();
                      widget.onCambio();
                    },
                  ),
              ],
            ),
          ],
          if (_specs.puedeAgregarAlmacenamiento) ...[
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                key: const Key('agregar-almacenamiento'),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Agregar segundo almacenamiento'),
                onPressed: () {
                  _specs.agregarAlmacenamiento();
                  _reconstruirDiscos();
                  widget.onCambio();
                },
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Recuadro con ícono para elegir el tipo de equipo.
class _RecuadroTipo extends StatelessWidget {
  final IconData icono;
  final String etiqueta;
  final bool seleccionado;
  final VoidCallback onTap;

  const _RecuadroTipo({
    required this.icono,
    required this.etiqueta,
    required this.seleccionado,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final azul = AppColors.primarioOf(context);
    final color = seleccionado ? azul : AppColors.textoSecundarioOf(context);

    return AnimatedContainer(
      duration: AppTheme.duracionCorta,
      curve: Curves.easeOut,
      decoration: BoxDecoration(
        color: seleccionado ? AppColors.primarioContenedorOf(context) : AppColors.fondoTarjetaOf(context),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: seleccionado ? azul : AppColors.fondoBordeOf(context),
          width: seleccionado ? 1.5 : 1,
        ),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () {
            HapticFeedback.selectionClick();
            onTap();
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 4),
            child: Column(
              children: [
                AnimatedScale(
                  scale: seleccionado ? 1.1 : 1,
                  duration: AppTheme.duracionCorta,
                  child: Icon(icono, size: 24, color: color),
                ),
                const SizedBox(height: 8),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    etiqueta,
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: seleccionado ? FontWeight.w600 : FontWeight.w500,
                      color: seleccionado ? azul : AppColors.textoCuerpoOf(context),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
