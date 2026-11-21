import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/services/pdf_invoice_service.dart';
import '../../../core/services/whatsapp_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/date_formatter.dart';
import '../../../data/models/orden_model.dart';
import '../../providers/app_providers.dart';
import '../../widgets/create_service_dialog.dart';
import '../../widgets/imprimir_stickers_dialog.dart';
import '../../widgets/orden_extras.dart';
import '../../widgets/ui_kit.dart';
import '../ordenes/detalle_orden_screen.dart';
import 'nueva_orden_formulario.dart';
import 'widgets/paso_accesorios.dart';
import 'widgets/paso_cliente.dart';
import 'widgets/paso_equipo.dart';
import 'widgets/paso_servicios.dart';
import 'widgets/resumen_orden_sheet.dart';
import 'widgets/wizard_widgets.dart';

/// Recepción de un equipo en cuatro pasos: cliente, equipo, accesorios y
/// servicios.
///
/// La pantalla sólo orquesta: guarda el estado del formulario, valida el paso
/// visible antes de dejar avanzar, y al final delega el guardado en los
/// repositorios. Cada paso vive en su propio archivo bajo `widgets/`.
class NuevaOrdenScreen extends ConsumerStatefulWidget {
  final VoidCallback onOrderCreated;

  const NuevaOrdenScreen({super.key, required this.onOrderCreated});

  @override
  ConsumerState<NuevaOrdenScreen> createState() => _NuevaOrdenScreenState();
}

class _NuevaOrdenScreenState extends ConsumerState<NuevaOrdenScreen> {
  static const List<String> _etiquetasPasos = ['Cliente', 'Equipo', 'Accesorios', 'Servicios'];

  final _datos = NuevaOrdenFormulario();
  final _scrollController = ScrollController();

  int _paso = 0;

  /// 1 al avanzar y -1 al retroceder: decide de qué lado entra el paso.
  int _direccion = 1;
  bool _guardando = false;

  @override
  void dispose() {
    _datos.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _refrescar() => setState(() {});

  /// Hay algo escrito que se perdería al salir.
  bool get _tieneDatos {
    final campos = [
      _datos.dni,
      _datos.nombre,
      _datos.telefono,
      _datos.marca,
      _datos.desperfecto,
    ];
    return campos.any((c) => c.text.trim().isNotEmpty) ||
        _datos.accesorios.isNotEmpty ||
        _datos.servicios.isNotEmpty;
  }

  // ── Navegación entre pasos ──

  /// Clave del formulario del paso visible. El de accesorios no tiene
  /// campos obligatorios, así que no la necesita.
  GlobalKey<FormState>? get _claveFormActual {
    switch (_paso) {
      case 0:
        return _datos.claveFormCliente;
      case 1:
        return _datos.claveFormEquipo;
      case 3:
        return _datos.claveFormCobro;
      default:
        return null;
    }
  }

  bool _validarPasoActual() {
    final estado = _claveFormActual?.currentState;
    if (estado == null) return true;
    if (estado.validate()) return true;

    HapticFeedback.mediumImpact();
    _avisar('Revisa los campos marcados antes de continuar', esError: true);
    return false;
  }

  void _irA(int paso) {
    if (paso == _paso) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _direccion = paso > _paso ? 1 : -1;
      _paso = paso;
    });
    if (_scrollController.hasClients) _scrollController.jumpTo(0);
  }

  void _avanzar() {
    if (!_validarPasoActual()) return;
    if (_paso < _etiquetasPasos.length - 1) {
      HapticFeedback.selectionClick();
      _irA(_paso + 1);
    } else {
      _revisarYRegistrar();
    }
  }

  void _retroceder() {
    if (_paso > 0) _irA(_paso - 1);
  }

  void _avisar(String mensaje, {bool esError = false}) {
    if (!mounted) return;
    mostrarAviso(context, mensaje, esError: esError);
  }

  void _vaciar() {
    setState(() {
      _datos.limpiar();
      _direccion = -1;
      _paso = 0;
    });
    _avisar('Formulario vaciado');
  }

  Future<bool> _confirmarSalida() async {
    final salir = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('¿Descartar la orden?'),
        content: const Text('Los datos que ingresaste se perderán.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Seguir editando'),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: AppColors.errorOf(ctx)),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Descartar'),
          ),
        ],
      ),
    );
    return salir ?? false;
  }

  // ── Búsqueda de cliente por documento ──

  Future<void> _buscarDni(String dniIngresado) async {
    final dni = dniIngresado.replaceAll(RegExp(r'\D'), '').trim();
    if (dni.length != 8) {
      _avisar('El DNI debe tener exactamente 8 dígitos numéricos.');
      return;
    }

    setState(() {
      _datos.buscandoDni = true;
      _datos.dniMensaje = null;
    });

    // 1. Cliente ya registrado en la base.
    try {
      final existente = await ref.read(clienteRepositoryProvider).buscarClientePorDni(dni);

      if (existente != null) {
        if (!mounted) return;
        setState(() {
          _datos.buscandoDni = false;
          _datos.clienteSeleccionado = existente;
          _datos.nombre.text = existente.nombre;
          _datos.apellido.text = existente.apellido ?? '';
          if (existente.telefono != null && existente.telefono!.isNotEmpty) {
            _datos.telefono.text = existente.telefono!;
          }
          if (existente.email != null && existente.email!.isNotEmpty) {
            _datos.email.text = existente.email!;
          }
          _datos.dniMensajeEsExito = true;
          _datos.dniMensaje = 'Cliente ya registrado: ${existente.nombreCompleto}';
        });
        return;
      }
    } catch (e) {
      debugPrint('Aviso: error buscando cliente en la base local: $e');
    }

    // 2. Consulta a RENIEC a través de ApisPeru. Sin token no hay consulta, y
    //    decir "no encontrado" haría creer que el DNI no existe.
    final servicioDni = ref.read(dniServiceProvider);
    if (!servicioDni.disponible) {
      if (!mounted) return;
      setState(() {
        _datos.buscandoDni = false;
        _datos.clienteSeleccionado = null;
        _datos.dniMensajeEsExito = false;
        _datos.dniMensaje = 'La búsqueda en RENIEC está desactivada porque falta '
            'el token de ApisPeru. Escribe los datos a mano.';
      });
      return;
    }

    final datosDni = await servicioDni.consultarDni(dni);
    if (!mounted) return;

    setState(() {
      _datos.buscandoDni = false;
      _datos.clienteSeleccionado = null;

      final nombres = datosDni?.nombres?.trim() ?? '';
      if (nombres.isNotEmpty) {
        _datos.nombre.text = nombres;
        _datos.apellido.text = datosDni!.apellidosCompletos;
        _datos.dniMensajeEsExito = true;
        _datos.dniMensaje =
            'Datos traídos de RENIEC: ${datosDni.nombreCompleto}. Falta el celular.';
      } else {
        _datos.dniMensajeEsExito = false;
        _datos.dniMensaje = 'DNI no encontrado en RENIEC. Escribe los datos a mano.';
      }
    });
  }

  // ── Catálogo de servicios ──

  Future<void> _abrirSelectorServicios() async {
    final resultado = await mostrarHoja<_ResultadoSelector>(
      context,
      builder: (_) => _SelectorServiciosSheet(
        seleccionInicial: _datos.servicios.map((s) => s.id).toSet(),
      ),
    );
    if (!mounted || resultado == null) return;

    if (resultado.crearNuevo) {
      _crearServicioEnCaliente();
      return;
    }

    final servicios = ref.read(catalogoProvider).todosLosServicios;
    setState(() {
      _datos.servicios
        ..clear()
        ..addAll(servicios.where((s) => resultado.seleccion.contains(s.id)));
    });
  }

  void _crearServicioEnCaliente() {
    showDialog<void>(
      context: context,
      builder: (ctx) => CreateServiceDialog(
        onSave: (nuevo) async {
          final creado = await ref.read(catalogoProvider.notifier).agregarServicio(nuevo);
          if (creado && mounted) _abrirSelectorServicios();
        },
      ),
    );
  }

  // ── Registro de la orden ──

  Future<void> _revisarYRegistrar() async {
    if (!_validarPasoActual()) return;

    // Los pasos anteriores ya no están montados, así que se revisan a mano.
    if (_datos.nombre.text.trim().isEmpty || _datos.telefono.text.trim().isEmpty) {
      _avisar('Faltan datos del cliente', esError: true);
      _irA(0);
      return;
    }
    if (_datos.marca.text.trim().isEmpty || _datos.desperfecto.text.trim().isEmpty) {
      _avisar('Faltan datos del equipo', esError: true);
      _irA(1);
      return;
    }

    final confirmado = await ResumenOrdenSheet.mostrar(context, _datos);
    if (confirmado && mounted) await _guardarOrden();
  }

  Future<void> _guardarOrden() async {
    final tecnicoId = ref.read(authProvider).tecnico?.id;

    if (tecnicoId == null) {
      _avisar('Tu sesión no tiene un técnico asignado', esError: true);
      return;
    }

    setState(() => _guardando = true);

    try {
      final descripcion = _datos.descripcionParaGuardar;
      final datosOrden = <String, dynamic>{
        'tecnico_id': tecnicoId,
        'estado': 'pendiente',
        'prioridad': _datos.prioridad,
        'adelanto': _datos.montoAdelanto,
        'metodo_adelanto': _datos.metodoAdelanto,
        'descuento': 0.0,
        if (_datos.contrasena.text.trim().isNotEmpty)
          'contrasena_equipo': _datos.contrasena.text.trim(),
        if (_datos.fechaPrometida != null)
          'fecha_prometida': DateFormatter.fechaAFormatoIso(_datos.fechaPrometida!),
      };

      final datosEquipo = <String, dynamic>{
        'tipo': _datos.tipoEquipo,
        'marca': _datos.marca.text.trim(),
        if (_datos.modelo.text.trim().isNotEmpty) 'modelo': _datos.modelo.text.trim(),
        if (_datos.serie.text.trim().isNotEmpty) 'numero_serie': _datos.serie.text.trim(),
        'desperfecto': _datos.desperfecto.text.trim(),
        if (descripcion.isNotEmpty) 'descripcion_general': descripcion,
        if (_datos.especificacionesParaGuardar != null)
          'especificaciones': _datos.especificacionesParaGuardar,
        if (_datos.accesorios.isNotEmpty) 'accesorios': _datos.accesorios.join(', '),
      };

      final orden = await ref.read(ordenRepositoryProvider).crearOrdenCompleta(
            datosCliente: _datosCliente(),
            datosOrden: datosOrden,
            datosEquipo: datosEquipo,
            servicios: _datos.servicios,
          );

      if (!mounted) return;
      HapticFeedback.mediumImpact();
      setState(() {
        _datos.limpiar();
        _direccion = -1;
        _paso = 0;
      });
      _mostrarExito(orden);
    } catch (e) {
      if (mounted) {
        _avisar(
          'No se pudo guardar la orden: ${mensajeDeError(e, accion: 'guardar una orden nueva')}',
          esError: true,
        );
      }
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }

  /// Los datos del cliente tal como viajan a la función de base.
  ///
  /// Si lleva id, la función actualiza ese cliente; si no, lo crea. Va en la
  /// misma llamada que la orden a propósito: guardarlo antes por separado
  /// dejaba el cliente escrito aunque la orden fallara después.
  Map<String, dynamic> _datosCliente() {
    final apellido = _datos.apellido.text.trim();
    final telefono = _datos.telefono.text.trim();
    final email = _datos.email.text.trim();
    final dni = _datos.dni.text.trim();
    final existente = _datos.clienteSeleccionado;

    return {
      if (existente != null) 'id': existente.id,
      'nombre': _datos.nombre.text.trim(),
      if (apellido.isNotEmpty) 'apellido': apellido,
      if (dni.isNotEmpty) 'dni': dni,
      if (telefono.isNotEmpty) 'telefono': telefono,
      if (email.isNotEmpty) 'email': email,
    };
  }

  void _mostrarExito(OrdenModel orden) {
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => _DialogoExito(
        orden: orden,
        onVerOrden: () {
          Navigator.of(ctx).pop();
          Navigator.of(context).pushReplacement(
            MaterialPageRoute<void>(builder: (_) => DetalleOrdenScreen(ordenId: orden.id)),
          );
        },
        onIrALista: () {
          Navigator.of(ctx).pop();
          widget.onOrderCreated();
        },
      ),
    );
  }

  // ── Construcción ──

  @override
  Widget build(BuildContext context) {
    final nombre = _datos.nombreCompletoCliente;
    final subtitulo = _datos.nombre.text.trim().isNotEmpty
        ? nombre
        : 'Paso ${_paso + 1} de ${_etiquetasPasos.length}';

    return PopScope(
      canPop: !_tieneDatos || _guardando,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final salir = await _confirmarSalida();
        if (salir && context.mounted) Navigator.of(context).pop();
      },
      child: Scaffold(
        backgroundColor: AppColors.fondoTarjetaOf(context),
        appBar: BarraApp(
          titulo: 'Nueva orden',
          subtitulo: subtitulo,
          fondo: AppColors.fondoTarjetaOf(context),
          acciones: [
            BotonIcono(
              icono: Icons.restart_alt_rounded,
              tooltip: 'Vaciar formulario',
              onPressed: _guardando ? null : _vaciar,
            ),
          ],
        ),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(AppTheme.margen, 4, AppTheme.margen, 12),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 640),
                  child: BarraPasos(
                    pasoActual: _paso,
                    etiquetas: _etiquetasPasos,
                    onTocarPaso: _guardando ? null : _irA,
                  ),
                ),
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                controller: _scrollController,
                padding: const EdgeInsets.fromLTRB(AppTheme.margen, 8, AppTheme.margen, 32),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 640),
                    child: _EntradaPaso(
                      key: ValueKey(_paso),
                      direccion: _direccion,
                      child: _construirPaso(),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        bottomNavigationBar: _construirBarraAcciones(),
      ),
    );
  }

  Widget _construirPaso() {
    switch (_paso) {
      case 0:
        return PasoCliente(
          datos: _datos,
          onBuscarDni: _buscarDni,
          onCambio: _refrescar,
        );
      case 1:
        return PasoEquipo(datos: _datos, onCambio: _refrescar);
      case 2:
        return PasoAccesorios(datos: _datos, onCambio: _refrescar);
      default:
        return PasoServicios(
          datos: _datos,
          onAbrirCatalogo: _abrirSelectorServicios,
          onCambio: _refrescar,
        );
    }
  }

  Widget _construirBarraAcciones() {
    final esUltimo = _paso == _etiquetasPasos.length - 1;

    return BarraAccionInferior(
      child: Row(
        children: [
          if (_paso > 0) ...[
            Expanded(
              child: BotonApp(
                texto: 'Atrás',
                tipo: TipoBoton.contorno,
                onPressed: _guardando ? null : _retroceder,
              ),
            ),
            const SizedBox(width: 12),
          ],
          Expanded(
            flex: 2,
            child: BotonApp(
              texto: esUltimo ? 'Revisar y registrar' : 'Continuar',
              icono: esUltimo ? Icons.fact_check_outlined : null,
              cargando: _guardando,
              onPressed: _avanzar,
            ),
          ),
        ],
      ),
    );
  }
}

/// Entrada de cada paso: se desliza desde el lado hacia el que se avanza.
class _EntradaPaso extends StatelessWidget {
  final int direccion;
  final Widget child;

  const _EntradaPaso({super.key, required this.direccion, required this.child});

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: AppTheme.duracionLarga,
      curve: AppTheme.curvaSalida,
      builder: (context, t, hijo) => Opacity(
        opacity: t.clamp(0.0, 1.0),
        child: Transform.translate(
          offset: Offset(direccion * 28 * (1 - t), 0),
          child: hijo,
        ),
      ),
      child: child,
    );
  }
}

// ═══════════════════════════════════════════════════════════════════
//  Selector de servicios del catálogo
// ═══════════════════════════════════════════════════════════════════

class _ResultadoSelector {
  final Set<int> seleccion;
  final bool crearNuevo;

  const _ResultadoSelector({this.seleccion = const {}, this.crearNuevo = false});
}

class _SelectorServiciosSheet extends ConsumerStatefulWidget {
  final Set<int> seleccionInicial;

  const _SelectorServiciosSheet({required this.seleccionInicial});

  @override
  ConsumerState<_SelectorServiciosSheet> createState() => _SelectorServiciosSheetState();
}

class _SelectorServiciosSheetState extends ConsumerState<_SelectorServiciosSheet> {
  late final Set<int> _seleccion = {...widget.seleccionInicial};
  String _consulta = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (ref.read(catalogoProvider).todosLosServicios.isEmpty) {
        ref.read(catalogoProvider.notifier).cargarServicios();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final estado = ref.watch(catalogoProvider);
    final q = _consulta.trim().toLowerCase();
    final servicios = estado.todosLosServicios
        .where((s) => q.isEmpty || s.nombre.toLowerCase().contains(q))
        .toList();
    final azul = AppColors.primarioOf(context);

    Widget contenido;
    if (estado.isLoading && estado.todosLosServicios.isEmpty) {
      contenido = const Padding(
        padding: EdgeInsets.all(32),
        child: Center(child: CircularProgressIndicator()),
      );
    } else if (servicios.isEmpty) {
      contenido = EstadoVacio(
        icono: Icons.inventory_2_outlined,
        titulo: estado.todosLosServicios.isEmpty ? 'El catálogo está vacío' : 'Sin resultados',
        mensaje: estado.todosLosServicios.isEmpty
            ? 'Crea el primer servicio con el botón "Nuevo".'
            : 'Ningún servicio coincide con la búsqueda.',
      );
    } else {
      contenido = ListView.builder(
        shrinkWrap: true,
        itemCount: servicios.length,
        itemBuilder: (context, i) {
          final servicio = servicios[i];
          final marcado = _seleccion.contains(servicio.id);
          return InkWell(
            onTap: () {
              HapticFeedback.selectionClick();
              setState(() {
                if (marcado) {
                  _seleccion.remove(servicio.id);
                } else {
                  _seleccion.add(servicio.id);
                }
              });
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppTheme.margen, vertical: 11),
              child: Row(
                children: [
                  AnimatedContainer(
                    duration: AppTheme.duracionCorta,
                    width: 22,
                    height: 22,
                    decoration: BoxDecoration(
                      color: marcado ? azul : Colors.transparent,
                      borderRadius: BorderRadius.circular(7),
                      border: Border.all(
                        color: marcado ? azul : AppColors.fondoBordeOf(context),
                        width: 1.5,
                      ),
                    ),
                    child: marcado
                        ? Icon(
                            Icons.check_rounded,
                            size: 15,
                            color: AppColors.isDark(context) ? AppColors.onPrimary : Colors.white,
                          )
                        : null,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          servicio.nombre,
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textoPrincipalOf(context),
                          ),
                        ),
                        Text(
                          servicio.categoriaFormateada,
                          style: TextStyle(fontSize: 12, color: AppColors.textoSecundarioOf(context)),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    servicio.precioFormateado,
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: azul),
                  ),
                ],
              ),
            ),
          );
        },
      );
    }

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.85),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TituloHoja(
              titulo: 'Servicios del catálogo',
              subtitulo: _seleccion.isEmpty
                  ? 'Toca para marcar los que se cotizan'
                  : '${_seleccion.length} seleccionado${_seleccion.length == 1 ? '' : 's'}',
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(AppTheme.margen, 0, AppTheme.margen, 8),
              child: TextField(
                onChanged: (valor) => setState(() => _consulta = valor),
                decoration: const InputDecoration(
                  hintText: 'Buscar servicio',
                  prefixIcon: Icon(Icons.search_rounded, size: 21),
                  isDense: true,
                ),
              ),
            ),
            Flexible(child: contenido),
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
                        texto: 'Nuevo',
                        icono: Icons.add_rounded,
                        tipo: TipoBoton.contorno,
                        onPressed: () => Navigator.of(context).pop(
                          const _ResultadoSelector(crearNuevo: true),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 2,
                      child: BotonApp(
                        texto: _seleccion.isEmpty ? 'Listo' : 'Agregar (${_seleccion.length})',
                        icono: Icons.check_rounded,
                        onPressed: () => Navigator.of(context).pop(
                          _ResultadoSelector(seleccion: _seleccion),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════
//  Orden registrada
// ═══════════════════════════════════════════════════════════════════

class _DialogoExito extends StatelessWidget {
  final OrdenModel orden;
  final VoidCallback onVerOrden;
  final VoidCallback onIrALista;

  const _DialogoExito({
    required this.orden,
    required this.onVerOrden,
    required this.onIrALista,
  });

  Future<void> _intentar(BuildContext context, Future<void> Function() accion) async {
    try {
      await accion();
    } catch (e) {
      if (context.mounted) mostrarAviso(context, 'No se pudo completar: $e', esError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final telefono = orden.cliente?.telefono ?? '';
    final exito = AppColors.exitoOf(context);

    return Dialog(
      insetPadding: const EdgeInsets.all(24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(22, 28, 22, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: TweenAnimationBuilder<double>(
                  tween: Tween<double>(begin: 0.4, end: 1),
                  duration: const Duration(milliseconds: 520),
                  curve: Curves.easeOutBack,
                  builder: (context, escala, hijo) => Transform.scale(scale: escala, child: hijo),
                  child: Container(
                    width: 72,
                    height: 72,
                    decoration: BoxDecoration(
                      color: exito.withValues(alpha: 0.14),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(Icons.check_rounded, color: exito, size: 40),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Orden ${orden.codigoCorto} registrada',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textoPrincipalOf(context),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                '${orden.clienteNombreCompleto}\n${orden.descripcionEquipo}',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, height: 1.4, color: AppColors.textoSecundarioOf(context)),
              ),
              const SizedBox(height: 22),
              BotonApp(
                texto: 'Imprimir ticket',
                icono: Icons.receipt_long_outlined,
                onPressed: () => _intentar(context, () => PdfInvoiceService.imprimirTicket(orden)),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: BotonApp(
                      texto: 'Stickers',
                      icono: Icons.qr_code_2_rounded,
                      tipo: TipoBoton.contorno,
                      alto: 46,
                      tamanoTexto: 14,
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => ImprimirScreen(orden: orden, pestanaInicial: 1),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: BotonApp(
                      texto: 'Compartir',
                      icono: Icons.share_outlined,
                      tipo: TipoBoton.contorno,
                      alto: 46,
                      tamanoTexto: 14,
                      onPressed: () =>
                          _intentar(context, () => PdfInvoiceService.compartirTicket(orden)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              BotonApp(
                texto: 'Avisar por WhatsApp',
                icono: Icons.chat_rounded,
                tipo: TipoBoton.whatsapp,
                alto: 46,
                tamanoTexto: 14,
                onPressed: telefono.isEmpty
                    ? null
                    : () => WhatsappService.abrirChat(
                          telefono: telefono,
                          mensaje: WhatsappService.generarMensajeRecibido(
                            nombreCliente: orden.cliente?.nombre ?? 'cliente',
                            equipo: orden.equipo?.nombreCompleto ?? 'equipo',
                            numeroOrden: orden.codigoCorto,
                          ),
                        ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextButton(onPressed: onVerOrden, child: const Text('Ver orden')),
                  ),
                  Expanded(
                    child: TextButton(onPressed: onIrALista, child: const Text('Ir a órdenes')),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
