import 'package:flutter/material.dart';
import '../constants/app_colors.dart';

class StatusHelper {
  /// Los estados que acepta la columna orden.estado. Cualquiera que falte aquí
  /// queda fuera del diálogo de cambio de estado y por tanto es inalcanzable.
  static const List<String> todosLosEstados = [
    'pendiente',
    'diagnostico',
    'en_progreso',
    'laboratorio',
    'listo',
    'entregado',
    'cancelado',
    'sin_reparacion',
  ];

  static const List<String> etiquetasEstados = [
    'Recibido',
    'Diagnóstico',
    'En reparación',
    'Laboratorio',
    'Listo',
    'Entregado',
    'Cancelado',
    'Sin reparación',
  ];

  /// Estados en los que la orden ya está cerrada: ni cuenta como trabajo
  /// activo del taller ni puede seguir acumulando retraso.
  static const List<String> estadosCerrados = [
    'entregado',
    'cancelado',
    'sin_reparacion',
  ];

  /// El recorrido normal de una orden, en orden. Es lo que dibuja la línea de
  /// tiempo del detalle.
  static const List<String> flujoPrincipal = [
    'pendiente',
    'diagnostico',
    'en_progreso',
    'listo',
    'entregado',
  ];

  static bool estaCerrada(String? estado) =>
      estado != null && estadosCerrados.contains(estado.toLowerCase());

  // ── Avance de estados ──
  //
  // Una orden sólo avanza: pendiente → diagnóstico → en reparación o
  // laboratorio → listo → entregado. «Laboratorio» es la revisión
  // especializada y está a la par de «En reparación»: el equipo puede ir al
  // laboratorio y volver a reparación (o al revés) sin que sea un retroceso.
  // Se pueden saltar pasos hacia adelante (una reparación rápida pasa de
  // recibido a listo), pero sólo una orden lista se entrega. Cancelado y sin
  // reparación cierran la orden desde cualquier punto abierto. Entregado,
  // cancelado y sin reparación ya no cambian.
  //
  // La misma regla la aplica la base (db/11_estados_sin_retroceso.sql).

  /// Etapa de cada estado del recorrido; mayor es más avanzado.
  static const Map<String, int> _etapa = {
    'pendiente': 0,
    'diagnostico': 1,
    'en_progreso': 2,
    'laboratorio': 2,
    'listo': 3,
    'entregado': 4,
  };

  /// Estados que cierran la orden sin entregarla reparada.
  static const List<String> _cierresAnticipados = ['cancelado', 'sin_reparacion'];

  /// Si la orden todavía puede cambiar de estado.
  static bool admiteCambioDeEstado(String? estado) => !estaCerrada(estado);

  /// Si se permite pasar de [desde] a [hacia].
  static bool puedeCambiar(String? desde, String hacia) {
    final origen = (desde ?? '').toLowerCase();
    final destino = hacia.toLowerCase();
    if (estaCerrada(origen) || origen == destino) return false;
    if (!todosLosEstados.contains(destino)) return false;
    if (_cierresAnticipados.contains(destino)) return true;
    if (destino == 'entregado') return origen == 'listo';
    final etapaDestino = _etapa[destino]!;
    final etapaOrigen = _etapa[origen];
    // Un estado desconocido sólo puede ir hacia adelante desde el inicio.
    if (etapaOrigen == null) return true;
    if (etapaDestino == etapaOrigen) return true; // reparación ⇄ laboratorio
    return etapaDestino > etapaOrigen;
  }

  /// Los estados a los que puede pasar la orden, en el orden del recorrido.
  /// Vacío si la orden está cerrada.
  static List<String> estadosSiguientes(String? actual) => [
        for (final estado in todosLosEstados)
          if (puedeCambiar(actual, estado)) estado,
      ];

  /// Por qué no se permite un cambio, en palabras para el usuario.
  static String motivoCambioNoPermitido(String? desde, String hacia) {
    final origen = obtenerTexto(desde);
    final destino = obtenerTexto(hacia);
    if (estaCerrada(desde)) {
      return 'La orden está ${origen.toLowerCase()} y quedó cerrada: su estado ya no se puede cambiar';
    }
    if ((desde ?? '').toLowerCase() == hacia.toLowerCase()) {
      return 'La orden ya está en «$origen»';
    }
    if (hacia.toLowerCase() == 'entregado') {
      return 'Sólo una orden lista se puede entregar (ahora está en «$origen»)';
    }
    return 'No se puede volver de «$origen» a «$destino»: el estado sólo avanza';
  }

  /// Las prioridades que acepta la columna orden.prioridad, con su etiqueta.
  static const Map<String, String> prioridades = {
    'baja': 'Baja',
    'normal': 'Normal',
    'alta': 'Alta',
    'urgente': 'Urgente',
  };

  static String obtenerTexto(String? estado) {
    if (estado == null) return 'Desconocido';
    switch (estado.toLowerCase()) {
      case 'pendiente':
        return 'Recibido';
      case 'diagnostico':
        return 'Diagnóstico';
      case 'en_progreso':
        return 'En reparación';
      case 'listo':
        return 'Listo';
      case 'entregado':
        return 'Entregado';
      case 'cancelado':
        return 'Cancelado';
      case 'laboratorio':
        return 'Laboratorio';
      case 'sin_reparacion':
        return 'Sin reparación';
      default:
        return estado;
    }
  }

  static Color obtenerColorTexto(String? estado, {bool isDark = true}) {
    if (estado == null) return isDark ? AppColors.estadoDesconocidoTexto : AppColors.lightTextoMuted;
    switch (estado.toLowerCase()) {
      case 'pendiente':
        return isDark ? AppColors.estadoPendienteTexto : AppColors.estadoPendienteTextoClaro;
      case 'diagnostico':
        return isDark ? AppColors.estadoDiagnosticoTexto : AppColors.estadoDiagnosticoTextoClaro;
      case 'en_progreso':
        return isDark ? AppColors.estadoProgresoTexto : AppColors.estadoProgresoTextoClaro;
      case 'listo':
        return isDark ? AppColors.estadoListoTexto : AppColors.estadoListoTextoClaro;
      case 'entregado':
        return isDark ? AppColors.estadoEntregadoTexto : AppColors.estadoEntregadoTextoClaro;
      case 'cancelado':
      case 'sin_reparacion':
        return isDark ? AppColors.estadoCanceladoTexto : AppColors.estadoCanceladoTextoClaro;
      case 'laboratorio':
        return isDark ? AppColors.estadoLaboratorioTexto : AppColors.estadoLaboratorioTextoClaro;
      default:
        return isDark ? AppColors.estadoDesconocidoTexto : AppColors.lightTextoMuted;
    }
  }

  /// Color vivo del punto que acompaña a la etiqueta del estado.
  static Color obtenerColorPunto(String? estado, {bool isDark = true}) {
    switch ((estado ?? '').toLowerCase()) {
      case 'pendiente':
        return isDark ? AppColors.estadoPendientePunto : AppColors.estadoPendientePuntoClaro;
      case 'diagnostico':
        return isDark ? AppColors.estadoDiagnosticoPunto : AppColors.estadoDiagnosticoPuntoClaro;
      case 'en_progreso':
        return isDark ? AppColors.estadoProgresoPunto : AppColors.estadoProgresoPuntoClaro;
      case 'listo':
        return isDark ? AppColors.estadoListoPunto : AppColors.estadoListoPuntoClaro;
      case 'entregado':
        return isDark ? AppColors.estadoEntregadoPunto : AppColors.estadoEntregadoPuntoClaro;
      case 'cancelado':
      case 'sin_reparacion':
        return isDark ? AppColors.estadoCanceladoPunto : AppColors.estadoCanceladoPuntoClaro;
      case 'laboratorio':
        return isDark ? AppColors.estadoLaboratorioPunto : AppColors.estadoLaboratorioPuntoClaro;
      default:
        return isDark ? AppColors.estadoDesconocidoTexto : AppColors.lightTextoMuted;
    }
  }

  /// Nombre del paso en la línea de tiempo del detalle.
  static String obtenerTextoPaso(String? estado) {
    if ((estado ?? '').toLowerCase() == 'listo') return 'Listo para entregar';
    return obtenerTexto(estado);
  }

  /// Etiqueta de la prioridad, con respaldo para valores desconocidos.
  static String obtenerTextoPrioridad(String? prioridad) {
    return prioridades[(prioridad ?? '').toLowerCase()] ?? 'Normal';
  }

  static Color obtenerColorFondo(String? estado, {bool isDark = true}) {
    if (estado == null) return isDark ? AppColors.estadoDesconocidoFondo : AppColors.lightFondoSuperficie;
    switch (estado.toLowerCase()) {
      case 'pendiente':
        return isDark ? AppColors.estadoPendienteFondo : AppColors.estadoPendienteFondoClaro;
      case 'diagnostico':
        return isDark ? AppColors.estadoDiagnosticoFondo : AppColors.estadoDiagnosticoFondoClaro;
      case 'en_progreso':
        return isDark ? AppColors.estadoProgresoFondo : AppColors.estadoProgresoFondoClaro;
      case 'listo':
        return isDark ? AppColors.estadoListoFondo : AppColors.estadoListoFondoClaro;
      case 'entregado':
        return isDark ? AppColors.estadoEntregadoFondo : AppColors.estadoEntregadoFondoClaro;
      case 'cancelado':
      case 'sin_reparacion':
        return isDark ? AppColors.estadoCanceladoFondo : AppColors.estadoCanceladoFondoClaro;
      case 'laboratorio':
        return isDark ? AppColors.estadoLaboratorioFondo : AppColors.estadoLaboratorioFondoClaro;
      default:
        return isDark ? AppColors.estadoDesconocidoFondo : AppColors.lightFondoSuperficie;
    }
  }

  static IconData obtenerIconoEstado(String? estado) {
    if (estado == null) return Icons.help_outline_rounded;
    switch (estado.toLowerCase()) {
      case 'pendiente':
        return Icons.hourglass_top_rounded;
      case 'diagnostico':
        return Icons.search_rounded;
      case 'en_progreso':
        return Icons.build_circle_rounded;
      case 'listo':
        return Icons.check_circle_rounded;
      case 'entregado':
        return Icons.task_alt_rounded;
      case 'cancelado':
      case 'sin_reparacion':
        return Icons.cancel_rounded;
      case 'laboratorio':
        return Icons.science_rounded;
      default:
        return Icons.info_outline_rounded;
    }
  }

  static String obtenerTipoEquipoTexto(String? tipo) {
    if (tipo == null) return 'Equipo';
    switch (tipo.toLowerCase()) {
      case 'laptop':
        return 'Laptop';
      case 'computadora':
      case 'pc':
        return 'Computadora';
      case 'impresora':
        return 'Impresora';
      case 'fotocopiadora':
        return 'Fotocopiadora';
      case 'tablet':
        return 'Tablet';
      case 'celular':
        return 'Celular';
      case 'parlante':
        return 'Parlante';
      case 'otro':
      default:
        return 'Otro';
    }
  }

  static IconData obtenerIconoEquipo(String? tipo) {
    if (tipo == null) return Icons.devices_other_rounded;
    switch (tipo.toLowerCase()) {
      case 'laptop':
        return Icons.laptop_chromebook_rounded;
      case 'computadora':
      case 'pc':
        return Icons.desktop_windows_rounded;
      case 'impresora':
        return Icons.print_rounded;
      case 'fotocopiadora':
        return Icons.local_printshop_rounded;
      case 'tablet':
        return Icons.tablet_mac_rounded;
      case 'celular':
        return Icons.smartphone_rounded;
      case 'parlante':
        return Icons.speaker_rounded;
      default:
        return Icons.devices_rounded;
    }
  }
}
