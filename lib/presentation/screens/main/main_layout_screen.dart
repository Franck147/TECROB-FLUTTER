import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../providers/app_providers.dart';
import '../../widgets/create_service_dialog.dart';
import '../../widgets/ui_kit.dart';
import '../clientes/clientes_screen.dart';
import '../dashboard/dashboard_screen.dart';
import '../mas/mas_screen.dart';
import '../nueva_orden/nueva_orden_screen.dart';
import '../ordenes/ordenes_screen.dart';

/// Esqueleto de la app: las cuatro pestañas del diseño (Inicio, Órdenes,
/// Clientes y Más), la barra inferior y el botón flotante de Inicio, que se
/// despliega en accesos rápidos sobre un velo oscuro.
class MainLayoutScreen extends ConsumerStatefulWidget {
  final int initialIndex;

  const MainLayoutScreen({super.key, this.initialIndex = 0});

  @override
  ConsumerState<MainLayoutScreen> createState() => _MainLayoutScreenState();
}

class _MainLayoutScreenState extends ConsumerState<MainLayoutScreen>
    with SingleTickerProviderStateMixin {
  static const double _altoBarra = 68;

  late int _currentIndex;
  late final AnimationController _dial;
  late final List<CurvedAnimation> _tramos;
  late final CurvedAnimation _giro;
  bool _dialAbierto = false;

  /// Cada incremento pide a la pestaña Órdenes que abra su buscador.
  final ValueNotifier<int> _solicitudBusqueda = ValueNotifier<int>(0);

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    _dial = AnimationController(vsync: this, duration: AppTheme.duracionLarga);
    _tramos = List<CurvedAnimation>.generate(4, _crearTramo);
    _giro = CurvedAnimation(parent: _dial, curve: Curves.easeOutBack);

    // El catálogo lo necesita el asistente de nueva orden, que ya no vive en
    // una pestaña; se carga aquí para que esté listo al abrirlo.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (ref.read(authProvider).tecnico != null) {
        ref.read(catalogoProvider.notifier).cargarServicios();
      }
    });
  }

  @override
  void dispose() {
    for (final tramo in _tramos) {
      tramo.dispose();
    }
    _giro.dispose();
    _dial.dispose();
    _solicitudBusqueda.dispose();
    super.dispose();
  }

  void navegarA(int index) {
    if (_dialAbierto) _cerrarDial();
    if (index == _currentIndex) return;
    HapticFeedback.selectionClick();
    setState(() => _currentIndex = index);
  }

  // ── Botón flotante desplegable ──

  void _alternarDial() {
    HapticFeedback.lightImpact();
    if (_dialAbierto) {
      _cerrarDial();
    } else {
      setState(() => _dialAbierto = true);
      _dial.forward();
    }
  }

  void _cerrarDial() {
    if (!_dialAbierto) return;
    setState(() => _dialAbierto = false);
    _dial.reverse();
  }

  // ── Acciones ──

  void _recargarDatos() {
    if (ref.read(authProvider).tecnico == null) return;
    ref.read(ordenesProvider.notifier).cargarOrdenes();
    ref.read(dashboardProvider.notifier).cargarDatos();
  }

  Future<void> _abrirNuevaOrden() async {
    _cerrarDial();
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (contextoRuta) => NuevaOrdenScreen(
          onOrderCreated: () {
            Navigator.of(contextoRuta).pop();
            navegarA(1);
          },
        ),
      ),
    );
    if (!mounted) return;
    _recargarDatos();
  }

  void _abrirBusqueda() {
    _cerrarDial();
    navegarA(1);
    _solicitudBusqueda.value++;
  }

  void _nuevoCliente() {
    _cerrarDial();
    FormularioClienteSheet.mostrar(context);
  }

  void _nuevoServicio() {
    _cerrarDial();
    showDialog<void>(
      context: context,
      builder: (ctx) => CreateServiceDialog(
        onSave: (datos) async {
          final ok = await ref.read(catalogoProvider.notifier).agregarServicio(datos);
          if (!mounted) return;
          if (ok) mostrarAviso(context, 'Servicio agregado al catálogo', esExito: true);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pantallas = [
      DashboardScreen(
        onNavigateToOrdenes: () => navegarA(1),
        onBuscar: _abrirBusqueda,
      ),
      OrdenesScreen(
        solicitudBusqueda: _solicitudBusqueda,
        onNuevaOrden: _abrirNuevaOrden,
      ),
      const ClientesScreen(),
      const MasScreen(),
    ];

    final inferior = _altoBarra + MediaQuery.paddingOf(context).bottom;

    return PopScope(
      canPop: !_dialAbierto && _currentIndex == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_dialAbierto) {
          _cerrarDial();
        } else if (_currentIndex != 0) {
          navegarA(0);
        }
      },
      child: Stack(
        children: [
          Scaffold(
            backgroundColor: AppColors.fondoPrincipalOf(context),
            body: IndexedStack(index: _currentIndex, children: pantallas),
            bottomNavigationBar: _BarraNavegacion(
              indice: _currentIndex,
              alto: _altoBarra,
              onTap: navegarA,
            ),
          ),

          // Velo que oscurece todo mientras el menú rápido está abierto.
          Positioned.fill(
            child: IgnorePointer(
              ignoring: !_dialAbierto,
              child: FadeTransition(
                opacity: _dial,
                child: GestureDetector(
                  onTap: _cerrarDial,
                  child: ColoredBox(color: AppColors.velo.withValues(alpha: 0.5)),
                ),
              ),
            ),
          ),

          // Acciones del menú rápido, escalonadas desde el botón hacia arriba.
          Positioned(
            right: AppTheme.margen + 6,
            bottom: inferior + 16 + 60 + 18,
            child: IgnorePointer(
              ignoring: !_dialAbierto,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  _AccionDial(
                    animacion: _tramos[3],
                    icono: Icons.design_services_outlined,
                    etiqueta: 'Nuevo servicio',
                    onTap: _nuevoServicio,
                  ),
                  _AccionDial(
                    animacion: _tramos[2],
                    icono: Icons.manage_search_rounded,
                    etiqueta: 'Buscar orden',
                    onTap: _abrirBusqueda,
                  ),
                  _AccionDial(
                    animacion: _tramos[1],
                    icono: Icons.person_add_alt_1_outlined,
                    etiqueta: 'Nuevo cliente',
                    onTap: _nuevoCliente,
                  ),
                  _AccionDial(
                    animacion: _tramos[0],
                    icono: Icons.note_add_outlined,
                    etiqueta: 'Nueva orden de servicio',
                    onTap: _abrirNuevaOrden,
                    ultima: true,
                  ),
                ],
              ),
            ),
          ),

          // Botón flotante de Inicio: el "+" gira y se vuelve una "×".
          Positioned(
            right: AppTheme.margen,
            bottom: inferior + 16,
            child: IgnorePointer(
              ignoring: _currentIndex != 0,
              child: AnimatedScale(
                scale: _currentIndex == 0 ? 1 : 0,
                duration: AppTheme.duracionMedia,
                curve: _currentIndex == 0 ? Curves.easeOutBack : Curves.easeIn,
                child: _BotonDial(abierto: _dialAbierto, giro: _giro, onTap: _alternarDial),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Tramo de la animación de cada acción: la más cercana al botón aparece
  /// primero y las siguientes unos 40 ms después cada una.
  CurvedAnimation _crearTramo(int posicion) {
    final inicio = (posicion * 0.12).clamp(0.0, 0.6);
    return CurvedAnimation(
      parent: _dial,
      curve: Interval(inicio, (inicio + 0.55).clamp(0.0, 1.0), curve: Curves.easeOutCubic),
      reverseCurve: Curves.easeIn,
    );
  }
}

/// Barra inferior del diseño: cuatro destinos con una píldora azul clara
/// detrás del ícono activo.
class _BarraNavegacion extends StatelessWidget {
  final int indice;
  final double alto;
  final ValueChanged<int> onTap;

  const _BarraNavegacion({
    required this.indice,
    required this.alto,
    required this.onTap,
  });

  static const List<_Destino> _destinos = [
    _Destino(Icons.home_outlined, Icons.home_rounded, 'Inicio'),
    _Destino(Icons.assignment_outlined, Icons.assignment_rounded, 'Órdenes'),
    _Destino(Icons.people_alt_outlined, Icons.people_alt_rounded, 'Clientes'),
    _Destino(Icons.grid_view_outlined, Icons.grid_view_rounded, 'Más'),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.fondoTarjetaOf(context),
        border: Border(top: BorderSide(color: AppColors.fondoBordeOf(context))),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: alto,
          child: Row(
            children: [
              for (var i = 0; i < _destinos.length; i++)
                Expanded(
                  child: _ItemNavegacion(
                    destino: _destinos[i],
                    activo: i == indice,
                    onTap: () => onTap(i),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Destino {
  final IconData icono;
  final IconData iconoActivo;
  final String etiqueta;

  const _Destino(this.icono, this.iconoActivo, this.etiqueta);
}

class _ItemNavegacion extends StatelessWidget {
  final _Destino destino;
  final bool activo;
  final VoidCallback onTap;

  const _ItemNavegacion({
    required this.destino,
    required this.activo,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final azul = AppColors.primarioOf(context);
    final gris = AppColors.textoSecundarioOf(context);

    return Semantics(
      selected: activo,
      button: true,
      label: destino.etiqueta,
      child: InkWell(
        onTap: onTap,
        splashColor: Colors.transparent,
        highlightColor: Colors.transparent,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedContainer(
              duration: AppTheme.duracionMedia,
              curve: AppTheme.curvaSalida,
              width: activo ? 64 : 48,
              height: 32,
              decoration: BoxDecoration(
                color: activo ? AppColors.primarioContenedorOf(context) : Colors.transparent,
                borderRadius: BorderRadius.circular(16),
              ),
              child: AnimatedSwitcher(
                duration: AppTheme.duracionCorta,
                child: Icon(
                  activo ? destino.iconoActivo : destino.icono,
                  key: ValueKey(activo),
                  size: 22,
                  color: activo ? azul : gris,
                ),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              destino.etiqueta,
              style: TextStyle(
                fontSize: 12,
                fontWeight: activo ? FontWeight.w600 : FontWeight.w500,
                color: activo ? azul : gris,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// El botón "+" de Inicio. Gira 45° al abrir el menú y se oscurece.
class _BotonDial extends StatelessWidget {
  final bool abierto;
  final Animation<double> giro;
  final VoidCallback onTap;

  const _BotonDial({
    required this.abierto,
    required this.giro,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final oscuro = AppColors.isDark(context);
    final fondo = abierto && !oscuro ? AppColors.primarioOscuro : AppColors.primarioOf(context);
    final colorIcono = oscuro ? AppColors.onPrimary : Colors.white;

    return Tooltip(
      message: abierto ? 'Cerrar' : 'Acciones rápidas',
      child: AnimatedContainer(
        duration: AppTheme.duracionMedia,
        width: 60,
        height: 60,
        decoration: BoxDecoration(
          color: fondo,
          borderRadius: BorderRadius.circular(AppTheme.radioFab),
          boxShadow: AppColors.sombraPrimaria(context),
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(AppTheme.radioFab),
            child: Center(
              child: RotationTransition(
                turns: Tween<double>(begin: 0, end: 0.125).animate(giro),
                child: Icon(Icons.add_rounded, color: colorIcono, size: 28),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Una acción del menú rápido: etiqueta blanca y botón cuadrado.
class _AccionDial extends StatelessWidget {
  final Animation<double> animacion;
  final IconData icono;
  final String etiqueta;
  final VoidCallback onTap;
  final bool ultima;

  const _AccionDial({
    required this.animacion,
    required this.icono,
    required this.etiqueta,
    required this.onTap,
    this.ultima = false,
  });

  @override
  Widget build(BuildContext context) {
    final tarjeta = AppColors.fondoTarjetaOf(context);
    final sombra = [
      BoxShadow(
        color: Colors.black.withValues(alpha: 0.12),
        blurRadius: 12,
        offset: const Offset(0, 4),
      ),
    ];

    return FadeTransition(
      opacity: animacion,
      child: SlideTransition(
        position: Tween<Offset>(begin: const Offset(0, 0.35), end: Offset.zero).animate(animacion),
        child: Padding(
          padding: EdgeInsets.only(bottom: ultima ? 0 : 14),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {
              HapticFeedback.selectionClick();
              onTap();
            },
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: tarjeta,
                    borderRadius: BorderRadius.circular(10),
                    boxShadow: sombra,
                  ),
                  child: Text(
                    etiqueta,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textoPrincipalOf(context),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: tarjeta,
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: sombra,
                  ),
                  child: Icon(icono, color: AppColors.primarioOf(context), size: 22),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
