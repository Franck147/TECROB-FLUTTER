/// Especificaciones de una PC o laptop: procesador, placa madre, memoria RAM
/// y hasta dos unidades de almacenamiento.
///
/// Se guardan en equipo.especificaciones como texto, una línea por dato
/// ("Procesador: Intel Core i5"), para que el ticket y el detalle las
/// muestren tal cual sin tener que interpretarlas.
class EspecificacionesPc {
  /// Tipos de equipo que llevan especificaciones.
  static const List<String> tiposConEspecificaciones = ['laptop', 'computadora'];

  static bool aplica(String tipoEquipo) => tiposConEspecificaciones.contains(tipoEquipo);

  // ── Opciones de los selects ──

  /// Familia de procesador y sus gamas.
  static const Map<String, List<String>> procesadores = {
    'Intel': [
      'Core i3',
      'Core i5',
      'Core i7',
      'Core i9',
      'Core Ultra 5',
      'Core Ultra 7',
      'Core Ultra 9',
      'Pentium',
      'Celeron',
    ],
    'AMD Ryzen': ['Ryzen 3', 'Ryzen 5', 'Ryzen 7', 'Ryzen 9'],
    'AMD serie A': ['A4', 'A6', 'A8', 'A9', 'A10', 'A12', 'Athlon'],
    'Apple': ['M1', 'M2', 'M3', 'M4'],
  };

  /// Gamas sugeridas para una familia de procesador, sin distinguir mayúsculas.
  static List<String> gamasPara(String? familia) {
    final clave = _buscarClaveProcesador(familia);
    return clave == null ? const [] : procesadores[clave]!;
  }

  static String? _buscarClaveProcesador(String? familia) {
    final buscada = familia?.trim().toLowerCase() ?? '';
    if (buscada.isEmpty) return null;
    for (final k in procesadores.keys) {
      if (k.toLowerCase() == buscada) return k;
    }
    return null;
  }

  /// Marcas de placa madre más comunes; el modelo se escribe a mano.
  static const List<String> marcasPlacaMadre = [
    'ASUS',
    'Gigabyte',
    'MSI',
    'ASRock',
    'Biostar',
    'Intel',
    'HP',
    'Dell',
    'Lenovo',
    'Acer',
    'Toshiba',
    'Foxconn',
    'ECS',
  ];

  static const List<String> tiposRam = ['DDR3', 'DDR4', 'DDR5'];

  static const List<String> capacidadesRam = [
    '2 GB',
    '4 GB',
    '6 GB',
    '8 GB',
    '12 GB',
    '16 GB',
    '24 GB',
    '32 GB',
    '64 GB',
  ];

  static const List<String> tiposAlmacenamiento = ['HDD', 'SSD SATA', 'SSD M.2'];

  static const List<String> capacidadesAlmacenamiento = [
    '120 GB',
    '128 GB',
    '240 GB',
    '256 GB',
    '320 GB',
    '480 GB',
    '500 GB',
    '512 GB',
    '1 TB',
    '2 TB',
    '4 TB',
  ];

  /// Cuántas unidades de almacenamiento se pueden registrar.
  static const int maxAlmacenamientos = 2;

  // ── Lo elegido ──

  String? familiaProcesador;
  String? gamaProcesador;

  /// Marca y modelo de la placa madre, ej. "ASUS PRIME H510M-E".
  String? placaMadre;
  String? capacidadRam;
  String? tipoRam;
  final List<UnidadAlmacenamiento> almacenamientos = [UnidadAlmacenamiento()];

  /// "Intel Core i5", "AMD Ryzen 5", "AMD A8", o texto libre escrito a mano.
  String? get procesador {
    final fam = familiaProcesador?.trim() ?? '';
    final gam = gamaProcesador?.trim() ?? '';
    if (fam.isEmpty && gam.isEmpty) return null;
    if (fam.isEmpty) return gam;
    if (gam.isEmpty) return fam;
    final marca = fam.toUpperCase().startsWith('AMD') ? 'AMD' : fam;
    return '$marca $gam';
  }

  /// "8 GB DDR4". Null si no se eligió ni escribió nada.
  String? get ram {
    final partes = [capacidadRam, tipoRam]
        .map((p) => p?.trim() ?? '')
        .where((p) => p.isNotEmpty)
        .toList();
    return partes.isEmpty ? null : partes.join(' ');
  }

  void cambiarFamilia(String? familia) {
    final normalizada = (familia == null || familia.trim().isEmpty) ? null : familia;
    if (normalizada == familiaProcesador) return;
    final clavePrevia = _buscarClaveProcesador(familiaProcesador);
    final claveNueva = _buscarClaveProcesador(normalizada);
    if (clavePrevia != null && claveNueva != null && claveNueva != clavePrevia) {
      gamaProcesador = null;
    }
    familiaProcesador = normalizada;
  }

  bool get puedeAgregarAlmacenamiento => almacenamientos.length < maxAlmacenamientos;

  void agregarAlmacenamiento() {
    if (puedeAgregarAlmacenamiento) almacenamientos.add(UnidadAlmacenamiento());
  }

  void quitarAlmacenamiento(int indice) {
    if (almacenamientos.length > 1) almacenamientos.removeAt(indice);
  }

  /// Los datos elegidos como (etiqueta, valor), en el orden del ticket.
  List<(String, String)> get lineas {
    final usadas = almacenamientos.where((a) => a.texto != null).toList();
    return [
      if (procesador != null) ('Procesador', procesador!),
      if (placaMadre?.trim().isNotEmpty ?? false) ('Placa madre', placaMadre!.trim()),
      if (ram != null) ('RAM', ram!),
      for (var i = 0; i < usadas.length; i++)
        (usadas.length > 1 ? 'Almacenamiento ${i + 1}' : 'Almacenamiento', usadas[i].texto!),
    ];
  }

  /// El texto que se guarda en la base, o null si no se eligió nada.
  String? get textoParaGuardar {
    final l = lineas;
    if (l.isEmpty) return null;
    return l.map((e) => '${e.$1}: ${e.$2}').join('\n');
  }

  void limpiar() {
    familiaProcesador = null;
    gamaProcesador = null;
    placaMadre = null;
    capacidadRam = null;
    tipoRam = null;
    almacenamientos
      ..clear()
      ..add(UnidadAlmacenamiento());
  }

  /// Convierte el texto guardado otra vez en (etiqueta, valor) para mostrarlo.
  static List<(String, String)> leer(String? texto) {
    if (texto == null || texto.trim().isEmpty) return const [];
    return [
      for (final linea in texto.split('\n'))
        if (linea.trim().isNotEmpty)
          linea.contains(':')
              ? (
                  linea.substring(0, linea.indexOf(':')).trim(),
                  linea.substring(linea.indexOf(':') + 1).trim(),
                )
              : ('Detalle', linea.trim()),
    ];
  }
}

/// Un disco del equipo: HDD, SSD SATA o SSD M.2, con su capacidad.
class UnidadAlmacenamiento {
  String? tipo;
  String? capacidad;

  UnidadAlmacenamiento({this.tipo, this.capacidad});

  /// "SSD M.2 512 GB". Null si no se eligió ni escribió nada.
  String? get texto {
    final partes = [tipo, capacidad]
        .map((p) => p?.trim() ?? '')
        .where((p) => p.isNotEmpty)
        .toList();
    return partes.isEmpty ? null : partes.join(' ');
  }
}
