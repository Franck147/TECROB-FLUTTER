import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/date_formatter.dart';
import '../providers/app_providers.dart';
import 'ui_kit.dart';

/// Franja sobre el contenido que dice si se está trabajando sin conexión,
/// cuántos cambios esperan para subirse y cuáles rechazó el servidor.
///
/// Con conexión y sin nada pendiente no ocupa espacio.
class AvisoConexion extends ConsumerWidget {
  final Widget child;

  /// La franja va pegada al borde superior de la pantalla (sin barra de
  /// título encima): deja el espacio de la barra de estado del sistema y se
  /// lo quita al contenido, que si no lo dejaría dos veces.
  final bool bajoBarraDeEstado;

  /// En el detalle de una orden: avisa si esa orden tiene cambios sin subir.
  final int? ordenId;

  const AvisoConexion({
    super.key,
    required this.child,
    this.bajoBarraDeEstado = false,
    this.ordenId,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final offline = ref.watch(servicioOfflineProvider);
    final colores = Theme.of(context).colorScheme;
    final filas = <Widget>[];

    final pendientes = offline.pendientes.length;
    final estaOrden = ordenId != null && offline.tienePendientes(ordenId!);
    final textoPendientes = pendientes == 0
        ? null
        : estaOrden
            ? 'Esta orden tiene cambios sin subir'
            : '$pendientes ${pendientes == 1 ? 'cambio' : 'cambios'} por subir';

    if (!offline.enLinea) {
      final fecha = offline.fechaCopia;
      filas.add(_Fila(
        icono: Icons.cloud_off_rounded,
        fondo: colores.secondaryContainer,
        texto: colores.onSecondaryContainer,
        titulo: 'Sin conexión',
        detalle: [
          if (fecha != null) 'Datos del ${DateFormatter.formatearDiaHora(fecha.toLocal())}',
          if (textoPendientes != null) textoPendientes,
        ].join(' · '),
        accion: 'Reintentar',
        ocupado: offline.sincronizando,
        onAccion: offline.reintentarAhora,
      ));
    } else if (pendientes > 0) {
      filas.add(_Fila(
        icono: Icons.cloud_upload_rounded,
        fondo: colores.primaryContainer,
        texto: colores.onPrimaryContainer,
        titulo: offline.sincronizando ? 'Subiendo cambios…' : 'Cambios sin subir',
        detalle: textoPendientes,
        accion: offline.sincronizando ? null : 'Subir ahora',
        ocupado: offline.sincronizando,
        onAccion: offline.reintentarAhora,
      ));
    }

    final rechazadas = offline.rechazadas.length;
    if (rechazadas > 0) {
      filas.add(_Fila(
        icono: Icons.error_outline_rounded,
        fondo: colores.errorContainer,
        texto: colores.onErrorContainer,
        titulo: rechazadas == 1
            ? '1 cambio no se pudo subir'
            : '$rechazadas cambios no se pudieron subir',
        detalle: 'Revisa cuáles y vuelve a hacerlos si hace falta',
        accion: 'Ver',
        onAccion: () => CambiosRechazadosHoja.mostrar(context),
      ));
    }

    final visible = filas.isNotEmpty;
    return Column(
      children: [
        AnimatedSize(
          duration: AppTheme.duracionLarga,
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: visible
              ? ColoredBox(
                  color: (filas.first as _Fila).fondo,
                  child: SafeArea(
                    top: bajoBarraDeEstado,
                    bottom: false,
                    child: Column(mainAxisSize: MainAxisSize.min, children: filas),
                  ),
                )
              : const SizedBox(width: double.infinity),
        ),
        Expanded(
          // Siempre el mismo envoltorio, aparezca o no la franja: cambiarlo
          // rehace las pestañas de abajo y perderían su estado.
          child: MediaQuery.removePadding(
            context: context,
            removeTop: visible && bajoBarraDeEstado,
            child: child,
          ),
        ),
      ],
    );
  }
}

class _Fila extends StatelessWidget {
  final IconData icono;
  final Color fondo;
  final Color texto;
  final String titulo;
  final String? detalle;
  final String? accion;
  final bool ocupado;
  final VoidCallback? onAccion;

  const _Fila({
    required this.icono,
    required this.fondo,
    required this.texto,
    required this.titulo,
    this.detalle,
    this.accion,
    this.ocupado = false,
    this.onAccion,
  });

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: fondo,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(AppTheme.margen, 8, 8, 8),
        child: Row(
          children: [
            Icon(icono, size: 20, color: texto),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    titulo,
                    style: TextStyle(color: texto, fontWeight: FontWeight.w700, fontSize: 13),
                  ),
                  if (detalle != null && detalle!.isNotEmpty)
                    Text(
                      detalle!,
                      style: TextStyle(color: texto.withValues(alpha: 0.85), fontSize: 12),
                    ),
                ],
              ),
            ),
            if (ocupado)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2, color: texto),
                ),
              )
            else if (accion != null)
              TextButton(
                onPressed: onAccion,
                style: TextButton.styleFrom(foregroundColor: texto),
                child: Text(accion!, style: const TextStyle(fontWeight: FontWeight.w700)),
              ),
          ],
        ),
      ),
    );
  }
}

/// Lista de los cambios hechos sin conexión que el servidor no aceptó (por
/// ejemplo, un cobro que ya superaba el saldo porque otra persona cobró
/// antes). Se muestran para que nadie crea que se guardaron.
class CambiosRechazadosHoja extends ConsumerWidget {
  const CambiosRechazadosHoja({super.key});

  static Future<void> mostrar(BuildContext context) {
    return mostrarHoja<void>(context, builder: (_) => const CambiosRechazadosHoja());
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final offline = ref.watch(servicioOfflineProvider);
    final rechazadas = offline.rechazadas;
    final colores = Theme.of(context).colorScheme;

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const TituloHoja(
              titulo: 'Cambios que no se subieron',
              subtitulo: 'Se hicieron sin conexión y el servidor no los aceptó. '
                  'No están guardados: vuelve a hacerlos si todavía hacen falta.',
            ),
            Flexible(
              child: rechazadas.isEmpty
                  ? const Padding(
                      padding: EdgeInsets.all(AppTheme.margen),
                      child: Text('No hay cambios rechazados.'),
                    )
                  : ListView.separated(
                      shrinkWrap: true,
                      padding: const EdgeInsets.symmetric(horizontal: AppTheme.margen),
                      itemCount: rechazadas.length,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (context, i) {
                        final op = rechazadas[i];
                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: Icon(Icons.error_outline_rounded, color: colores.error),
                          title: Text(op.descripcion),
                          subtitle: Text(
                            '${DateFormatter.formatearDiaHora(op.fechaLocal)}\n${op.error ?? ''}',
                          ),
                          isThreeLine: true,
                          trailing: IconButton(
                            tooltip: 'Quitar de la lista',
                            icon: const Icon(Icons.close_rounded),
                            onPressed: () => offline.descartarRechazada(op.id),
                          ),
                        );
                      },
                    ),
            ),
            Padding(
              padding: const EdgeInsets.all(AppTheme.margen),
              child: BotonApp(
                texto: rechazadas.isEmpty ? 'Cerrar' : 'Entendido, quitar todos',
                tipo: TipoBoton.tonal,
                onPressed: () async {
                  await offline.descartarTodasLasRechazadas();
                  if (context.mounted) Navigator.of(context).pop();
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
