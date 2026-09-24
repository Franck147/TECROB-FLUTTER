import '../../data/models/orden_model.dart';
import '../../data/models/tecnico_model.dart';

/// Textos derivados de una orden que repiten varias pantallas.
extension OrdenPresentacion on OrdenModel {
  /// "ORD-0012", sin la almohadilla; el id si la orden aún no tiene número.
  String get codigoCorto {
    final numero = numeroOrden?.trim() ?? '';
    return numero.isNotEmpty ? numero : '#$id';
  }

  /// "HP Pavilion 15 · Laptop".
  String get descripcionEquipo {
    final equipo = this.equipo;
    if (equipo == null) return 'Sin equipo registrado';
    final nombre = equipo.nombreCompleto.trim();
    if (nombre.isEmpty) return equipo.tipoFormateado;
    return '$nombre · ${equipo.tipoFormateado}';
  }

  /// Los accesorios entregados, en el orden en que se registraron. Ese orden
  /// es el que numera los stickers: el primero es ACC-01.
  List<String> get listaAccesorios {
    final texto = equipo?.accesorios?.trim() ?? '';
    if (texto.isEmpty) return const [];
    return texto
        .split(RegExp(r'[,;\n\+]'))
        .map((a) => a.trim())
        .where((a) => a.isNotEmpty)
        .toList();
  }

  /// "Carlos M." o "Sin asignar".
  String get tecnicoCorto => nombreTecnicoCorto(tecnico);
}

/// Nombre y la inicial del apellido: "Carlos M.".
String nombreTecnicoCorto(TecnicoModel? tecnico) {
  if (tecnico == null) return 'Sin asignar';
  final apellido = tecnico.apellido?.trim() ?? '';
  if (apellido.isEmpty) return tecnico.nombre;
  return '${tecnico.nombre} ${apellido[0].toUpperCase()}.';
}

/// Código del sticker de un accesorio: el primero es ACC-01.
String codigoAccesorio(int indice) => 'ACC-${(indice + 1).toString().padLeft(2, '0')}';
