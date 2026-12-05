import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/models/servicio_catalogo_model.dart';
import '../../providers/app_providers.dart';
import '../../widgets/create_service_dialog.dart';
import '../../widgets/ui_kit.dart';

/// Catálogo de servicios y repuestos con sus precios base.
class CatalogoScreen extends ConsumerStatefulWidget {
  const CatalogoScreen({super.key});

  @override
  ConsumerState<CatalogoScreen> createState() => _CatalogoScreenState();
}

class _CatalogoScreenState extends ConsumerState<CatalogoScreen> {
  final _searchController = TextEditingController();
  bool _fabExtendido = true;

  static const List<List<String>> _categorias = [
    ['mantenimiento', 'Mantenimiento'],
    ['reparacion', 'Reparación'],
    ['software', 'Software'],
    ['repuesto', 'Repuesto'],
    ['diagnostico', 'Diagnóstico'],
    ['otro', 'Otro'],
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _cargarServicios();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _cargarServicios() async {
    if (ref.read(authProvider).tecnico != null) {
      await ref.read(catalogoProvider.notifier).cargarServicios();
    }
  }

  void _abrirDialogoServicio([ServicioCatalogoModel? servicio]) {
    showDialog<void>(
      context: context,
      builder: (ctx) => CreateServiceDialog(
        servicioExistente: servicio,
        onSave: (datos) async {
          final notifier = ref.read(catalogoProvider.notifier);
          final ok = servicio != null
              ? await notifier.actualizarServicio(servicio.id, datos)
              : await notifier.agregarServicio(datos) != null;
          if (!mounted) return ok;
          mostrarAviso(
            context,
            ok
                ? (servicio != null ? 'Servicio actualizado' : 'Servicio agregado')
                : (ref.read(catalogoProvider).errorMessage ?? 'No se pudo guardar'),
            esExito: ok,
            esError: !ok,
          );
          return ok;
        },
      ),
    );
  }

  Future<void> _confirmarEliminar(ServicioCatalogoModel serv) async {
    final confirmado = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Eliminar servicio'),
        content: Text('¿Seguro que quieres quitar "${serv.nombre}" del catálogo?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text('Cancelar', style: TextStyle(color: AppColors.textoSecundarioOf(ctx))),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: AppColors.errorOf(ctx)),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (confirmado != true) return;
    final ok = await ref.read(catalogoProvider.notifier).eliminarServicio(serv.id);
    if (!mounted) return;
    mostrarAviso(
      context,
      ok ? 'Servicio eliminado' : 'No se pudo eliminar: puede estar usado en órdenes',
      esExito: ok,
      esError: !ok,
    );
  }

  void _mostrarAcciones(ServicioCatalogoModel serv) {
    mostrarHoja<void>(
      context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TituloHoja(titulo: serv.nombre, subtitulo: '${serv.categoriaFormateada} · ${serv.precioFormateado}'),
            OpcionHoja(
              icono: Icons.edit_outlined,
              titulo: 'Editar servicio',
              subtitulo: 'Nombre, precio, categoría y descripción',
              onTap: () {
                Navigator.of(ctx).pop();
                _abrirDialogoServicio(serv);
              },
            ),
            OpcionHoja(
              icono: Icons.delete_outline_rounded,
              color: AppColors.errorOf(ctx),
              titulo: 'Eliminar del catálogo',
              onTap: () {
                Navigator.of(ctx).pop();
                _confirmarEliminar(serv);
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

  IconData _iconoCategoria(String categoria) {
    switch (categoria) {
      case 'mantenimiento':
        return Icons.cleaning_services_outlined;
      case 'reparacion':
        return Icons.build_outlined;
      case 'software':
        return Icons.terminal_rounded;
      case 'repuesto':
        return Icons.memory_rounded;
      case 'diagnostico':
        return Icons.fact_check_outlined;
      default:
        return Icons.handyman_outlined;
    }
  }

  @override
  Widget build(BuildContext context) {
    final estado = ref.watch(catalogoProvider);

    return Scaffold(
      backgroundColor: AppColors.fondoPrincipalOf(context),
      appBar: BarraApp(
        titulo: 'Catálogo de servicios',
        subtitulo: '${estado.todosLosServicios.length} servicios activos',
      ),
      floatingActionButton: FabExtendible(
        icono: Icons.add_rounded,
        texto: 'Nuevo servicio',
        extendido: _fabExtendido,
        onPressed: () => _abrirDialogoServicio(),
      ),
      body: AnchoMaximo(child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(AppTheme.margen, 4, AppTheme.margen, 12),
            child: TextField(
              controller: _searchController,
              onChanged: (val) {
                ref.read(catalogoProvider.notifier).setBusqueda(val);
                setState(() {});
              },
              decoration: InputDecoration(
                hintText: 'Buscar servicio o repuesto',
                prefixIcon: const Icon(Icons.search_rounded, size: 21),
                fillColor: AppColors.fondoTarjetaOf(context),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear_rounded, size: 18),
                        onPressed: () {
                          _searchController.clear();
                          ref.read(catalogoProvider.notifier).setBusqueda('');
                          setState(() {});
                        },
                      )
                    : null,
              ),
            ),
          ),
          SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: AppTheme.margen),
              children: [
                Center(
                  child: ChipFiltro(
                    texto: 'Todos',
                    activo: estado.categoriaFiltro == null,
                    onTap: () => ref.read(catalogoProvider.notifier).setCategoria(null),
                  ),
                ),
                for (final cat in _categorias) ...[
                  const SizedBox(width: 8),
                  Center(
                    child: ChipFiltro(
                      texto: cat[1],
                      activo: estado.categoriaFiltro == cat[0],
                      onTap: () => ref.read(catalogoProvider.notifier).setCategoria(cat[0]),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),
          Expanded(
            child: NotificationListener<UserScrollNotification>(
              onNotification: _alDesplazar,
              child: RefreshIndicator(
                onRefresh: _cargarServicios,
                color: AppColors.primarioOf(context),
                backgroundColor: AppColors.fondoTarjetaOf(context),
                child: estado.isLoading && estado.todosLosServicios.isEmpty
                    ? const ListaEsqueleto()
                    : estado.serviciosFiltrados.isEmpty
                        ? ListView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            children: const [
                              EstadoVacio(
                                icono: Icons.inventory_2_outlined,
                                titulo: 'Sin servicios',
                                mensaje: 'No hay servicios con ese filtro. Crea uno con "Nuevo servicio".',
                              ),
                            ],
                          )
                        : ListView.separated(
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: const EdgeInsets.fromLTRB(AppTheme.margen, 0, AppTheme.margen, 110),
                            itemCount: estado.serviciosFiltrados.length,
                            separatorBuilder: (_, __) => const SizedBox(height: 10),
                            itemBuilder: (context, index) {
                              final serv = estado.serviciosFiltrados[index];
                              return EntradaAnimada(
                                key: ValueKey('servicio-${serv.id}'),
                                indice: index < 8 ? index : 0,
                                child: TarjetaApp(
                                  padding: const EdgeInsets.all(14),
                                  onTap: () => _mostrarAcciones(serv),
                                  child: Row(
                                    children: [
                                      IconoCuadro(
                                        icono: _iconoCategoria(serv.categoria),
                                        color: AppColors.primarioOf(context),
                                        fondo: AppColors.primarioContenedorOf(context),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              serv.nombre,
                                              style: TextStyle(
                                                fontSize: 15,
                                                fontWeight: FontWeight.w600,
                                                color: AppColors.textoPrincipalOf(context),
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              (serv.descripcion ?? '').trim().isNotEmpty
                                                  ? '${serv.categoriaFormateada} · ${serv.descripcion!.trim()}'
                                                  : serv.categoriaFormateada,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontSize: 13,
                                                color: AppColors.textoSecundarioOf(context),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        serv.precioFormateado,
                                        style: TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.primarioOf(context),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
              ),
            ),
          ),
        ],
      )),
    );
  }
}
