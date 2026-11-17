import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/catalogo_equipos.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/status_helper.dart';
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
    if (context.mounted) mostrarAviso(context, 'N° de serie leído: $codigo', esExito: true);
  }

  @override
  Widget build(BuildContext context) {
    final marcas = CatalogoEquipos.marcas(datos.tipoEquipo);
    final modelos = CatalogoEquipos.modelos(datos.tipoEquipo, datos.marca.text);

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
                            datos.tipoEquipo = tipo;
                            onCambio();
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
                    onChanged: (_) => onCambio(),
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
                    onChanged: (_) => onCambio(),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            CustomTextField(
              controller: datos.serie,
              label: 'N° de serie',
              hint: EscanerCodigoScreen.disponible ? 'Escríbelo o léelo con la cámara' : 'Opcional',
              textCapitalization: TextCapitalization.characters,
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
            const SizedBox(height: 14),
            CustomTextField(
              controller: datos.desperfecto,
              label: 'Falla reportada por el cliente *',
              hint: 'Describe con las palabras del cliente...',
              textCapitalization: TextCapitalization.sentences,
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
                  ),
                  const SizedBox(height: 14),
                  CustomTextField(
                    controller: datos.descripcion,
                    label: 'Observaciones de recepción',
                    hint: 'Ej. Carcasa rayada, falta una tecla...',
                    textCapitalization: TextCapitalization.sentences,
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
