import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../../../core/utils/status_helper.dart';
import '../../../widgets/custom_text_field.dart';
import '../../../widgets/selector_metodo_pago.dart';
import '../../../widgets/ui_kit.dart';
import '../nueva_orden_formulario.dart';
import 'wizard_widgets.dart';

/// Paso 4: servicios presupuestados, plazo de entrega y adelanto.
///
/// El total y el saldo se recalculan mientras se escribe, para que quien
/// recibe el equipo pueda decirle la cifra al cliente sin salir de la pantalla.
class PasoServicios extends StatelessWidget {
  final NuevaOrdenFormulario datos;
  final VoidCallback onAbrirCatalogo;
  final VoidCallback onCambio;

  const PasoServicios({
    super.key,
    required this.datos,
    required this.onAbrirCatalogo,
    required this.onCambio,
  });

  Future<void> _elegirFecha(BuildContext context) async {
    final hoy = DateTime.now();
    final elegida = await showDatePicker(
      context: context,
      initialDate: datos.fechaPrometida ?? hoy.add(const Duration(days: 2)),
      firstDate: hoy,
      lastDate: hoy.add(const Duration(days: 365)),
      helpText: 'Fecha prometida de entrega',
      cancelText: 'Cancelar',
      confirmText: 'Confirmar',
    );
    if (elegida != null) {
      datos.fechaPrometida = elegida;
      onCambio();
    }
  }

  @override
  Widget build(BuildContext context) {
    final fecha = datos.fechaPrometida;

    return Form(
      key: datos.claveFormCobro,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TarjetaSeccion(
            titulo: 'Servicios',
            subtitulo: datos.tipoEquipo == 'otro'
                ? 'Puedes dejarlo vacío y cotizarlo tras el diagnóstico'
                : 'Filtrado para ${StatusHelper.obtenerTipoEquipoTexto(datos.tipoEquipo)} · puedes dejarlo vacío',
            icono: Icons.build_circle_outlined,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (datos.servicios.isEmpty)
                  const AvisoEnLinea(
                    texto: 'Aún no agregas servicios. La orden se registra igual y el '
                        'presupuesto se completa después.',
                  )
                else
                  for (final servicio in datos.servicios)
                    _FilaServicio(
                      nombre: servicio.nombre,
                      categoria: servicio.categoriaFormateada,
                      precio: servicio.precioFormateado,
                      onQuitar: () {
                        datos.servicios.remove(servicio);
                        onCambio();
                      },
                    ),
                const SizedBox(height: 12),
                BotonApp(
                  texto: 'Agregar del catálogo',
                  icono: Icons.add_rounded,
                  tipo: TipoBoton.tonal,
                  alto: 46,
                  onPressed: onAbrirCatalogo,
                ),
              ],
            ),
          ),
          const SizedBox(height: 28),
          TarjetaSeccion(
            titulo: 'Entrega y cobro',
            subtitulo: 'Prioridad, plazo y adelanto recibido',
            icono: Icons.payments_outlined,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const EtiquetaCampo('Prioridad'),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final entrada in StatusHelper.prioridades.entries)
                      ChipOpcion(
                        texto: entrada.value,
                        seleccionado: datos.prioridad == entrada.key,
                        onTap: () {
                          datos.prioridad = entrada.key;
                          onCambio();
                        },
                      ),
                  ],
                ),
                const SizedBox(height: 20),
                const EtiquetaCampo('Fecha prometida de entrega'),
                Material(
                  color: AppColors.fondoCampoOf(context),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: BorderSide(color: AppColors.fondoBordeOf(context)),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => _elegirFecha(context),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
                      child: Row(
                        children: [
                          Icon(
                            Icons.event_outlined,
                            size: 20,
                            color: AppColors.textoSecundarioOf(context),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              fecha == null
                                  ? 'Sin fecha definida'
                                  : DateFormatter.formatearFechaLarga(fecha),
                              style: TextStyle(
                                fontSize: 15,
                                color: fecha == null
                                    ? AppColors.textoMutedOf(context)
                                    : AppColors.textoPrincipalOf(context),
                              ),
                            ),
                          ),
                          if (fecha != null)
                            IconButton(
                              tooltip: 'Quitar fecha',
                              icon: const Icon(Icons.close_rounded, size: 18),
                              onPressed: () {
                                datos.fechaPrometida = null;
                                onCambio();
                              },
                            )
                          else
                            const SizedBox(height: 40),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                CustomTextField(
                  controller: datos.adelanto,
                  label: 'Adelanto recibido (S/)',
                  hint: '0.00',
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  prefixIcon: Icons.attach_money_rounded,
                  onChanged: (_) => onCambio(),
                  validator: (valor) {
                    final texto = (valor ?? '').trim().replaceAll(',', '.');
                    if (texto.isEmpty) return null;
                    final monto = double.tryParse(texto);
                    if (monto == null) return 'Escribe sólo números, por ejemplo 50.00';
                    if (monto < 0) return 'El adelanto no puede ser negativo';
                    // Un adelanto mayor que el trabajo presupuestado deja a la
                    // orden con dinero a favor del cliente desde el minuto uno.
                    if (monto > 0 && datos.totalServicios <= 0) {
                      return 'Agrega al menos un servicio antes de registrar un adelanto';
                    }
                    if (monto > datos.totalServicios + 0.01) {
                      return 'El adelanto no puede superar '
                          '${CurrencyFormatter.format(datos.totalServicios)}';
                    }
                    return null;
                  },
                ),
                if (datos.montoAdelanto > 0) ...[
                  const SizedBox(height: 16),
                  const EtiquetaCampo('Método del adelanto'),
                  SelectorMetodoPago(
                    seleccionado: datos.metodoAdelanto,
                    onCambio: (metodo) {
                      datos.metodoAdelanto = metodo;
                      onCambio();
                    },
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 22),
          _TarjetaTotales(datos: datos),
        ],
      ),
    );
  }
}

class _FilaServicio extends StatelessWidget {
  final String nombre;
  final String categoria;
  final String precio;
  final VoidCallback onQuitar;

  const _FilaServicio({
    required this.nombre,
    required this.categoria,
    required this.precio,
    required this.onQuitar,
  });

  @override
  Widget build(BuildContext context) {
    return EntradaAnimada(
      desplazamiento: 8,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.fromLTRB(14, 10, 4, 10),
        decoration: BoxDecoration(
          color: AppColors.fondoCampoOf(context),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.fondoBordeOf(context)),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    nombre,
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textoPrincipalOf(context),
                    ),
                  ),
                  Text(
                    categoria,
                    style: TextStyle(fontSize: 12, color: AppColors.textoSecundarioOf(context)),
                  ),
                ],
              ),
            ),
            Text(
              precio,
              style: TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w700,
                color: AppColors.primarioOf(context),
              ),
            ),
            IconButton(
              tooltip: 'Quitar servicio',
              icon: Icon(Icons.close_rounded, size: 18, color: AppColors.textoMutedOf(context)),
              onPressed: onQuitar,
            ),
          ],
        ),
      ),
    );
  }
}

/// Resumen económico en vivo: total, adelanto y saldo.
class _TarjetaTotales extends StatelessWidget {
  final NuevaOrdenFormulario datos;

  const _TarjetaTotales({required this.datos});

  @override
  Widget build(BuildContext context) {
    return TarjetaApp(
      child: Column(
        children: [
          FilaDato(
            etiqueta: 'Total de servicios',
            valor: CurrencyFormatter.format(datos.totalServicios),
          ),
          FilaDato(
            etiqueta: 'Adelanto',
            valor: '– ${CurrencyFormatter.format(datos.montoAdelanto)}',
            colorValor: AppColors.exitoOf(context),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 10),
            child: LineaPunteada(),
          ),
          FilaDato(
            etiqueta: 'Saldo pendiente',
            valor: CurrencyFormatter.format(datos.saldoPendiente),
            destacado: true,
            tamanoValor: 22,
            colorValor: AppColors.primarioOf(context),
          ),
        ],
      ),
    );
  }
}
