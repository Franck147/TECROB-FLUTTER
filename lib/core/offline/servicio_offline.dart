import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../utils/status_helper.dart';
import 'almacen_datos.dart';
import 'errores_conexion.dart';
import 'operacion_pendiente.dart';

/// Dónde quedó un cambio que se mandó a guardar.
enum Guardado {
  /// Ya está en el servidor.
  enServidor,

  /// No había internet: quedó en el equipo y se subirá al volver la conexión.
  enCola,
}

/// Claves de las copias locales.
abstract final class CopiaLocal {
  static const ordenes = 'ordenes';
  static const clientes = 'clientes';
  static const servicios = 'servicios';
  static const tecnicos = 'tecnicos';
  static const perfil = 'perfil';
  static const ajustesTicket = 'ajustes_ticket';
}

/// Permite seguir trabajando sin internet.
///
/// Hace tres cosas:
/// 1. Guarda en el equipo una copia de lo último que se leyó del servidor, y
///    la entrega cuando no hay conexión ([leer]).
/// 2. Pone en cola los cambios hechos sin conexión, los refleja en la copia
///    para que la pantalla los muestre, y los sube en orden cuando vuelve
///    internet ([guardar], [sincronizar]).
/// 3. Avisa a la interfaz (es un [ChangeNotifier]) si hay conexión, cuántos
///    cambios esperan y cuáles rechazó el servidor.
class ServicioOffline extends ChangeNotifier {
  final SupabaseClient? _cliente;
  final AlmacenDatos _almacen;

  /// Sin [supabase] usa el cliente global, que se pide recién al usarlo.
  /// Sin [almacen] la copia vive sólo en memoria (lo usan las pruebas).
  ServicioOffline({SupabaseClient? supabase, AlmacenDatos? almacen})
      : _cliente = supabase,
        _almacen = almacen ?? AlmacenEnMemoria();

  SupabaseClient get _supabase => _cliente ?? Supabase.instance.client;

  static const _clavePendientes = 'pendientes';
  static const _claveRechazadas = 'rechazadas';

  /// Lo que se espera al servidor antes de darlo por inalcanzable.
  static const _espera = Duration(seconds: 20);

  /// Sin conexión, no se vuelve a probar la red antes de este tiempo: así
  /// cada pantalla abre al instante con la copia en vez de esperar un fallo.
  static const _pausaEntrePruebas = Duration(seconds: 15);

  bool _enLinea = true;
  DateTime? _ultimaPrueba;
  DateTime? _fechaCopia;
  bool _sincronizando = false;
  int _version = 0;
  List<OperacionPendiente> _pendientes = [];
  List<OperacionPendiente> _rechazadas = [];

  StreamSubscription<List<ConnectivityResult>>? _suscripcionRed;
  Timer? _reintento;
  Future<void>? _sincronizacionEnCurso;

  bool get enLinea => _enLinea;
  bool get sincronizando => _sincronizando;

  /// Cuándo se descargaron por última vez las órdenes del servidor.
  DateTime? get fechaCopia => _fechaCopia;

  List<OperacionPendiente> get pendientes => List.unmodifiable(_pendientes);
  List<OperacionPendiente> get rechazadas => List.unmodifiable(_rechazadas);

  /// Sube cada vez que se suben cambios o vuelve la conexión: las pantallas
  /// la escuchan para recargar con los datos del servidor.
  int get version => _version;

  bool tienePendientes(int ordenId) => _pendientes.any((op) => op.ordenId == ordenId);

  Future<void> iniciar() async {
    _pendientes = _leerOperaciones(await _almacen.leer(_clavePendientes));
    _rechazadas = _leerOperaciones(await _almacen.leer(_claveRechazadas));
    final copia = await _almacen.leer(CopiaLocal.ordenes);
    if (copia is Map) _fechaCopia = DateTime.tryParse('${copia['fecha']}');

    try {
      final red = Connectivity();
      if (_sinRed(await red.checkConnectivity())) _marcarSinConexion();
      _suscripcionRed = red.onConnectivityChanged.listen(_alCambiarRed);
    } catch (e) {
      // Sin el detector igual funciona: se nota la falta de red al fallar
      // una petición y el reintento periódico nota cuando vuelve.
      debugPrint('No se pudo vigilar la red: $e');
    }

    _reintento = Timer.periodic(const Duration(seconds: 30), (_) {
      if (!_enLinea || _pendientes.isNotEmpty) sincronizar();
    });
  }

  @override
  void dispose() {
    _suscripcionRed?.cancel();
    _reintento?.cancel();
    super.dispose();
  }

  static bool _sinRed(List<ConnectivityResult> r) =>
      r.isEmpty || r.every((x) => x == ConnectivityResult.none);

  void _alCambiarRed(List<ConnectivityResult> resultado) {
    if (_sinRed(resultado)) {
      _marcarSinConexion();
    } else {
      // Hay red, pero puede no haber internet: se comprueba subiendo lo
      // pendiente o con una consulta mínima.
      _ultimaPrueba = null;
      sincronizar();
    }
  }

  void _marcarSinConexion() {
    _ultimaPrueba = DateTime.now();
    if (!_enLinea) return;
    _enLinea = false;
    notifyListeners();
  }

  void _marcarEnLinea() {
    _ultimaPrueba = DateTime.now();
    if (_enLinea) return;
    _enLinea = true;
    _version++;
    notifyListeners();
  }

  bool get _convieneProbarRed =>
      _enLinea ||
      _ultimaPrueba == null ||
      DateTime.now().difference(_ultimaPrueba!) > _pausaEntrePruebas;

  // ── Lecturas ──

  /// Pide los datos al servidor y, si no hay conexión, los saca de la copia.
  ///
  /// Antes de leer sube lo pendiente: si quedaran cambios sin subir, el
  /// servidor devolvería datos sin ellos y la pantalla los "desharía". Por lo
  /// mismo, mientras haya cambios en cola se lee de la copia, que ya los tiene.
  Future<T> leer<T>({
    required Future<T> Function() remoto,
    required Future<T?> Function() local,
  }) async {
    if (_convieneProbarRed) {
      if (_pendientes.isNotEmpty) await sincronizar();
      if (_pendientes.isEmpty) {
        try {
          final resultado = await remoto().timeout(_espera);
          _marcarEnLinea();
          return resultado;
        } catch (e) {
          if (!esErrorDeConexion(e)) rethrow;
          _marcarSinConexion();
        }
      }
    }
    final copia = await local();
    if (copia == null) throw const SinConexionException();
    return copia;
  }

  /// Para lo que sólo se puede hacer con internet (crear órdenes, clientes,
  /// técnicos o servicios). Pone un tiempo límite y registra si hay red.
  Future<T> soloEnLinea<T>(Future<T> Function() accion) async {
    try {
      final resultado = await accion().timeout(_espera);
      _marcarEnLinea();
      return resultado;
    } catch (e) {
      if (esErrorDeConexion(e)) _marcarSinConexion();
      rethrow;
    }
  }

  /// Comprueba ahora si hay internet. Devuelve si lo hay.
  Future<bool> comprobarConexion() async {
    try {
      await _supabase
          .from('servicio_catalogo')
          .select('id')
          .limit(1)
          .retry(enabled: false)
          .timeout(const Duration(seconds: 8));
      _marcarEnLinea();
    } catch (e) {
      if (esErrorDeConexion(e)) {
        _marcarSinConexion();
      } else {
        // El servidor respondió, aunque fuera con un error: hay conexión.
        _marcarEnLinea();
      }
    }
    return _enLinea;
  }

  // ── Copias locales ──

  Future<Object?> leerCopia(String clave) async {
    final copia = await _almacen.leer(clave);
    return copia is Map ? copia['datos'] : null;
  }

  Future<void> guardarCopia(String clave, Object? datos) async {
    final ahora = DateTime.now();
    await _almacen.guardar(clave, {'fecha': ahora.toIso8601String(), 'datos': datos});
    if (clave == CopiaLocal.ordenes) {
      _fechaCopia = ahora;
      notifyListeners();
    }
  }

  /// Cambia la copia sin tocar su fecha: lo hecho en el equipo no cuenta
  /// como datos frescos del servidor.
  Future<void> modificarCopia(String clave, void Function(List<dynamic> filas) cambiar) async {
    final copia = await _almacen.leer(clave);
    if (copia is! Map || copia['datos'] is! List) return;
    cambiar(copia['datos'] as List<dynamic>);
    await _almacen.guardar(clave, copia);
  }

  /// Pone una orden recién leída del servidor en la copia de órdenes.
  Future<void> actualizarOrdenEnCopia(Map<String, dynamic> orden) {
    return modificarCopia(CopiaLocal.ordenes, (filas) {
      final i = filas.indexWhere((o) => o is Map && o['id'] == orden['id']);
      if (i >= 0) {
        filas[i] = orden;
      } else {
        filas.insert(0, orden);
      }
    });
  }

  // ── Escrituras ──

  /// Guarda un cambio en el servidor o, si no hay internet, lo deja en cola.
  ///
  /// Un error del servidor (permiso, regla de la base) se propaga igual que
  /// antes: sólo la falta de conexión manda el cambio a la cola.
  Future<Guardado> guardar(OperacionPendiente operacion) async {
    var op = operacion;
    if (_convieneProbarRed) {
      // Lo anterior sube primero, para que los cambios lleguen en orden.
      if (_pendientes.isNotEmpty) await sincronizar();
      if (_pendientes.isEmpty) {
        try {
          await _ejecutar(op, desdeCola: false).timeout(_espera);
          _marcarEnLinea();
          return Guardado.enServidor;
        } catch (e) {
          if (!esErrorDeConexion(e)) rethrow;
          _marcarSinConexion();
          op = op.copyWith(dudosa: !esFalloAntesDeEnviar(e));
        }
      }
    }
    await _encolar(op);
    return Guardado.enCola;
  }

  Future<void> _encolar(OperacionPendiente op) async {
    _pendientes.add(op);
    await _guardarOperaciones();
    try {
      await _aplicarEnCopias(op);
    } catch (e) {
      debugPrint('No se pudo reflejar el cambio en la copia local: $e');
    }
    notifyListeners();
  }

  /// Sube los cambios en cola, del más antiguo al más nuevo. Si no hay
  /// ninguno y estamos sin conexión, comprueba si ya volvió.
  Future<void> sincronizar() {
    return _sincronizacionEnCurso ??=
        _sincronizar().whenComplete(() => _sincronizacionEnCurso = null);
  }

  /// Reintenta ya, sin esperar la pausa entre pruebas.
  Future<void> reintentarAhora() {
    _ultimaPrueba = null;
    return sincronizar();
  }

  Future<void> _sincronizar() async {
    if (_pendientes.isEmpty) {
      if (!_enLinea) await comprobarConexion();
      return;
    }

    _sincronizando = true;
    notifyListeners();
    var procesadas = 0;
    try {
      while (_pendientes.isNotEmpty) {
        final op = _pendientes.first;
        try {
          await _ejecutar(op, desdeCola: true).timeout(_espera);
          _marcarEnLinea();
        } catch (e) {
          if (esErrorDeConexion(e)) {
            _marcarSinConexion();
            break;
          }
          if (_esSesionVencida(e)) {
            // El permiso de la sesión venció mientras no había red. Se
            // renueva y la operación se intenta en la próxima vuelta.
            await _renovarSesion();
            break;
          }
          // El servidor la rechazó: no tiene sentido reintentarla. Queda a
          // la vista del usuario para que sepa que no se aplicó.
          _rechazadas.add(op.copyWith(error: mensajeDeError(e)));
          await _almacen.guardar(
            _claveRechazadas,
            _rechazadas.map((r) => r.toJson()).toList(),
          );
        }
        _pendientes.removeAt(0);
        await _guardarOperaciones();
        procesadas++;
      }
    } finally {
      _sincronizando = false;
      if (procesadas > 0) _version++;
      notifyListeners();
    }
  }

  static bool _esSesionVencida(Object e) {
    if (e is AuthException) return true;
    final texto = e.toString();
    return texto.contains('JWT') || texto.contains('PGRST301') || texto.contains('PGRST303');
  }

  Future<void> _renovarSesion() async {
    try {
      await _supabase.auth.refreshSession();
    } catch (e) {
      debugPrint('No se pudo renovar la sesión: $e');
      if (esErrorDeConexion(e)) _marcarSinConexion();
    }
  }

  Future<void> _ejecutar(OperacionPendiente op, {required bool desdeCola}) async {
    final d = op.datos;
    switch (op.tipo) {
      case TipoOperacion.estadoOrden:
        if (desdeCola && await _estadoYaNoAplica(op)) return;
        await _supabase.from('orden').update({'estado': d['estado']}).eq('id', d['orden_id'] as int);

      case TipoOperacion.editarOrden:
        final cambios = Map<String, dynamic>.from(d['cambios'] as Map);
        await _supabase.from('orden').update(cambios).eq('id', d['orden_id'] as int);

      case TipoOperacion.pago:
        if (op.dudosa && await _pagoYaRegistrado(op)) return;
        final filas = [
          for (final parte in op.partesPago)
            {
              'orden_id': d['orden_id'],
              'monto': parte['monto'],
              'metodo': parte['metodo'],
              if (parte['numero_operacion'] != null) 'numero_operacion': parte['numero_operacion'],
              if (d['nota'] != null) 'nota': d['nota'],
            },
        ];
        // Un pago mixto va en un solo INSERT de varias filas: es una sola
        // sentencia, así que entran todas o ninguna, y el disparador que
        // revisa el saldo ya ve la fila anterior al revisar la siguiente.
        await _supabase.from('pago').insert(filas.length == 1 ? filas.single : filas);

      case TipoOperacion.editarCliente:
        final cambios = Map<String, dynamic>.from(d['cambios'] as Map);
        await _supabase.from('cliente').update(cambios).eq('id', d['cliente_id'] as int);

      default:
        throw StateError('Tipo de cambio desconocido: ${op.tipo}');
    }
  }

  /// Un cambio de estado hecho sin conexión choca si, mientras tanto, otra
  /// persona movió la orden a otro estado: aplicarlo la haría retroceder (por
  /// ejemplo, de «Entregado» otra vez a «Listo»). Devuelve true si la orden ya
  /// está en el estado pedido y no hay nada que hacer.
  Future<bool> _estadoYaNoAplica(OperacionPendiente op) async {
    final d = op.datos;
    final fila = await _supabase
        .from('orden')
        .select('estado')
        .eq('id', d['orden_id'] as int)
        .maybeSingle()
        .retry(enabled: false);
    if (fila == null) {
      throw const ConflictoException('La orden ya no existe en el servidor.');
    }
    final actual = fila['estado'] as String?;
    if (actual == d['estado']) return true;
    final previo = d['estado_prev'] as String?;
    if (previo != null && actual != previo) {
      throw ConflictoException(
        'Mientras estabas sin conexión la orden pasó a '
        '«${StatusHelper.obtenerTexto(actual)}»; no se cambió a '
        '«${StatusHelper.obtenerTexto(d['estado'] as String?)}».',
      );
    }
    return false;
  }

  /// Si el primer intento de un cobro se cortó, el servidor pudo haberlo
  /// guardado. Se busca un cobro igual registrado a esa misma hora.
  /// En un pago mixto basta con buscar la primera parte: las filas entran
  /// juntas en un solo INSERT.
  Future<bool> _pagoYaRegistrado(OperacionPendiente op) async {
    final d = op.datos;
    final parte = op.partesPago.first;
    final hora = DateTime.parse(op.creada);
    final filas = await _supabase
        .from('pago')
        .select('id')
        .eq('orden_id', d['orden_id'] as int)
        .eq('monto', parte['monto'] as num)
        .eq('metodo', parte['metodo'] as String)
        .gte('created_at', hora.subtract(const Duration(minutes: 3)).toIso8601String())
        .lte('created_at', hora.add(const Duration(minutes: 3)).toIso8601String())
        .limit(1)
        .retry(enabled: false);
    return filas.isNotEmpty;
  }

  // ── Reflejar en la copia lo hecho sin conexión ──

  Future<void> _aplicarEnCopias(OperacionPendiente op) async {
    final d = op.datos;
    final ahora = DateTime.now().toUtc().toIso8601String();
    // Los registros creados en el equipo llevan id negativo: no chocan con
    // los del servidor y se reemplazan al descargar los datos reales.
    final idLocal = -(DateTime.now().millisecondsSinceEpoch % 1000000000);

    if (op.tipo == TipoOperacion.editarCliente) {
      final cambios = Map<String, dynamic>.from(d['cambios'] as Map);
      final clienteId = d['cliente_id'];
      await modificarCopia(CopiaLocal.clientes, (filas) {
        for (final c in filas) {
          if (c is Map && c['id'] == clienteId) c.addAll(cambios);
        }
      });
      await modificarCopia(CopiaLocal.ordenes, (filas) {
        for (final o in filas) {
          if (o is Map && o['cliente'] is Map && (o['cliente'] as Map)['id'] == clienteId) {
            (o['cliente'] as Map).addAll(cambios);
          }
        }
      });
      return;
    }

    final tecnicos = op.tipo == TipoOperacion.editarOrden
        ? await leerCopia(CopiaLocal.tecnicos)
        : null;

    await modificarCopia(CopiaLocal.ordenes, (filas) {
      for (final fila in filas) {
        if (fila is! Map || fila['id'] != d['orden_id']) continue;
        final o = fila as Map<String, dynamic>;
        o['updated_at'] = ahora;

        switch (op.tipo) {
          case TipoOperacion.estadoOrden:
            final previo = o['estado'];
            o['estado'] = d['estado'];
            o['historial_estado'] = [
              ...?(o['historial_estado'] as List?),
              {
                'id': idLocal,
                'orden_id': d['orden_id'],
                'estado_prev': previo,
                'estado_nuevo': d['estado'],
                'created_at': ahora,
              },
            ];

          case TipoOperacion.pago:
            final partes = op.partesPago;
            var total = 0.0;
            o['pago'] = [
              ...?(o['pago'] as List?),
              for (var i = 0; i < partes.length; i++)
                {
                  'id': idLocal - i,
                  'orden_id': d['orden_id'],
                  'monto': (partes[i]['monto'] as num).toDouble(),
                  'metodo': partes[i]['metodo'],
                  'numero_operacion': partes[i]['numero_operacion'],
                  'nota': d['nota'],
                  'created_at': ahora,
                },
            ];
            for (final parte in partes) {
              total += (parte['monto'] as num).toDouble();
            }
            o['saldo_pendiente'] = _numero(o['saldo_pendiente']) - total;

          case TipoOperacion.editarOrden:
            final cambios = Map<String, dynamic>.from(d['cambios'] as Map);
            o.addAll(cambios);
            if (cambios.containsKey('descuento')) {
              // La misma cuenta que hace la base al guardar.
              final subtotal = _numero(o['subtotal']);
              final total = subtotal - _numero(o['descuento']);
              final pagado = [
                for (final p in (o['pago'] as List? ?? const []))
                  if (p is Map) _numero(p['monto']),
              ].fold<double>(0, (a, b) => a + b);
              o['total'] = total < 0 ? 0.0 : total;
              o['saldo_pendiente'] = (o['total'] as double) - pagado;
            }
            if (cambios.containsKey('tecnico_id')) {
              final id = cambios['tecnico_id'];
              o['tecnico'] = tecnicos is List
                  ? tecnicos.firstWhere((t) => t is Map && t['id'] == id, orElse: () => null)
                  : null;
            }
        }
      }
    });
  }

  static double _numero(Object? valor) {
    if (valor is num) return valor.toDouble();
    return double.tryParse('$valor') ?? 0.0;
  }

  // ── Cola y rechazos ──

  static List<OperacionPendiente> _leerOperaciones(Object? json) {
    if (json is! List) return [];
    final lista = <OperacionPendiente>[];
    for (final item in json) {
      try {
        lista.add(OperacionPendiente.fromJson(Map<String, dynamic>.from(item as Map)));
      } catch (e) {
        debugPrint('Se ignora un cambio guardado que no se pudo leer: $e');
      }
    }
    return lista;
  }

  Future<void> _guardarOperaciones() =>
      _almacen.guardar(_clavePendientes, _pendientes.map((op) => op.toJson()).toList());

  /// Quita de la lista un cambio que el servidor rechazó, una vez visto.
  Future<void> descartarRechazada(String id) async {
    _rechazadas.removeWhere((op) => op.id == id);
    await _almacen.guardar(_claveRechazadas, _rechazadas.map((r) => r.toJson()).toList());
    notifyListeners();
  }

  Future<void> descartarTodasLasRechazadas() async {
    _rechazadas.clear();
    await _almacen.guardar(_claveRechazadas, null);
    notifyListeners();
  }

  /// Al cerrar sesión: el siguiente usuario del equipo no debe ver la copia
  /// ni heredar cambios ajenos.
  Future<void> borrarTodo() async {
    _pendientes.clear();
    _rechazadas.clear();
    _fechaCopia = null;
    await _almacen.borrarTodo();
    notifyListeners();
  }
}
