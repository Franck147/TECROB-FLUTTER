import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/services/whatsapp_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/utils/date_formatter.dart';
import '../../../core/utils/responsive.dart';
import '../../../core/utils/status_helper.dart';
import '../../../data/models/orden_model.dart';
import '../../providers/app_providers.dart';
import '../../widgets/escaner_codigo_screen.dart';
import '../../widgets/escanear_orden.dart';
import '../../widgets/listas_por_recoger_card.dart';
import '../../widgets/orden_card.dart';
import '../../widgets/ui_kit.dart';
import '../ordenes/detalle_orden_screen.dart';

/// Inicio, como en el diseño: saludo, buscador, cuatro indicadores y las
/// órdenes recientes. Debajo quedan los avisos que piden acción hoy.
class DashboardScreen extends ConsumerStatefulWidget {
  final VoidCallback? onNavigateToOrdenes;

  /// Abre el buscador de la pestaña Órdenes.
  final VoidCallback? onBuscar;

  const DashboardScreen({
    super.key,
    this.onNavigateToOrdenes,
    this.onBuscar,
  });

  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _cargarDatos();
    });
  }

  Future<void> _cargarDatos() async {
    final auth = ref.read(authProvider);
    if (auth.tecnico == null) return;
    await ref.read(dashboardProvider.notifier).cargarDatos();
  }

  Future<void> _refrescar() async {
    if (ref.read(authProvider).tecnico == null) return;
    await Future.wait([
      ref.read(dashboardProvider.notifier).cargarDatos(),
      ref.read(ordenesProvider.notifier).cargarOrdenes(),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authProvider);
    final estado = ref.watch(dashboardProvider);
    final ordenes = ref.watch(ordenesProvider);

    final nombre = auth.tecnico?.nombreCompleto ?? 'Técnico';
    final recientes = ordenes.todasLasOrdenes.take(4).toList();
    final cargandoRecientes = ordenes.isLoading && ordenes.todasLasOrdenes.isEmpty;
    final hayAvisos = estado.vencidasCount > 0 || estado.listasCount > 0;

    return Scaffold(
      backgroundColor: AppColors.fondoPrincipalOf(context),
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: _refrescar,
          color: AppColors.primarioOf(context),
          backgroundColor: AppColors.fondoTarjetaOf(context),
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(AppTheme.margen, 8, AppTheme.margen, 120),
            child: LayoutBuilder(
              builder: (context, restricciones) {
                // Con sitio de sobra, Inicio se parte en dos columnas: las
                // órdenes recientes a la izquierda y los resúmenes a la
                // derecha. En el celular todo va apilado.
                final dosColumnas = restricciones.maxWidth >= 940;

                final cabecera = <Widget>[
                  EntradaAnimada(
                    child: _Cabecera(
                      nombre: nombre,
                      conAvisos: hayAvisos,
                      onAvisos: () => _mostrarAvisos(estado),
                    ),
                  ),
                  const SizedBox(height: 18),
                  EntradaAnimada(
                    indice: 1,
                    child: AnchoMaximo(
                      ancho: 600,
                      alineacion: Alignment.topLeft,
                      child: _Buscador(
                        onTap: widget.onBuscar,
                        onEscanear: EscanerCodigoScreen.disponible ? _escanear : null,
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  EntradaAnimada(
                    indice: 2,
                    child: _Indicadores(
                      estado: estado,
                      onActivas: () => _verOrdenesPorEstado(null),
                      onListas: () => _verOrdenesPorEstado('listo'),
                      onSinDiagnostico: () => _verOrdenesPorEstado('pendiente'),
                    ),
                  ),
                  if (estado.vencidasCount > 0) ...[
                    const SizedBox(height: 14),
                    EntradaAnimada(
                      indice: 3,
                      child: BannerAviso(
                        tono: TonoBanner.peligro,
                        icono: Icons.warning_amber_rounded,
                        texto: _textoVencidas(estado),
                        accion: 'Ver',
                        onAccion: _verOrdenesVencidas,
                      ),
                    ),
                  ],
                ];

                final porRecoger = <Widget>[
                  if (estado.ordenesListasParaEntrega.isNotEmpty) ...[
                    const SizedBox(height: 24),
                    EncabezadoSeccion(
                      titulo: 'Listas por recoger',
                      accion: 'Ver todas',
                      onAccion: () => _verOrdenesPorEstado('listo'),
                    ),
                    const SizedBox(height: 12),
                    ListasPorRecogerCard(
                      ordenes: estado.ordenesListasParaEntrega,
                      onAvisar: _avisarPorWhatsapp,
                      onAbrirOrden: (orden) => _abrirOrden(orden),
                      maxVisibles: 3,
                    ),
                  ],
                ];

                final seccionRecientes = <Widget>[
                  const SizedBox(height: 24),
                  EncabezadoSeccion(
                    titulo: 'Órdenes recientes',
                    accion: 'Ver todas',
                    onAccion: () => _verOrdenesPorEstado(null),
                  ),
                  const SizedBox(height: 12),
                  if (cargandoRecientes)
                    const ListaEsqueleto(cantidad: 2, padding: EdgeInsets.zero)
                  else if (recientes.isEmpty)
                    const TarjetaApp(
                      child: EstadoVacio(
                        icono: Icons.assignment_outlined,
                        titulo: 'Aún no hay órdenes',
                        mensaje: 'Toca el botón + para registrar la primera.',
                      ),
                    )
                  else
                    LayoutBuilder(
                      builder: (context, caja) {
                        final columnas = Responsive.columnas(caja.maxWidth, maximo: 2);
                        final filas = FilaTarjetas.filas(recientes.length, columnas);
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (var fila = 0; fila < filas; fila++)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 12),
                                child: EntradaAnimada(
                                  key: ValueKey(
                                    'reciente-${recientes[fila * columnas].id}-$columnas',
                                  ),
                                  indice: fila + 3,
                                  child: FilaTarjetas(
                                    columnas: columnas,
                                    children: [
                                      for (final orden
                                          in FilaTarjetas.tramo(recientes, fila, columnas))
                                        OrdenCard(
                                          orden: orden,
                                          heroTag: 'inicio-orden-${orden.id}',
                                          onTap: () => _abrirOrden(
                                            orden,
                                            heroTag: 'inicio-orden-${orden.id}',
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                          ],
                        );
                      },
                    ),
                ];

                final resumen = <Widget>[
                  SizedBox(height: dosColumnas ? 24 : 12),
                  const EncabezadoSeccion(titulo: 'Resumen del taller'),
                  const SizedBox(height: 12),
                  _ResumenTaller(estado: estado),
                ];

                if (dosColumnas) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ...cabecera,
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            flex: 3,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: seccionRecientes,
                            ),
                          ),
                          const SizedBox(width: 24),
                          Expanded(
                            flex: 2,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [...porRecoger, ...resumen],
                            ),
                          ),
                        ],
                      ),
                    ],
                  );
                }

                return AnchoMaximo(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ...cabecera,
                      ...porRecoger,
                      ...seccionRecientes,
                      ...resumen,
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  String _textoVencidas(DashboardState estado) {
    final n = estado.vencidasCount;
    final dias = estado.diasMaximoRetraso;
    final cuantas = n == 1 ? '1 orden pasó su fecha' : '$n órdenes pasaron su fecha';
    return '$cuantas de entrega. La más antigua lleva $dias ${dias == 1 ? 'día' : 'días'}.';
  }

  // ── Avisos ──

  void _mostrarAvisos(DashboardState estado) {
    mostrarHoja<void>(
      context,
      builder: (ctx) {
        final opciones = <Widget>[
          if (estado.vencidasCount > 0)
            OpcionHoja(
              icono: Icons.warning_amber_rounded,
              color: AppColors.errorOf(ctx),
              titulo: estado.vencidasCount == 1
                  ? '1 orden pasada de fecha'
                  : '${estado.vencidasCount} órdenes pasadas de fecha',
              subtitulo:
                  'La más antigua lleva ${estado.diasMaximoRetraso} ${estado.diasMaximoRetraso == 1 ? 'día' : 'días'}',
              onTap: () {
                Navigator.of(ctx).pop();
                _verOrdenesVencidas();
              },
            ),
          if (estado.listasCount > 0)
            OpcionHoja(
              icono: Icons.check_circle_outline_rounded,
              color: AppColors.exitoOf(ctx),
              titulo: estado.listasCount == 1
                  ? '1 equipo listo por recoger'
                  : '${estado.listasCount} equipos listos por recoger',
              subtitulo: 'Avisa al cliente por WhatsApp',
              onTap: () {
                Navigator.of(ctx).pop();
                _verOrdenesPorEstado('listo');
              },
            ),
          if (estado.pendientesCount > 0)
            OpcionHoja(
              icono: Icons.hourglass_top_rounded,
              color: AppColors.avisoOf(ctx),
              titulo: estado.pendientesCount == 1
                  ? '1 orden sin diagnosticar'
                  : '${estado.pendientesCount} órdenes sin diagnosticar',
              subtitulo: 'Recibidas y aún sin revisar',
              onTap: () {
                Navigator.of(ctx).pop();
                _verOrdenesPorEstado('pendiente');
              },
            ),
        ];

        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const TituloHoja(titulo: 'Avisos del taller'),
              if (opciones.isEmpty)
                const EstadoVacio(
                  icono: Icons.notifications_none_rounded,
                  titulo: 'Todo en orden',
                  mensaje: 'No hay órdenes atrasadas ni equipos esperando al cliente.',
                )
              else
                ...opciones,
              const SizedBox(height: 12),
            ],
          ),
        );
      },
    );
  }

  // ── Navegación ──

  /// Abre el chat de WhatsApp con el aviso de que el equipo ya está listo.
  void _avisarPorWhatsapp(OrdenModel orden) {
    final telefono = orden.cliente?.telefono ?? '';
    if (telefono.isEmpty) {
      mostrarAviso(context, 'El cliente no tiene teléfono registrado', esError: true);
      return;
    }

    WhatsappService.abrirChat(
      telefono: telefono,
      mensaje: WhatsappService.generarMensajeOrdenLista(
        nombreCliente: orden.clienteNombreCompleto,
        equipo: orden.equipo?.nombreCompleto ?? 'Equipo',
        numeroOrden: orden.codigoVisual,
      ),
    );
  }

  /// Al volver del detalle se recargan las métricas, porque la orden pudo
  /// entregarse o cobrarse desde ahí.
  /// Lee el QR de un sticker o del ticket y abre esa orden.
  Future<void> _escanear() async {
    final orden = await escanearOrden(context, ref);
    if (orden != null && mounted) _abrirOrden(orden);
  }

  void _abrirOrden(OrdenModel orden, {String? heroTag}) {
    Navigator.of(context)
        .push(
          MaterialPageRoute<void>(
            builder: (_) => DetalleOrdenScreen(ordenId: orden.id, heroTag: heroTag),
          ),
        )
        .then((_) => _refrescar());
  }

  void _verOrdenesPorEstado(String? estado) {
    ref.read(ordenesProvider.notifier).setFiltroEstado(estado);
    widget.onNavigateToOrdenes?.call();
  }

  void _verOrdenesVencidas() {
    ref.read(ordenesProvider.notifier).setSoloVencidas();
    widget.onNavigateToOrdenes?.call();
  }
}

// ═══════════════════════════════════════════════════════════════════
//  Piezas de Inicio
// ═══════════════════════════════════════════════════════════════════

class _Cabecera extends StatelessWidget {
  final String nombre;
  final bool conAvisos;
  final VoidCallback onAvisos;

  const _Cabecera({
    required this.nombre,
    required this.conAvisos,
    required this.onAvisos,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        AvatarIniciales(nombre: nombre),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${DateFormatter.saludo()},',
                style: TextStyle(fontSize: 13, color: AppColors.textoSecundarioOf(context)),
              ),
              Text(
                nombre,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textoPrincipalOf(context),
                ),
              ),
            ],
          ),
        ),
        BotonIcono(
          icono: Icons.notifications_none_rounded,
          tooltip: 'Avisos',
          conPunto: conAvisos,
          onPressed: onAvisos,
        ),
      ],
    );
  }
}

/// Buscador de Inicio. No escribe aquí: abre el de la pestaña Órdenes, que
/// es donde están los resultados.
class _Buscador extends StatelessWidget {
  final VoidCallback? onTap;

  /// Abre la cámara para leer el QR de un sticker. Null donde no hay cámara.
  final VoidCallback? onEscanear;

  const _Buscador({this.onTap, this.onEscanear});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.fondoTarjetaOf(context),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: AppColors.fondoBordeOf(context)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
          child: Row(
            children: [
              Icon(Icons.search_rounded, size: 21, color: AppColors.textoSecundarioOf(context)),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Buscar orden, cliente o N° de serie',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 14, color: AppColors.textoMutedOf(context)),
                ),
              ),
              if (onEscanear != null) ...[
                Tooltip(
                  message: 'Escanear QR de un sticker',
                  child: InkWell(
                    key: const Key('escanear-orden-inicio'),
                    onTap: onEscanear,
                    borderRadius: BorderRadius.circular(10),
                    child: IconoCuadro(
                      icono: Icons.qr_code_scanner_rounded,
                      color: AppColors.primarioOf(context),
                      fondo: AppColors.primarioContenedorOf(context),
                      tamano: 34,
                      tamanoIcono: 18,
                      radio: 10,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
              ],
              IconoCuadro(
                icono: Icons.tune_rounded,
                color: AppColors.primarioOf(context),
                fondo: AppColors.primarioContenedorOf(context),
                tamano: 34,
                tamanoIcono: 18,
                radio: 10,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Los cuatro indicadores de la cuadrícula de Inicio.
class _Indicadores extends StatelessWidget {
  final DashboardState estado;
  final VoidCallback onActivas;
  final VoidCallback onListas;
  final VoidCallback onSinDiagnostico;

  const _Indicadores({
    required this.estado,
    required this.onActivas,
    required this.onListas,
    required this.onSinDiagnostico,
  });

  @override
  Widget build(BuildContext context) {
    final oscuro = AppColors.isDark(context);

    final activas = _Indicador(
      icono: Icons.assignment_outlined,
      color: AppColors.primarioOf(context),
      fondo: AppColors.primarioContenedorOf(context),
      valor: '${estado.activasCount}',
      etiqueta: 'Órdenes activas',
      onTap: onActivas,
    );
    final listas = _Indicador(
      icono: Icons.check_rounded,
      color: StatusHelper.obtenerColorTexto('listo', isDark: oscuro),
      fondo: StatusHelper.obtenerColorFondo('listo', isDark: oscuro),
      valor: '${estado.listasCount}',
      etiqueta: 'Listas para entregar',
      onTap: onListas,
    );
    final sinDiagnostico = _Indicador(
      icono: Icons.hourglass_top_rounded,
      color: oscuro ? AppColors.secondaryOscuro : AppColors.estadoPendienteTextoClaro,
      fondo: oscuro ? AppColors.secondaryContainer : AppColors.secondaryContainerClaro,
      valor: '${estado.pendientesCount}',
      etiqueta: 'Sin diagnosticar',
      onTap: onSinDiagnostico,
      colorIcono: oscuro ? AppColors.secondaryOscuro : const Color(0xFFB45309),
    );
    final cobrado = _Indicador(
      icono: Icons.attach_money_rounded,
      color: StatusHelper.obtenerColorTexto('en_progreso', isDark: oscuro),
      fondo: StatusHelper.obtenerColorFondo('en_progreso', isDark: oscuro),
      valor: CurrencyFormatter.format(estado.ingresosHoy),
      etiqueta: 'Cobrado hoy',
    );

    return LayoutBuilder(
      builder: (context, restricciones) {
        // En pantallas anchas los cuatro caben en una fila.
        if (restricciones.maxWidth >= 640) {
          return Row(
            children: [
              Expanded(child: activas),
              const SizedBox(width: 12),
              Expanded(child: listas),
              const SizedBox(width: 12),
              Expanded(child: sinDiagnostico),
              const SizedBox(width: 12),
              Expanded(child: cobrado),
            ],
          );
        }
        return Column(
          children: [
            Row(
              children: [
                Expanded(child: activas),
                const SizedBox(width: 12),
                Expanded(child: listas),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(child: sinDiagnostico),
                const SizedBox(width: 12),
                Expanded(child: cobrado),
              ],
            ),
          ],
        );
      },
    );
  }
}

class _Indicador extends StatelessWidget {
  final IconData icono;
  final Color color;
  final Color fondo;
  final Color? colorIcono;
  final String valor;
  final String etiqueta;
  final VoidCallback? onTap;

  const _Indicador({
    required this.icono,
    required this.color,
    required this.fondo,
    required this.valor,
    required this.etiqueta,
    this.colorIcono,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return TarjetaApp(
      padding: const EdgeInsets.all(14),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          IconoCuadro(
            icono: icono,
            color: colorIcono ?? color,
            fondo: fondo,
            tamano: 36,
            tamanoIcono: 18,
            radio: 10,
          ),
          const SizedBox(height: 10),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: TweenAnimationBuilder<double>(
              key: ValueKey(valor),
              tween: Tween<double>(begin: 0.6, end: 1),
              duration: AppTheme.duracionLarga,
              curve: Curves.easeOutBack,
              builder: (context, escala, hijo) => Transform.scale(
                scale: escala,
                alignment: Alignment.centerLeft,
                child: hijo,
              ),
              child: Text(
                valor,
                maxLines: 1,
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textoPrincipalOf(context),
                ),
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            etiqueta,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: AppColors.textoSecundarioOf(context),
            ),
          ),
        ],
      ),
    );
  }
}

/// La cola del taller en una barra proporcional por estado, y el reparto de
/// tipos de equipo atendidos.
class _ResumenTaller extends StatelessWidget {
  final DashboardState estado;

  const _ResumenTaller({required this.estado});

  @override
  Widget build(BuildContext context) {
    final oscuro = AppColors.isDark(context);
    const estadosActivos = [
      'pendiente',
      'diagnostico',
      'en_progreso',
      'laboratorio',
      'listo',
    ];
    final tramos = [
      for (final e in estadosActivos)
        (
          etiqueta: StatusHelper.obtenerTexto(e),
          cantidad: estado.distribucionEstados[e] ?? 0,
          color: StatusHelper.obtenerColorPunto(e, isDark: oscuro),
        ),
    ];
    final total = tramos.fold<int>(0, (suma, t) => suma + t.cantidad);
    final tipos = estado.distribucionTiposEquipo.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return TarjetaApp(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Cola del taller · ${estado.activasCount} activas',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: AppColors.textoPrincipalOf(context),
            ),
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: SizedBox(
              height: 12,
              child: total == 0
                  ? ColoredBox(color: AppColors.fondoSuperficieOf(context))
                  // Los tramos no tienen hijo: sin estirarlos medirían 0 de
                  // alto y la barra no se vería.
                  : Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final tramo in tramos)
                          if (tramo.cantidad > 0)
                            Expanded(
                              flex: tramo.cantidad,
                              child: ColoredBox(color: tramo.color),
                            ),
                      ],
                    ),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 16,
            runSpacing: 8,
            children: [
              for (final tramo in tramos)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(color: tramo.color, shape: BoxShape.circle),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '${tramo.etiqueta} ${tramo.cantidad}',
                      style: TextStyle(fontSize: 12, color: AppColors.textoSecundarioOf(context)),
                    ),
                  ],
                ),
            ],
          ),
          if (tipos.isNotEmpty) ...[
            const SizedBox(height: 16),
            Divider(height: 1, color: AppColors.bordeSuaveOf(context)),
            const SizedBox(height: 14),
            Text(
              'Equipos atendidos',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: AppColors.textoPrincipalOf(context),
              ),
            ),
            const SizedBox(height: 8),
            for (final tipo in tipos)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(
                  children: [
                    Icon(
                      StatusHelper.obtenerIconoEquipo(tipo.key),
                      size: 18,
                      color: AppColors.primarioOf(context),
                    ),
                    const SizedBox(width: 10),
                    SizedBox(
                      width: 96,
                      child: Text(
                        StatusHelper.obtenerTipoEquipoTexto(tipo.key),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 13, color: AppColors.textoCuerpoOf(context)),
                      ),
                    ),
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: estado.totalOrdenes > 0 ? tipo.value / estado.totalOrdenes : 0,
                          minHeight: 6,
                          backgroundColor: AppColors.fondoSuperficieOf(context),
                          color: AppColors.primarioOf(context),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    SizedBox(
                      width: 28,
                      child: Text(
                        '${tipo.value}',
                        textAlign: TextAlign.right,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textoPrincipalOf(context),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }
}
