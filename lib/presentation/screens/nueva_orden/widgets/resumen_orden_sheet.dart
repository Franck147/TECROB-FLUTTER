import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/especificaciones_pc.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../../../core/utils/status_helper.dart';
import '../../../widgets/orden_extras.dart';
import '../../../widgets/ui_kit.dart';
import '../nueva_orden_formulario.dart';

/// Última revisión antes de guardar: todo lo capturado en una sola vista.
///
/// Se devuelve `true` cuando la persona confirma el registro.
class ResumenOrdenSheet extends StatelessWidget {
  final NuevaOrdenFormulario datos;

  const ResumenOrdenSheet({super.key, required this.datos});

  static Future<bool> mostrar(BuildContext context, NuevaOrdenFormulario datos) async {
    final confirmado = await mostrarHoja<bool>(
      context,
      builder: (_) => ResumenOrdenSheet(datos: datos),
    );
    return confirmado ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final accesorios = datos.accesorios.toList();
    final observaciones = datos.descripcionParaGuardar;
    final altoMaximo = MediaQuery.sizeOf(context).height * 0.85;

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: altoMaximo),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const TituloHoja(
            titulo: 'Revisa antes de registrar',
            subtitulo: 'Así quedará la orden y su ticket',
          ),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(AppTheme.margen, 0, AppTheme.margen, 8),
              children: [
                _Grupo(
                  titulo: 'Cliente',
                  icono: Icons.person_outline_rounded,
                  filas: [
                    _Fila('Nombre', datos.nombreCompletoCliente),
                    if (datos.dni.text.trim().isNotEmpty) _Fila('DNI', datos.dni.text.trim()),
                    _Fila('Celular', datos.telefono.text.trim()),
                    if (datos.email.text.trim().isNotEmpty) _Fila('Correo', datos.email.text.trim()),
                  ],
                ),
                _Grupo(
                  titulo: 'Equipo',
                  icono: StatusHelper.obtenerIconoEquipo(datos.tipoEquipo),
                  filas: [
                    _Fila('Tipo', StatusHelper.obtenerTipoEquipoTexto(datos.tipoEquipo)),
                    _Fila('Marca y modelo', datos.resumenEquipo),
                    if (datos.serie.text.trim().isNotEmpty) _Fila('N° de serie', datos.serie.text.trim()),
                    for (final (etiqueta, valor)
                        in EspecificacionesPc.leer(datos.especificacionesParaGuardar))
                      _Fila(etiqueta, valor),
                    if (datos.contrasena.text.trim().isNotEmpty)
                      _Fila('PIN o clave', datos.contrasena.text.trim()),
                    _Fila('Falla reportada', datos.desperfecto.text.trim()),
                    if (observaciones.isNotEmpty) _Fila('Observaciones', observaciones),
                  ],
                ),
                _Grupo(
                  titulo: 'Accesorios',
                  icono: Icons.sell_outlined,
                  filas: [
                    if (accesorios.isEmpty)
                      const _Fila('Accesorios', 'Ninguno')
                    else
                      for (var i = 0; i < accesorios.length; i++)
                        _Fila(codigoAccesorio(i), accesorios[i]),
                  ],
                ),
                _Grupo(
                  titulo: 'Servicios y cobro',
                  icono: Icons.payments_outlined,
                  filas: [
                    _Fila(
                      'Servicios',
                      datos.servicios.isEmpty
                          ? 'Se cotizan tras el diagnóstico'
                          : datos.servicios.map((s) => s.nombre).join(', '),
                    ),
                    _Fila('Prioridad', StatusHelper.obtenerTextoPrioridad(datos.prioridad)),
                    _Fila(
                      'Entrega prometida',
                      datos.fechaPrometida == null
                          ? 'Sin fecha definida'
                          : DateFormatter.formatearFechaLarga(datos.fechaPrometida!),
                    ),
                    _Fila('Total', CurrencyFormatter.format(datos.totalServicios)),
                    _Fila('Adelanto', CurrencyFormatter.format(datos.montoAdelanto)),
                    _Fila(
                      'Saldo pendiente',
                      CurrencyFormatter.format(datos.saldoPendiente),
                      destacado: true,
                    ),
                  ],
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.fromLTRB(AppTheme.margen, 12, AppTheme.margen, 12),
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: AppColors.fondoBordeOf(context))),
            ),
            child: SafeArea(
              top: false,
              child: Row(
                children: [
                  Expanded(
                    child: BotonApp(
                      texto: 'Editar',
                      tipo: TipoBoton.contorno,
                      onPressed: () => Navigator.of(context).pop(false),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: BotonApp(
                      texto: 'Registrar orden',
                      icono: Icons.check_rounded,
                      onPressed: () => Navigator.of(context).pop(true),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Grupo extends StatelessWidget {
  final String titulo;
  final IconData icono;
  final List<_Fila> filas;

  const _Grupo({required this.titulo, required this.icono, required this.filas});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.fondoCampoOf(context),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.bordeSuaveOf(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icono, size: 16, color: AppColors.primarioOf(context)),
              const SizedBox(width: 6),
              Text(
                titulo,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppColors.primarioOf(context),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ...filas,
        ],
      ),
    );
  }
}

class _Fila extends StatelessWidget {
  final String etiqueta;
  final String valor;
  final bool destacado;

  const _Fila(this.etiqueta, this.valor, {this.destacado = false});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 122,
            child: Text(
              etiqueta,
              style: TextStyle(fontSize: 13, color: AppColors.textoSecundarioOf(context)),
            ),
          ),
          Expanded(
            child: Text(
              valor.isEmpty ? '—' : valor,
              style: TextStyle(
                fontSize: destacado ? 16 : 13.5,
                fontWeight: destacado ? FontWeight.w800 : FontWeight.w600,
                color: destacado
                    ? AppColors.primarioOf(context)
                    : AppColors.textoPrincipalOf(context),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
