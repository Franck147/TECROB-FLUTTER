import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/utils/responsive.dart';
import '../../providers/app_providers.dart';
import '../../widgets/orden_card.dart';
import '../../widgets/ui_kit.dart';
import '../ordenes/detalle_orden_screen.dart';
import 'resumen_tecnicos.dart';

/// Módulo del administrador: cada técnico con las órdenes a su nombre.
class TecnicosScreen extends ConsumerStatefulWidget {
  const TecnicosScreen({super.key});

  @override
  ConsumerState<TecnicosScreen> createState() => _TecnicosScreenState();
}

class _TecnicosScreenState extends ConsumerState<TecnicosScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(configuracionProvider.notifier).cargarTecnicos();
      if (ref.read(ordenesProvider).todasLasOrdenes.isEmpty) {
        ref.read(ordenesProvider.notifier).cargarOrdenes();
      }
    });
  }

  Future<void> _recargar() => Future.wait([
        ref.read(configuracionProvider.notifier).cargarTecnicos(),
        ref.read(ordenesProvider.notifier).cargarOrdenes(),
      ]);

  @override
  Widget build(BuildContext context) {
    final config = ref.watch(configuracionProvider);
    final ordenes = ref.watch(ordenesProvider).todasLasOrdenes;
    final resumen = resumirPorTecnico(config.tecnicos, ordenes);
    final cargando = config.isLoading && config.tecnicos.isEmpty;

    return Scaffold(
      backgroundColor: AppColors.fondoPrincipalOf(context),
      appBar: BarraApp(
        titulo: 'Técnicos',
        subtitulo: cargando ? 'Cargando equipo...' : '${resumen.length} en el equipo · ${ordenes.length} órdenes',
      ),
      body: RefreshIndicator(
        onRefresh: _recargar,
        color: AppColors.primarioOf(context),
        backgroundColor: AppColors.fondoTarjetaOf(context),
        child: cargando
            ? ListView(children: const [AnchoMaximo(child: ListaEsqueleto(cantidad: 4))])
            : resumen.isEmpty
                ? ListView(
                    children: [
                      SizedBox(
                        height: 420,
                        child: EstadoVacio(
                          icono: Icons.engineering_outlined,
                          titulo: config.errorMessage != null
                              ? 'No se pudo cargar el equipo'
                              : 'Aún no hay técnicos',
                          mensaje: config.errorMessage != null
                              ? 'Desliza hacia abajo para reintentar.'
                              : 'Se agregan desde Ajustes del taller.',
                        ),
                      ),
                    ],
                  )
                : LayoutBuilder(
                    builder: (context, restricciones) {
                      final columnas = Responsive.columnas(restricciones.maxWidth);
                      return ListView.separated(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(AppTheme.margen, 8, AppTheme.margen, 40),
                        itemCount: FilaTarjetas.filas(resumen.length, columnas),
                        separatorBuilder: (_, __) => const SizedBox(height: 10),
                        itemBuilder: (context, fila) {
                          final tramo = FilaTarjetas.tramo(resumen, fila, columnas);
                          return EntradaAnimada(
                            key: ValueKey('fila-tecnico-${tramo.first.tecnico.id}-$columnas'),
                            indice: fila < 8 ? fila : 0,
                            child: FilaTarjetas(
                              columnas: columnas,
                              espacio: 10,
                              children: [
                                for (final r in tramo)
                                  _TarjetaTecnico(
                                    resumen: r,
                                    onTap: () => Navigator.of(context).push(
                                      MaterialPageRoute<void>(
                                        builder: (_) => TecnicoOrdenesScreen(tecnicoId: r.tecnico.id),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          );
                        },
                      );
                    },
                  ),
      ),
    );
  }
}

class _TarjetaTecnico extends StatelessWidget {
  final ResumenTecnico resumen;
  final VoidCallback onTap;

  const _TarjetaTecnico({required this.resumen, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final t = resumen.tecnico;
    return TarjetaApp(
      padding: const EdgeInsets.all(14),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              AvatarIniciales(
                nombre: t.nombreCompleto,
                fondo: AppColors.primarioContenedorOf(context),
                colorTexto: AppColors.primarioOf(context),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      t.nombreCompleto,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textoPrincipalOf(context),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      [
                        t.esAdmin ? 'Administrador' : 'Técnico',
                        if (!t.activo) 'Inactivo',
                        '${resumen.ordenes.length} órdenes',
                      ].join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 13, color: AppColors.textoSecundarioOf(context)),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: AppColors.textoMutedOf(context)),
            ],
          ),
          const SizedBox(height: 12),
          _FilaCifras(resumen: resumen),
        ],
      ),
    );
  }
}

/// Activas, listas, entregadas y vencidas en una fila de cifras.
class _FilaCifras extends StatelessWidget {
  final ResumenTecnico resumen;

  const _FilaCifras({required this.resumen});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        _Cifra(valor: resumen.activas, etiqueta: 'Activas', color: AppColors.primarioOf(context)),
        _Cifra(valor: resumen.listas, etiqueta: 'Listas', color: AppColors.exitoOf(context)),
        _Cifra(valor: resumen.entregadas, etiqueta: 'Entregadas', color: AppColors.textoCuerpoOf(context)),
        _Cifra(
          valor: resumen.vencidas,
          etiqueta: 'Vencidas',
          color: resumen.vencidas > 0 ? AppColors.errorOf(context) : AppColors.textoMutedOf(context),
        ),
      ],
    );
  }
}

class _Cifra extends StatelessWidget {
  final int valor;
  final String etiqueta;
  final Color color;

  const _Cifra({required this.valor, required this.etiqueta, required this.color});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 3),
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: AppColors.fondoSuperficieOf(context),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          children: [
            Text(
              '$valor',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: color),
            ),
            const SizedBox(height: 1),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                etiqueta,
                maxLines: 1,
                style: TextStyle(fontSize: 11.5, color: AppColors.textoSecundarioOf(context)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════
//  Órdenes de un técnico
// ═══════════════════════════════════════════════════════════════════

class TecnicoOrdenesScreen extends ConsumerStatefulWidget {
  final int tecnicoId;

  const TecnicoOrdenesScreen({super.key, required this.tecnicoId});

  @override
  ConsumerState<TecnicoOrdenesScreen> createState() => _TecnicoOrdenesScreenState();
}

class _TecnicoOrdenesScreenState extends ConsumerState<TecnicoOrdenesScreen> {
  FiltroOrdenesTecnico _filtro = FiltroOrdenesTecnico.activas;

  static const Map<FiltroOrdenesTecnico, String> _etiquetas = {
    FiltroOrdenesTecnico.activas: 'Activas',
    FiltroOrdenesTecnico.listas: 'Listas',
    FiltroOrdenesTecnico.cerradas: 'Cerradas',
    FiltroOrdenesTecnico.todas: 'Todas',
  };

  Future<void> _abrirOrden(int ordenId) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => DetalleOrdenScreen(ordenId: ordenId)),
    );
    // Al volver, la orden pudo cambiar de estado o de técnico.
    if (mounted) await ref.read(ordenesProvider.notifier).cargarOrdenes();
  }

  @override
  Widget build(BuildContext context) {
    final config = ref.watch(configuracionProvider);
    final ordenes = ref.watch(ordenesProvider).todasLasOrdenes;
    final resumen = resumirPorTecnico(config.tecnicos, ordenes)
        .where((r) => r.tecnico.id == widget.tecnicoId)
        .firstOrNull;

    if (resumen == null) {
      return Scaffold(
        backgroundColor: AppColors.fondoPrincipalOf(context),
        appBar: const BarraApp(titulo: 'Técnico'),
        body: const EstadoVacio(
          icono: Icons.person_off_outlined,
          titulo: 'Técnico no encontrado',
        ),
      );
    }

    final visibles = resumen.filtrar(_filtro);

    return Scaffold(
      backgroundColor: AppColors.fondoPrincipalOf(context),
      appBar: BarraApp(
        titulo: resumen.tecnico.nombreCompleto,
        subtitulo: resumen.tecnico.email,
      ),
      body: RefreshIndicator(
        onRefresh: () => ref.read(ordenesProvider.notifier).cargarOrdenes(),
        color: AppColors.primarioOf(context),
        backgroundColor: AppColors.fondoTarjetaOf(context),
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(
              child: AnchoMaximo(
                ancho: 720,
                alineacion: Alignment.topLeft,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(AppTheme.margen, 8, AppTheme.margen, 14),
                  child: TarjetaApp(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _FilaCifras(resumen: resumen),
                        const SizedBox(height: 12),
                        FilaDato(etiqueta: 'Órdenes', valor: '${resumen.ordenes.length}'),
                        // Sin contar las canceladas.
                        FilaDato(
                          etiqueta: 'Facturado',
                          valor: CurrencyFormatter.format(resumen.facturado),
                          destacado: true,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(AppTheme.margen, 0, AppTheme.margen, 14),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final f in FiltroOrdenesTecnico.values)
                      ChipFiltro(
                        key: ValueKey('filtro-${f.name}'),
                        texto: '${_etiquetas[f]} · ${resumen.filtrar(f).length}',
                        activo: _filtro == f,
                        onTap: () => setState(() => _filtro = f),
                      ),
                  ],
                ),
              ),
            ),
            if (visibles.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: EstadoVacio(
                  icono: Icons.assignment_outlined,
                  titulo: 'Sin órdenes ${_etiquetas[_filtro]!.toLowerCase()}',
                  mensaje: 'Una orden se asigna a un técnico desde su menú, en "Asignar técnico".',
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(AppTheme.margen, 0, AppTheme.margen, 40),
                sliver: SliverLayoutBuilder(
                  builder: (context, restricciones) {
                    final columnas = Responsive.columnas(restricciones.crossAxisExtent);
                    return SliverList.separated(
                      itemCount: FilaTarjetas.filas(visibles.length, columnas),
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (context, fila) {
                        final tramo = FilaTarjetas.tramo(visibles, fila, columnas);
                        return FilaTarjetas(
                          columnas: columnas,
                          espacio: 10,
                          children: [
                            for (final orden in tramo)
                              OrdenCard(orden: orden, onTap: () => _abrirOrden(orden.id)),
                          ],
                        );
                      },
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}
