import 'package:intl/intl.dart';

class DateFormatter {
  static String formatearFechaCorta(String? fechaIso) {
    if (fechaIso == null || fechaIso.isEmpty) return '—';
    try {
      final dateTime = DateTime.parse(fechaIso).toLocal();
      return DateFormat('dd/MM/yyyy', 'es_PE').format(dateTime);
    } catch (_) {
      try {
        final parts = fechaIso.split('-');
        if (parts.length >= 3) {
          final year = parts[0];
          final month = parts[1];
          final day = parts[2].substring(0, 2);
          return '$day/$month/$year';
        }
      } catch (_) {}
      return fechaIso;
    }
  }

  static String formatearFechaHora(String? fechaIso) {
    if (fechaIso == null || fechaIso.isEmpty) return '—';
    try {
      final dateTime = DateTime.parse(fechaIso).toLocal();
      return DateFormat('dd/MM/yyyy HH:mm', 'es_PE').format(dateTime);
    } catch (_) {
      return formatearFechaCorta(fechaIso);
    }
  }

  static String formatearFechaHoraCorta(String? fechaIso) {
    if (fechaIso == null || fechaIso.isEmpty) return '—';
    try {
      final dateTime = DateTime.parse(fechaIso).toLocal();
      return DateFormat('dd/MM/yy HH:mm', 'es_PE').format(dateTime);
    } catch (_) {
      return formatearFechaCorta(fechaIso);
    }
  }

  static const List<String> _dias = [
    'Domingo', 'Lunes', 'Martes', 'Miércoles', 'Jueves', 'Viernes', 'Sábado'
  ];

  static const List<String> _meses = [
    'enero', 'febrero', 'marzo', 'abril', 'mayo', 'junio',
    'julio', 'agosto', 'septiembre', 'octubre', 'noviembre', 'diciembre'
  ];

  static String obtenerFechaHoy() {
    return formatearFechaLarga(DateTime.now());
  }

  /// Fecha en castellano sin depender de los datos de idioma de `intl`.
  static String formatearFechaLarga(DateTime fecha) {
    final diaSemana = _dias[fecha.weekday % 7];
    final mes = _meses[fecha.month - 1];
    return '$diaSemana, ${fecha.day} de $mes de ${fecha.year}';
  }

  static String fechaAFormatoIso(DateTime date) {
    return DateFormat('yyyy-MM-dd').format(date);
  }

  static const List<String> _mesesCortos = [
    'ene', 'feb', 'mar', 'abr', 'may', 'jun',
    'jul', 'ago', 'sep', 'oct', 'nov', 'dic'
  ];

  /// "23 sep · 10:15", la forma compacta que usan las tarjetas y la línea de
  /// tiempo.
  static String formatearDiaHora(DateTime fecha) {
    final hora = fecha.hour.toString().padLeft(2, '0');
    final minuto = fecha.minute.toString().padLeft(2, '0');
    return '${fecha.day} ${_mesesCortos[fecha.month - 1]} · $hora:$minuto';
  }

  /// Igual que [formatearDiaHora], a partir de una fecha ISO.
  static String formatearDiaHoraIso(String? fechaIso) {
    if (fechaIso == null || fechaIso.isEmpty) return '—';
    final fecha = DateTime.tryParse(fechaIso)?.toLocal();
    if (fecha == null) return '—';
    return formatearDiaHora(fecha);
  }

  /// "23 sep".
  static String formatearDiaMes(DateTime fecha) {
    return '${fecha.day} ${_mesesCortos[fecha.month - 1]}';
  }

  /// Cuánto hace de algo, en lenguaje de mostrador: "Hace 15 min", "Hace 2 h",
  /// "Ayer", "Hace 3 días". Pasada una semana muestra la fecha.
  static String tiempoRelativo(String? fechaIso, {DateTime? ahora}) {
    if (fechaIso == null || fechaIso.isEmpty) return '—';
    final fecha = DateTime.tryParse(fechaIso)?.toLocal();
    if (fecha == null) return '—';

    final referencia = ahora ?? DateTime.now();
    final diferencia = referencia.difference(fecha);
    if (diferencia.isNegative || diferencia.inMinutes < 1) return 'Ahora';
    if (diferencia.inMinutes < 60) return 'Hace ${diferencia.inMinutes} min';

    final hoy = DateTime(referencia.year, referencia.month, referencia.day);
    final dia = DateTime(fecha.year, fecha.month, fecha.day);
    final dias = hoy.difference(dia).inDays;

    if (dias <= 0) return 'Hace ${diferencia.inHours} h';
    if (dias == 1) return 'Ayer';
    if (dias < 7) return 'Hace $dias días';
    return formatearFechaCorta(fechaIso);
  }

  /// Saludo según la hora del día.
  static String saludo({DateTime? ahora}) {
    final hora = (ahora ?? DateTime.now()).hour;
    if (hora >= 5 && hora < 12) return 'Buenos días';
    if (hora >= 12 && hora < 19) return 'Buenas tardes';
    return 'Buenas noches';
  }
}
