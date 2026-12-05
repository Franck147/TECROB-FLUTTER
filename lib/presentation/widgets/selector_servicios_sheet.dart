import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/catalogo_equipos.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/status_helper.dart';
import '../providers/app_providers.dart';
import 'ui_kit.dart';

class ResultadoSelectorServicios {
  final Set<int> seleccion;
  final bool crearNuevo;

  const ResultadoSelectorServicios({
    this.seleccion = const {},
    this.crearNuevo = false,
  });
}

/// Hoja de selección múltiple de servicios del catálogo.
///
/// Cuando recibe [tipoEquipo], filtra inicialmente los servicios que aplican
/// a ese tipo de equipo y permite cambiar a "Todos" con un toque.
class SelectorServiciosSheet extends ConsumerStatefulWidget {
  final Set<int> seleccionInicial;
  final String? tipoEquipo;
  final bool permitirCrear;

  const SelectorServiciosSheet({
    super.key,
    required this.seleccionInicial,
    this.tipoEquipo,
    this.permitirCrear = true,
  });

  @override
  ConsumerState<SelectorServiciosSheet> createState() => _SelectorServiciosSheetState();
}

class _SelectorServiciosSheetState extends ConsumerState<SelectorServiciosSheet> {
  late final Set<int> _seleccion = {...widget.seleccionInicial};
  late bool _soloTipoEquipo = _tieneFiltroEquipo;
  String _consulta = '';

  bool get _tieneFiltroEquipo {
    final t = widget.tipoEquipo?.trim().toLowerCase() ?? '';
    return t.isNotEmpty && t != 'otro';
  }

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

  bool _aplicaATipo(String nombre, String? desc, String cat, String? tipoServicio) {
    if (!_tieneFiltroEquipo) return true;
    return CatalogoEquipos.servicioAplicaA(
      nombre: nombre,
      descripcion: desc,
      categoria: cat,
      tipoEquipoServicio: tipoServicio,
      tipoEquipo: widget.tipoEquipo!,
    );
  }

  @override
  Widget build(BuildContext context) {
    final estado = ref.watch(catalogoProvider);
    final todos = estado.todosLosServicios;
    final q = _consulta.trim().toLowerCase();

    final recomendados = _tieneFiltroEquipo
        ? todos
            .where((s) => _aplicaATipo(s.nombre, s.descripcion, s.categoria, s.tipoEquipo))
            .toList()
        : todos;

    final base = _soloTipoEquipo
        ? todos
            .where((s) =>
                _seleccion.contains(s.id) ||
                _aplicaATipo(s.nombre, s.descripcion, s.categoria, s.tipoEquipo))
            .toList()
        : todos;

    final servicios = base
        .where((s) =>
            q.isEmpty ||
            s.nombre.toLowerCase().contains(q) ||
            (s.descripcion?.toLowerCase().contains(q) ?? false))
        .toList();

    final azul = AppColors.primarioOf(context);
    final nombreTipo = _tieneFiltroEquipo
        ? StatusHelper.obtenerTipoEquipoTexto(widget.tipoEquipo)
        : null;

    Widget contenido;
    if (estado.isLoading && todos.isEmpty) {
      contenido = const Padding(
        padding: EdgeInsets.all(32),
        child: Center(child: CircularProgressIndicator()),
      );
    } else if (servicios.isEmpty) {
      contenido = EstadoVacio(
        icono: Icons.inventory_2_outlined,
        titulo: todos.isEmpty
            ? 'El catálogo está vacío'
            : _soloTipoEquipo && q.isEmpty
                ? 'Sin servicios específicos para $nombreTipo'
                : 'Sin resultados',
        mensaje: todos.isEmpty
            ? 'Crea el primer servicio con el botón "Nuevo".'
            : _soloTipoEquipo && q.isEmpty
                ? 'Puedes ver todo el catálogo o crear un servicio para $nombreTipo.'
                : 'Ningún servicio coincide con la búsqueda.',
        accion: (_soloTipoEquipo && todos.isNotEmpty)
            ? BotonApp(
                texto: 'Ver todos (${todos.length})',
                tipo: TipoBoton.tonal,
                alto: 42,
                onPressed: () => setState(() => _soloTipoEquipo = false),
              )
            : null,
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
                          servicio.tiposEquipo.isNotEmpty
                              ? '${servicio.categoriaFormateada} · '
                                  '${servicio.tiposEquipo.map(StatusHelper.obtenerTipoEquipoTexto).join(', ')}'
                              : servicio.categoriaFormateada,
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.textoSecundarioOf(context),
                          ),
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
            if (_tieneFiltroEquipo)
              Padding(
                padding: const EdgeInsets.fromLTRB(AppTheme.margen, 0, AppTheme.margen, 8),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ChipFiltro(
                      texto: 'Para $nombreTipo · ${recomendados.length}',
                      activo: _soloTipoEquipo,
                      onTap: () => setState(() => _soloTipoEquipo = true),
                    ),
                    ChipFiltro(
                      texto: 'Todos · ${todos.length}',
                      activo: !_soloTipoEquipo,
                      onTap: () => setState(() => _soloTipoEquipo = false),
                    ),
                  ],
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
                    if (widget.permitirCrear) ...[
                      Expanded(
                        child: BotonApp(
                          texto: 'Nuevo',
                          icono: Icons.add_rounded,
                          tipo: TipoBoton.contorno,
                          onPressed: () => Navigator.of(context).pop(
                            // Lo ya marcado viaja con el pedido para no perderlo.
                            ResultadoSelectorServicios(seleccion: {..._seleccion}, crearNuevo: true),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                    ],
                    Expanded(
                      flex: 2,
                      child: BotonApp(
                        texto: _seleccion.isEmpty ? 'Listo' : 'Agregar (${_seleccion.length})',
                        icono: Icons.check_rounded,
                        onPressed: () => Navigator.of(context).pop(
                          ResultadoSelectorServicios(seleccion: _seleccion),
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
