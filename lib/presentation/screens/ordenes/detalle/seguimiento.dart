part of '../detalle_orden_screen.dart';

// Línea de tiempo del recorrido de la orden por sus estados.

enum _TipoPaso { completado, actual, pendiente, cerrado }

class _Paso {
  final String titulo;
  final String? meta;
  final String? nota;
  final _TipoPaso tipo;

  const _Paso({required this.titulo, required this.tipo, this.meta, this.nota});
}

/// El recorrido de la orden por sus estados, con la fecha de cada paso según
/// el historial. El estado actual late suave.
class _TarjetaSeguimiento extends StatelessWidget {
  final OrdenModel orden;

  const _TarjetaSeguimiento({required this.orden});

  List<_Paso> _construirPasos() {
    const flujo = StatusHelper.flujoPrincipal;
    final estado = orden.estado.toLowerCase();

    // Última fecha registrada para cada estado.
    final fechas = <String, DateTime>{};
    for (final paso in orden.historial) {
      final fecha = paso.fecha;
      if (fecha == null) continue;
      final clave = paso.estadoNuevo.toLowerCase();
      final previa = fechas[clave];
      if (previa == null || fecha.isAfter(previa)) fechas[clave] = fecha;
    }
    final creada = DateTime.tryParse(orden.createdAt ?? '')?.toLocal();
    if (creada != null) fechas.putIfAbsent('pendiente', () => creada);

    final accesorios = orden.listaAccesorios;
    String? notaDe(String paso) {
      if (paso == 'pendiente') {
        return accesorios.isEmpty
            ? 'Ingresó sin accesorios'
            : 'Ingresó con ${accesorios.join(', ').toLowerCase()}';
      }
      if (paso == 'entregado' && orden.estaCerrada) return 'Equipo entregado al cliente';
      return null;
    }

    String? metaDe(String paso) {
      final fecha = fechas[paso];
      return fecha == null ? null : DateFormatter.formatearDiaHora(fecha);
    }

    final anormal = estado == 'cancelado' || estado == 'sin_reparacion';
    final pasos = <_Paso>[];

    if (estado == 'laboratorio') {
      var alcanzado = 0;
      for (var i = 0; i < flujo.length; i++) {
        if (fechas.containsKey(flujo[i])) alcanzado = math.max(alcanzado, i);
      }
      for (var i = 0; i <= alcanzado; i++) {
        pasos.add(_Paso(
          titulo: StatusHelper.obtenerTextoPaso(flujo[i]),
          tipo: _TipoPaso.completado,
          meta: metaDe(flujo[i]),
          nota: notaDe(flujo[i]),
        ));
      }
      final meta = metaDe('laboratorio');
      pasos.add(_Paso(
        titulo: 'Laboratorio',
        tipo: _TipoPaso.actual,
        meta: meta == null ? 'Ahora · ${orden.tecnicoCorto}' : '$meta · ${orden.tecnicoCorto}',
        nota: 'Equipo en revisión especializada',
      ));
      return pasos;
    }

    if (anormal) {
      // Se muestran los pasos que la orden alcanzó y, al final, el cierre.
      var alcanzado = 0;
      for (var i = 0; i < flujo.length; i++) {
        if (fechas.containsKey(flujo[i])) alcanzado = math.max(alcanzado, i);
      }
      for (var i = 0; i <= alcanzado; i++) {
        pasos.add(_Paso(
          titulo: StatusHelper.obtenerTextoPaso(flujo[i]),
          tipo: _TipoPaso.completado,
          meta: metaDe(flujo[i]),
          nota: notaDe(flujo[i]),
        ));
      }
      pasos.add(_Paso(
        titulo: StatusHelper.obtenerTexto(estado),
        tipo: _TipoPaso.cerrado,
        meta: metaDe(estado),
      ));
      return pasos;
    }

    var actual = flujo.indexOf(estado);
    if (actual < 0) actual = 0;
    final terminado = estado == 'entregado';

    for (var i = 0; i < flujo.length; i++) {
      final _TipoPaso tipo;
      if (i < actual || (terminado && i == actual)) {
        tipo = _TipoPaso.completado;
      } else if (i == actual) {
        tipo = _TipoPaso.actual;
      } else {
        tipo = _TipoPaso.pendiente;
      }

      String? meta = tipo == _TipoPaso.pendiente ? null : metaDe(flujo[i]);
      if (tipo == _TipoPaso.actual && meta == null) {
        meta = 'Ahora · ${orden.tecnicoCorto}';
      } else if (tipo == _TipoPaso.actual) {
        meta = '$meta · ${orden.tecnicoCorto}';
      }

      pasos.add(_Paso(
        titulo: StatusHelper.obtenerTextoPaso(flujo[i]),
        tipo: tipo,
        meta: meta,
        nota: tipo == _TipoPaso.pendiente ? null : notaDe(flujo[i]),
      ));
    }
    return pasos;
  }

  @override
  Widget build(BuildContext context) {
    final pasos = _construirPasos();
    final prometida = orden.fechaPrometida ?? '';

    return TarjetaApp(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _TituloTarjeta(
            'Seguimiento',
            trailing: prometida.isEmpty
                ? null
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.event_outlined, size: 14, color: AppColors.textoSecundarioOf(context)),
                      const SizedBox(width: 4),
                      Text(
                        'Entrega ${DateFormatter.formatearFechaCorta(prometida)}',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: orden.estaVencida
                              ? AppColors.errorOf(context)
                              : AppColors.textoSecundarioOf(context),
                        ),
                      ),
                    ],
                  ),
          ),
          for (var i = 0; i < pasos.length; i++)
            _FilaPaso(
              paso: pasos[i],
              ultimo: i == pasos.length - 1,
              siguienteCompletado:
                  i < pasos.length - 1 && pasos[i + 1].tipo != _TipoPaso.pendiente,
            ),
        ],
      ),
    );
  }
}

class _FilaPaso extends StatelessWidget {
  final _Paso paso;
  final bool ultimo;
  final bool siguienteCompletado;

  const _FilaPaso({
    required this.paso,
    required this.ultimo,
    required this.siguienteCompletado,
  });

  @override
  Widget build(BuildContext context) {
    final oscuro = AppColors.isDark(context);
    final verde = StatusHelper.obtenerColorPunto('listo', isDark: oscuro);
    final rojo = AppColors.errorOf(context);
    final azul = AppColors.primarioOf(context);

    Widget punto;
    switch (paso.tipo) {
      case _TipoPaso.completado:
        punto = Container(
          width: 22,
          height: 22,
          decoration: BoxDecoration(color: verde, shape: BoxShape.circle),
          child: const Icon(Icons.check_rounded, size: 13, color: Colors.white),
        );
      case _TipoPaso.actual:
        punto = PuntoPulsante(
          color: azul,
          colorAnillo: AppColors.isDark(context)
              ? AppColors.primarioContenedor
              : const Color(0xFFC7D4FA),
        );
      case _TipoPaso.cerrado:
        punto = Container(
          width: 22,
          height: 22,
          decoration: BoxDecoration(color: rojo, shape: BoxShape.circle),
          child: const Icon(Icons.close_rounded, size: 13, color: Colors.white),
        );
      case _TipoPaso.pendiente:
        punto = Container(
          width: 22,
          height: 22,
          decoration: BoxDecoration(
            color: AppColors.fondoTarjetaOf(context),
            shape: BoxShape.circle,
            border: Border.all(
              color: oscuro ? AppColors.darkFondoBorde : const Color(0xFFCBD5E1),
              width: 1.5,
            ),
          ),
        );
    }

    final colorTitulo = switch (paso.tipo) {
      _TipoPaso.actual => azul,
      _TipoPaso.cerrado => rojo,
      _TipoPaso.pendiente => AppColors.textoMutedOf(context),
      _TipoPaso.completado => AppColors.textoPrincipalOf(context),
    };

    final lineaVerde = paso.tipo == _TipoPaso.completado && siguienteCompletado;

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 22,
            child: Column(
              children: [
                punto,
                if (!ultimo)
                  Expanded(
                    child: Center(
                      child: AnimatedContainer(
                        duration: AppTheme.duracionLarga,
                        width: 2,
                        color: lineaVerde ? verde : AppColors.fondoBordeOf(context),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: ultimo ? 0 : 16, top: 1),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    paso.titulo,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: paso.tipo == _TipoPaso.actual ? FontWeight.w700 : FontWeight.w600,
                      color: colorTitulo,
                    ),
                  ),
                  if (paso.meta != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        paso.meta!,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: AppColors.textoSecundarioOf(context),
                        ),
                      ),
                    ),
                  if (paso.nota != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        paso.nota!,
                        style: TextStyle(fontSize: 13, color: AppColors.textoCuerpoOf(context)),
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
