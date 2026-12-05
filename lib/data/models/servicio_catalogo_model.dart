import '../../core/utils/currency_formatter.dart';

class ServicioCatalogoModel {
  final int id;
  final String nombre;
  final String? descripcion;
  final double precioBase;
  final String categoria;
  final String? tipoEquipo;
  final bool activo;
  final String? createdAt;

  // Transient para selección en UI
  bool seleccionado;

  ServicioCatalogoModel({
    required this.id,
    required this.nombre,
    this.descripcion,
    required this.precioBase,
    required this.categoria,
    this.tipoEquipo,
    this.activo = true,
    this.createdAt,
    this.seleccionado = false,
  });

  String get precioFormateado => CurrencyFormatter.format(precioBase);

  /// Tipos de equipo a los que se puede asignar un servicio.
  static const List<String> tiposEquipoDisponibles = [
    'laptop',
    'computadora',
    'impresora',
    'fotocopiadora',
    'tablet',
    'celular',
    'parlante',
  ];

  /// Los tipos de equipo del servicio. Se guardan en una sola columna
  /// separados por coma ("laptop,computadora"). Vacío = todos los equipos.
  List<String> get tiposEquipo => separarTipos(tipoEquipo);

  static List<String> separarTipos(String? texto) {
    final t = texto?.trim().toLowerCase() ?? '';
    if (t.isEmpty || t == 'todos') return const [];
    return [
      for (final parte in t.split(','))
        if (parte.trim().isNotEmpty) parte.trim(),
    ];
  }

  /// El valor para la columna: null si no se marcó ninguno o se marcaron todos.
  static String? unirTipos(Iterable<String> tipos) {
    final elegidos = [
      for (final t in tiposEquipoDisponibles)
        if (tipos.contains(t)) t,
    ];
    if (elegidos.isEmpty || elegidos.length == tiposEquipoDisponibles.length) return null;
    return elegidos.join(',');
  }

  String get categoriaFormateada {
    switch (categoria.toLowerCase()) {
      case 'mantenimiento':
        return 'Mantenimiento';
      case 'reparacion':
        return 'Reparación';
      case 'software':
        return 'Software';
      case 'repuesto':
        return 'Repuesto';
      case 'diagnostico':
        return 'Diagnóstico';
      case 'otro':
      default:
        return 'Otro';
    }
  }

  static double _aDouble(dynamic valor) {
    if (valor == null) return 0.0;
    if (valor is num) return valor.toDouble();
    return double.tryParse(valor.toString()) ?? 0.0;
  }

  factory ServicioCatalogoModel.fromJson(Map<String, dynamic> json) {
    return ServicioCatalogoModel(
      id: json['id'] is int ? json['id'] as int : int.tryParse(json['id'].toString()) ?? 0,
      nombre: json['nombre'] as String? ?? '',
      descripcion: json['descripcion'] as String?,
      precioBase: _aDouble(json['precio_base']),
      categoria: json['categoria'] as String? ?? 'otro',
      tipoEquipo: json['tipo_equipo'] as String?,
      activo: json['activo'] as bool? ?? true,
      createdAt: json['created_at'] as String?,
      seleccionado: false,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'nombre': nombre,
      if (descripcion != null) 'descripcion': descripcion,
      'precio_base': precioBase,
      'categoria': categoria,
      if (tipoEquipo != null) 'tipo_equipo': tipoEquipo,
      'activo': activo,
      if (createdAt != null) 'created_at': createdAt,
    };
  }

  ServicioCatalogoModel copyWith({
    int? id,
    String? nombre,
    String? descripcion,
    double? precioBase,
    String? categoria,
    String? tipoEquipo,
    bool? activo,
    String? createdAt,
    bool? seleccionado,
  }) {
    return ServicioCatalogoModel(
      id: id ?? this.id,
      nombre: nombre ?? this.nombre,
      descripcion: descripcion ?? this.descripcion,
      precioBase: precioBase ?? this.precioBase,
      categoria: categoria ?? this.categoria,
      tipoEquipo: tipoEquipo ?? this.tipoEquipo,
      activo: activo ?? this.activo,
      createdAt: createdAt ?? this.createdAt,
      seleccionado: seleccionado ?? this.seleccionado,
    );
  }
}
