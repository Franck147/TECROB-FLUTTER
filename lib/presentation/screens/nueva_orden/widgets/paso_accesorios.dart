import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../widgets/orden_extras.dart';
import '../../../widgets/ui_kit.dart';
import '../nueva_orden_formulario.dart';
import 'wizard_widgets.dart';

/// Paso 3: accesorios que deja el cliente y estado físico del equipo.
///
/// Cada accesorio marcado recibe su código (ACC-01, ACC-02...) en el orden en
/// que se marca; es el mismo código que sale en su sticker y en el ticket.
class PasoAccesorios extends StatefulWidget {
  final NuevaOrdenFormulario datos;
  final VoidCallback onCambio;

  const PasoAccesorios({super.key, required this.datos, required this.onCambio});

  @override
  State<PasoAccesorios> createState() => _PasoAccesoriosState();
}

class _PasoAccesoriosState extends State<PasoAccesorios> {
  bool _agregando = false;

  NuevaOrdenFormulario get _datos => widget.datos;

  void _alternar(String accesorio) {
    HapticFeedback.selectionClick();
    if (_datos.accesorios.contains(accesorio)) {
      _datos.accesorios.remove(accesorio);
    } else {
      _datos.accesorios.add(accesorio);
    }
    widget.onCambio();
  }

  void _agregar() {
    final texto = _datos.accesorioPersonalizado.text;
    if (texto.trim().isEmpty) {
      setState(() => _agregando = false);
      return;
    }
    _datos.agregarAccesorio(texto);
    _datos.accesorioPersonalizado.clear();
    setState(() => _agregando = false);
    widget.onCambio();
  }

  @override
  Widget build(BuildContext context) {
    final lista = [
      ...NuevaOrdenFormulario.accesoriosSugeridos,
      ..._datos.accesoriosExtra,
    ];
    final marcados = _datos.accesorios.toList();

    return TarjetaSeccion(
      titulo: 'Accesorios recibidos',
      subtitulo: 'Marca lo que deja el cliente junto con el equipo',
      icono: Icons.cable_rounded,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const BannerAviso(
            icono: Icons.sell_outlined,
            texto: 'Cada accesorio marcado imprime un sticker con QR vinculado a la orden.',
          ),
          const SizedBox(height: 16),
          Container(
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: AppColors.fondoTarjetaOf(context),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.fondoBordeOf(context)),
            ),
            child: Material(
              type: MaterialType.transparency,
              child: Column(
                children: [
                  for (var i = 0; i < lista.length; i++)
                    _FilaAccesorio(
                      nombre: lista[i],
                      codigo: marcados.contains(lista[i])
                          ? codigoAccesorio(marcados.indexOf(lista[i]))
                          : null,
                      conBordeSuperior: i > 0,
                      onTap: () => _alternar(lista[i]),
                    ),
                  _construirFilaAgregar(context),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          const EtiquetaCampo('Estado físico al recibir'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final opcion in NuevaOrdenFormulario.opcionesEstadoFisico)
                ChipOpcion(
                  texto: opcion,
                  seleccionado: _datos.estadoFisico.contains(opcion),
                  onTap: () {
                    if (_datos.estadoFisico.contains(opcion)) {
                      _datos.estadoFisico.remove(opcion);
                    } else {
                      _datos.estadoFisico.add(opcion);
                    }
                    widget.onCambio();
                  },
                ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'Queda en las observaciones de recepción y sale impreso en el ticket.',
            style: TextStyle(fontSize: 12, color: AppColors.textoSecundarioOf(context)),
          ),
        ],
      ),
    );
  }

  Widget _construirFilaAgregar(BuildContext context) {
    final azul = AppColors.primarioOf(context);
    final borde = Border(top: BorderSide(color: AppColors.bordeSuaveOf(context)));

    if (_agregando) {
      return Container(
        decoration: BoxDecoration(border: borde),
        padding: const EdgeInsets.fromLTRB(14, 8, 6, 8),
        child: Row(
          children: [
            Expanded(
              child: TextField(
                controller: _datos.accesorioPersonalizado,
                autofocus: true,
                textCapitalization: TextCapitalization.sentences,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _agregar(),
                decoration: const InputDecoration(
                  hintText: 'Ej. Cable HDMI, estuche...',
                  isDense: true,
                ),
              ),
            ),
            IconButton(
              tooltip: 'Agregar',
              icon: Icon(Icons.check_rounded, color: azul),
              onPressed: _agregar,
            ),
          ],
        ),
      );
    }

    return InkWell(
      onTap: () => setState(() => _agregando = true),
      child: Container(
        decoration: BoxDecoration(border: borde),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
        child: Row(
          children: [
            Icon(Icons.add_rounded, size: 20, color: azul),
            const SizedBox(width: 10),
            Text(
              'Agregar otro accesorio',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: azul),
            ),
          ],
        ),
      ),
    );
  }
}

/// Una fila de la lista: casilla, nombre y el código del sticker cuando está
/// marcado.
class _FilaAccesorio extends StatelessWidget {
  final String nombre;
  final String? codigo;
  final bool conBordeSuperior;
  final VoidCallback onTap;

  const _FilaAccesorio({
    required this.nombre,
    required this.codigo,
    required this.conBordeSuperior,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final marcado = codigo != null;
    final azul = AppColors.primarioOf(context);

    return InkWell(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          border: conBordeSuperior
              ? Border(top: BorderSide(color: AppColors.bordeSuaveOf(context)))
              : null,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            AnimatedContainer(
              duration: AppTheme.duracionCorta,
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                color: marcado ? azul : Colors.transparent,
                borderRadius: BorderRadius.circular(7),
                border: Border.all(
                  color: marcado
                      ? azul
                      : (AppColors.isDark(context)
                          ? AppColors.darkFondoBorde
                          : const Color(0xFFCBD5E1)),
                  width: 1.5,
                ),
              ),
              child: AnimatedScale(
                scale: marcado ? 1 : 0,
                duration: AppTheme.duracionCorta,
                curve: Curves.easeOutBack,
                child: Icon(
                  Icons.check_rounded,
                  size: 15,
                  color: AppColors.isDark(context) ? AppColors.onPrimary : Colors.white,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                nombre,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                  color: AppColors.textoPrincipalOf(context),
                ),
              ),
            ),
            AnimatedSwitcher(
              duration: AppTheme.duracionMedia,
              transitionBuilder: (hijo, animacion) => ScaleTransition(
                scale: animacion,
                child: FadeTransition(opacity: animacion, child: hijo),
              ),
              child: marcado
                  ? Container(
                      key: ValueKey(codigo),
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                      decoration: BoxDecoration(
                        color: AppColors.primarioContenedorOf(context),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.sell_outlined, size: 12, color: azul),
                          const SizedBox(width: 4),
                          Text(
                            codigo!,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.3,
                              color: azul,
                            ),
                          ),
                        ],
                      ),
                    )
                  : const SizedBox.shrink(key: ValueKey('sin-codigo')),
            ),
          ],
        ),
      ),
    );
  }
}
