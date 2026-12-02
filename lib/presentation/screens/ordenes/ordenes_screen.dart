import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/responsive.dart';
import '../../../core/utils/status_helper.dart';
import '../../../data/models/orden_model.dart';
import '../../providers/app_providers.dart';
import '../../widgets/escaner_codigo_screen.dart';
import '../../widgets/escanear_orden.dart';
import '../../widgets/orden_card.dart';
import '../../widgets/ui_kit.dart';
import 'detalle_orden_screen.dart';

/// Lista de órdenes, como en el diseño: cabecera grande, filtros por estado
/// en chips deslizables y un botón flotante que se contrae al bajar.
class OrdenesScreen extends ConsumerStatefulWidget {
  /// Cada cambio de valor abre el buscador y le da el foco.
  final ValueListenable<int>? solicitudBusqueda;

  /// Abre el asistente de nueva orden. Sin él no se muestra el botón.
  final VoidCallback? onNuevaOrden;

  const OrdenesScreen({super.key, this.solicitudBusqueda, this.onNuevaOrden});

  @override
  ConsumerState<OrdenesScreen> createState() => _OrdenesScreenState();
}

class _OrdenesScreenState extends ConsumerState<OrdenesScreen> {
  final _searchController = TextEditingController();
  final _focoBusqueda = FocusNode();
  bool _buscando = false;
  bool _fabExtendido = true;

  /// Filtros en el orden del recorrido de una orden.
  static const List<String?> _filtros = [
    null,
    'pendiente',
    'diagnostico',
    'en_progreso',
    'laboratorio',
    'listo',
    'entregado',
    'cancelado',
    'sin_reparacion',
  ];

  @override
  void initState() {
    super.initState();
    widget.solicitudBusqueda?.addListener(_abrirBusqueda);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _cargarOrdenes();
    });
  }

  @override
  void didUpdateWidget(covariant OrdenesScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.solicitudBusqueda != widget.solicitudBusqueda) {
      oldWidget.solicitudBusqueda?.removeListener(_abrirBusqueda);
      widget.solicitudBusqueda?.addListener(_abrirBusqueda);
    }
  }

  @override
  void dispose() {
    widget.solicitudBusqueda?.removeListener(_abrirBusqueda);
    _searchController.dispose();
    _focoBusqueda.dispose();
    super.dispose();
  }

  Future<void> _cargarOrdenes() async {
    final auth = ref.read(authProvider);
    if (auth.tecnico != null) {
      await ref.read(ordenesProvider.notifier).cargarOrdenes();
    }
  }

  void _abrirBusqueda() {
    if (!mounted) return;
    setState(() => _buscando = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focoBusqueda.requestFocus();
    });
  }

  void _cerrarBusqueda() {
    _searchController.clear();
    ref.read(ordenesProvider.notifier).setBusqueda('');
    _focoBusqueda.unfocus();
    setState(() => _buscando = false);
  }

  /// Lee el QR de un sticker o del ticket y abre esa orden.
  Future<void> _escanear() async {
    final orden = await escanearOrden(context, ref);
    if (orden != null && mounted) _abrirOrden(orden);
  }

  void _abrirOrden(OrdenModel orden) {
    final etiqueta = 'lista-orden-${orden.id}';
    Navigator.of(context)
        .push(
          MaterialPageRoute<void>(
            builder: (_) => DetalleOrdenScreen(ordenId: orden.id, heroTag: etiqueta),
          ),
        )
        .then((_) {
      _cargarOrdenes();
      if (ref.read(authProvider).tecnico != null) {
        ref.read(dashboardProvider.notifier).cargarDatos();
      }
    });
  }

  void _mostrarOpciones(OrdenesState estado) {
    mostrarHoja<void>(
      context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const TituloHoja(
              titulo: 'Filtrar órdenes',
              subtitulo: 'Los chips de estado siguen disponibles en la lista',
            ),
            OpcionHoja(
              icono: Icons.all_inbox_rounded,
              titulo: 'Todas las órdenes',
              subtitulo: 'Quita cualquier filtro aplicado',
              onTap: () {
                Navigator.of(ctx).pop();
                ref.read(ordenesProvider.notifier).setFiltroEstado(null);
              },
            ),
            OpcionHoja(
              icono: Icons.warning_amber_rounded,
              color: AppColors.errorOf(ctx),
              titulo: 'Sólo pasadas de fecha',
              subtitulo: 'Siguen en el taller y ya vencieron',
              onTap: () {
                Navigator.of(ctx).pop();
                ref.read(ordenesProvider.notifier).setSoloVencidas();
              },
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }

  bool _alDesplazar(UserScrollNotification aviso) {
    if (aviso.metrics.axis != Axis.vertical) return false;
    if (aviso.direction == ScrollDirection.reverse && _fabExtendido) {
      setState(() => _fabExtendido = false);
    } else if (aviso.direction == ScrollDirection.forward && !_fabExtendido) {
      setState(() => _fabExtendido = true);
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final estado = ref.watch(ordenesProvider);
    final todas = estado.todasLasOrdenes;
    final activas = todas.where((o) => !o.estaCerrada).length;

    final conteos = <String, int>{};
    for (final o in todas) {
      final est = o.estado.toLowerCase();
      conteos[est] = (conteos[est] ?? 0) + 1;
    }

    // Se muestran los estados que tienen órdenes y, siempre, el elegido.
    final filtrosVisibles = _filtros
        .where((f) => f == null || (conteos[f] ?? 0) > 0 || f == estado.filtroEstado)
        .toList();

    return Scaffold(
      backgroundColor: AppColors.fondoPrincipalOf(context),
      // En pantallas anchas "Nueva orden" ya está fijo en el menú lateral.
      floatingActionButton: widget.onNuevaOrden == null || Responsive.esAncho(context)
          ? null
          : FabExtendible(
              icono: Icons.add_rounded,
              texto: 'Nueva orden',
              extendido: _fabExtendido,
              onPressed: widget.onNuevaOrden!,
            ),
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            CabeceraPestana(
              titulo: 'Órdenes',
              subtitulo: '$activas activas · ${estado.listasCount} listas para entregar',
              acciones: [
                if (EscanerCodigoScreen.disponible)
                  BotonIcono(
                    key: const Key('escanear-orden'),
                    icono: Icons.qr_code_scanner_rounded,
                    tooltip: 'Escanear QR de un sticker',
                    onPressed: _escanear,
                  ),
                BotonIcono(
                  icono: _buscando ? Icons.close_rounded : Icons.search_rounded,
                  tooltip: _buscando ? 'Cerrar búsqueda' : 'Buscar',
                  onPressed: _buscando ? _cerrarBusqueda : _abrirBusqueda,
                ),
                BotonIcono(
                  icono: Icons.tune_rounded,
                  tooltip: 'Filtros',
                  conPunto: estado.soloVencidas,
                  onPressed: () => _mostrarOpciones(estado),
                ),
              ],
            ),
            AnimatedSize(
              duration: AppTheme.duracionMedia,
              curve: AppTheme.curvaSalida,
              alignment: Alignment.topCenter,
              child: _buscando
                  ? AnchoMaximo(
                      ancho: 600,
                      alineacion: Alignment.topLeft,
                      child: Padding(
                      padding: const EdgeInsets.fromLTRB(AppTheme.margen, 0, AppTheme.margen, 12),
                      child: TextField(
                        controller: _searchController,
                        focusNode: _focoBusqueda,
                        textInputAction: TextInputAction.search,
                        onChanged: (valor) {
                          ref.read(ordenesProvider.notifier).setBusqueda(valor);
                          setState(() {});
                        },
                        decoration: InputDecoration(
                          hintText: 'N° de orden, cliente, celular o serie',
                          prefixIcon: const Icon(Icons.search_rounded, size: 21),
                          suffixIcon: _searchController.text.isEmpty
                              ? null
                              : IconButton(
                                  tooltip: 'Borrar',
                                  icon: const Icon(Icons.clear_rounded, size: 18),
                                  onPressed: () {
                                    _searchController.clear();
                                    ref.read(ordenesProvider.notifier).setBusqueda('');
                                    setState(() {});
                                  },
                                ),
                        ),
                      ),
                      ),
                    )
                  : const SizedBox(width: double.infinity),
            ),
            SizedBox(
              height: 40,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: AppTheme.margen),
                itemCount: filtrosVisibles.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (context, i) {
                  final filtro = filtrosVisibles[i];
                  final cantidad = filtro == null ? todas.length : (conteos[filtro] ?? 0);
                  final etiqueta = filtro == null ? 'Todas' : StatusHelper.obtenerTexto(filtro);
                  final activo = !estado.soloVencidas && estado.filtroEstado == filtro;
                  return Center(
                    child: ChipFiltro(
                      texto: '$etiqueta · $cantidad',
                      activo: activo,
                      onTap: () => ref.read(ordenesProvider.notifier).setFiltroEstado(filtro),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 14),
            if (estado.soloVencidas)
              Padding(
                padding: const EdgeInsets.fromLTRB(AppTheme.margen, 0, AppTheme.margen, 12),
                child: BannerAviso(
                  tono: TonoBanner.peligro,
                  icono: Icons.warning_amber_rounded,
                  texto: 'Mostrando sólo órdenes pasadas de fecha',
                  accion: 'Quitar',
                  onAccion: () => ref.read(ordenesProvider.notifier).setFiltroEstado(null),
                ),
              ),
            Expanded(
              child: NotificationListener<UserScrollNotification>(
                onNotification: _alDesplazar,
                child: RefreshIndicator(
                  onRefresh: _cargarOrdenes,
                  color: AppColors.primarioOf(context),
                  backgroundColor: AppColors.fondoTarjetaOf(context),
                  child: LayoutBuilder(
                    builder: (context, restricciones) => _construirLista(
                      estado,
                      Responsive.columnas(restricciones.maxWidth - AppTheme.margen * 2),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// La lista en una columna en el celular y en rejilla de [columnas] en
  /// pantallas anchas.
  Widget _construirLista(OrdenesState estado, int columnas) {
    if (estado.isLoading && estado.todasLasOrdenes.isEmpty) {
      return const AnchoMaximo(child: ListaEsqueleto());
    }

    if (estado.ordenesFiltradas.isEmpty) {
      final hayFiltro = estado.busqueda.isNotEmpty ||
          estado.filtroEstado != null ||
          estado.soloVencidas;
      final String titulo;
      final String mensaje;
      if (estado.errorMessage != null && estado.todasLasOrdenes.isEmpty) {
        titulo = 'No se pudieron cargar las órdenes';
        mensaje = 'Revisa tu conexión y desliza hacia abajo para reintentar.';
      } else if (hayFiltro) {
        titulo = 'Sin resultados';
        mensaje = 'Ninguna orden coincide con la búsqueda o el filtro.';
      } else {
        titulo = 'Aún no hay órdenes';
        mensaje = 'Registra la primera con el botón "Nueva orden".';
      }

      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          EstadoVacio(
            icono: hayFiltro ? Icons.search_off_rounded : Icons.assignment_outlined,
            titulo: titulo,
            mensaje: mensaje,
          ),
        ],
      );
    }

    final lista = estado.ordenesFiltradas;
    return ListView.separated(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(AppTheme.margen, 0, AppTheme.margen, 110),
      itemCount: FilaTarjetas.filas(lista.length, columnas),
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (context, fila) {
        final tramo = FilaTarjetas.tramo(lista, fila, columnas);
        return EntradaAnimada(
          key: ValueKey('fila-orden-${tramo.first.id}-$columnas'),
          indice: fila < 8 ? fila : 0,
          child: FilaTarjetas(
            columnas: columnas,
            children: [
              for (final orden in tramo)
                OrdenCard(
                  orden: orden,
                  heroTag: 'lista-orden-${orden.id}',
                  onTap: () => _abrirOrden(orden),
                ),
            ],
          ),
        );
      },
    );
  }
}
