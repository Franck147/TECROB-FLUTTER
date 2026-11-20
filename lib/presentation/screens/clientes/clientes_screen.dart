import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/services/whatsapp_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/responsive.dart';
import '../../../data/models/cliente_model.dart';
import '../../../data/models/orden_model.dart';
import '../../providers/app_providers.dart';
import '../../providers/clientes_provider.dart';
import '../../widgets/custom_text_field.dart';
import '../../widgets/orden_extras.dart';
import '../../widgets/status_badge.dart';
import '../../widgets/ui_kit.dart';
import '../ordenes/detalle_orden_screen.dart';

/// Directorio de clientes: búsqueda por nombre, celular o DNI, y la ficha de
/// cada uno con sus órdenes.
class ClientesScreen extends ConsumerStatefulWidget {
  const ClientesScreen({super.key});

  @override
  ConsumerState<ClientesScreen> createState() => _ClientesScreenState();
}

class _ClientesScreenState extends ConsumerState<ClientesScreen> {
  final _busqueda = TextEditingController();
  String _consulta = '';
  bool _soloFrecuentes = false;
  bool _fabExtendido = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final estado = ref.read(clientesProvider);
      if (!estado.cargado && ref.read(authProvider).tecnico != null) {
        ref.read(clientesProvider.notifier).cargar();
      }
    });
  }

  @override
  void dispose() {
    _busqueda.dispose();
    super.dispose();
  }

  Future<void> _recargar() => ref.read(clientesProvider.notifier).cargar();

  List<ClienteModel> _filtrar(List<ClienteModel> clientes) {
    final q = _consulta.trim().toLowerCase();
    if (q.isEmpty) return clientes;
    return clientes.where((c) {
      return c.nombreCompleto.toLowerCase().contains(q) ||
          (c.telefono ?? '').contains(q) ||
          (c.dni ?? '').contains(q);
    }).toList();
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
    final estado = ref.watch(clientesProvider);
    final ordenes = ref.watch(ordenesProvider).todasLasOrdenes;
    final frecuentes = clientesFrecuentes(estado.clientes, ordenes);
    final visibles = _filtrar(_soloFrecuentes ? frecuentes : estado.clientes);
    final ordenesPorCliente = contarOrdenesPorCliente(ordenes);

    final activasPorCliente = <int, int>{};
    for (final o in ordenes) {
      final id = o.clienteId ?? o.cliente?.id;
      if (id == null || o.estaCerrada) continue;
      activasPorCliente[id] = (activasPorCliente[id] ?? 0) + 1;
    }

    return Scaffold(
      backgroundColor: AppColors.fondoPrincipalOf(context),
      floatingActionButton: FabExtendible(
        icono: Icons.person_add_alt_1_rounded,
        texto: 'Nuevo cliente',
        extendido: _fabExtendido,
        onPressed: () => FormularioClienteSheet.mostrar(context),
      ),
      body: SafeArea(
        bottom: false,
        child: NotificationListener<UserScrollNotification>(
          onNotification: _alDesplazar,
          child: RefreshIndicator(
            onRefresh: _recargar,
            color: AppColors.primarioOf(context),
            backgroundColor: AppColors.fondoTarjetaOf(context),
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverToBoxAdapter(
                  child: CabeceraPestana(
                    titulo: 'Clientes',
                    subtitulo: estado.cargado
                        ? '${estado.clientes.length} registrados'
                        : 'Cargando directorio...',
                  ),
                ),
                SliverToBoxAdapter(
                  // El buscador no se estira de lado a lado en un monitor.
                  child: AnchoMaximo(
                    ancho: 600,
                    alineacion: Alignment.topLeft,
                    child: Padding(
                    padding: const EdgeInsets.fromLTRB(AppTheme.margen, 0, AppTheme.margen, 14),
                    child: TextField(
                      controller: _busqueda,
                      textInputAction: TextInputAction.search,
                      onChanged: (valor) => setState(() => _consulta = valor),
                      decoration: InputDecoration(
                        hintText: 'Buscar por nombre, celular o DNI',
                        prefixIcon: const Icon(Icons.search_rounded, size: 21),
                        fillColor: AppColors.fondoTarjetaOf(context),
                        suffixIcon: _consulta.isEmpty
                            ? null
                            : IconButton(
                                tooltip: 'Borrar',
                                icon: const Icon(Icons.clear_rounded, size: 18),
                                onPressed: () {
                                  _busqueda.clear();
                                  setState(() => _consulta = '');
                                },
                              ),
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
                        ChipFiltro(
                          texto: 'Todos · ${estado.clientes.length}',
                          activo: !_soloFrecuentes,
                          onTap: () => setState(() => _soloFrecuentes = false),
                        ),
                        ChipFiltro(
                          texto: 'Más frecuentes · ${frecuentes.length}',
                          activo: _soloFrecuentes,
                          onTap: () => setState(() => _soloFrecuentes = true),
                        ),
                      ],
                    ),
                  ),
                ),
                if (estado.isLoading && estado.clientes.isEmpty)
                  const SliverToBoxAdapter(child: AnchoMaximo(child: ListaEsqueleto(cantidad: 5)))
                else if (visibles.isEmpty)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: EstadoVacio(
                      icono: _consulta.isNotEmpty
                          ? Icons.search_off_rounded
                          : _soloFrecuentes
                              ? Icons.repeat_rounded
                              : Icons.people_alt_outlined,
                      titulo: estado.errorMessage != null && estado.clientes.isEmpty
                          ? 'No se pudo cargar el directorio'
                          : _consulta.isNotEmpty
                              ? 'Sin resultados'
                              : _soloFrecuentes
                                  ? 'Aún no hay clientes frecuentes'
                                  : 'Aún no hay clientes',
                      mensaje: estado.errorMessage != null && estado.clientes.isEmpty
                          ? 'Desliza hacia abajo para reintentar.'
                          : _consulta.isNotEmpty
                              ? 'Ningún cliente coincide con "$_consulta".'
                              : _soloFrecuentes
                                  ? 'Aquí aparecen los clientes con 2 o más órdenes.'
                                  : 'Se agregan solos al registrar una orden, o con "Nuevo cliente".',
                    ),
                  )
                else
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(AppTheme.margen, 0, AppTheme.margen, 110),
                    // En pantallas anchas los clientes van en rejilla.
                    sliver: SliverLayoutBuilder(
                      builder: (context, restricciones) {
                        final columnas = Responsive.columnas(restricciones.crossAxisExtent);
                        return SliverList.separated(
                          itemCount: FilaTarjetas.filas(visibles.length, columnas),
                          separatorBuilder: (_, __) => const SizedBox(height: 10),
                          itemBuilder: (context, fila) {
                            final tramo = FilaTarjetas.tramo(visibles, fila, columnas);
                            return EntradaAnimada(
                              key: ValueKey('fila-cliente-${tramo.first.id}-$columnas'),
                              indice: fila < 8 ? fila : 0,
                              child: FilaTarjetas(
                                columnas: columnas,
                                espacio: 10,
                                children: [
                                  for (final cliente in tramo)
                                    _TarjetaCliente(
                                      cliente: cliente,
                                      activas: activasPorCliente[cliente.id] ?? 0,
                                      totalOrdenes: _soloFrecuentes
                                          ? ordenesPorCliente[cliente.id] ?? 0
                                          : null,
                                      onTap: () => FichaClienteSheet.mostrar(context, cliente),
                                    ),
                                ],
                              ),
                            );
                          },
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TarjetaCliente extends StatelessWidget {
  final ClienteModel cliente;
  final int activas;

  /// Cuántas órdenes ha traído; sólo se muestra en "Más frecuentes".
  final int? totalOrdenes;
  final VoidCallback onTap;

  const _TarjetaCliente({
    required this.cliente,
    required this.activas,
    this.totalOrdenes,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final detalle = [
      if (totalOrdenes != null) '$totalOrdenes órdenes',
      if ((cliente.telefono ?? '').isNotEmpty) cliente.telefono!,
      if ((cliente.dni ?? '').isNotEmpty) 'DNI ${cliente.dni}',
    ].join(' · ');

    return TarjetaApp(
      padding: const EdgeInsets.all(14),
      onTap: onTap,
      child: Row(
        children: [
          AvatarIniciales(
            nombre: cliente.nombreCompleto,
            fondo: AppColors.primarioContenedorOf(context),
            colorTexto: AppColors.primarioOf(context),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  cliente.nombreCompleto,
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
                  detalle.isEmpty ? 'Sin datos de contacto' : detalle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 13, color: AppColors.textoSecundarioOf(context)),
                ),
              ],
            ),
          ),
          if (activas > 0) ...[
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.primarioContenedorOf(context),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                activas == 1 ? '1 activa' : '$activas activas',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.primarioOf(context),
                ),
              ),
            ),
          ],
          const SizedBox(width: 4),
          Icon(Icons.chevron_right_rounded, color: AppColors.textoMutedOf(context)),
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════
//  Ficha del cliente
// ═══════════════════════════════════════════════════════════════════

/// Datos de contacto, accesos a WhatsApp y llamada, y las órdenes del
/// cliente, de la más reciente a la más antigua.
class FichaClienteSheet extends ConsumerWidget {
  final ClienteModel cliente;

  const FichaClienteSheet({super.key, required this.cliente});

  static Future<void> mostrar(BuildContext context, ClienteModel cliente) {
    return mostrarHoja<void>(context, builder: (_) => FichaClienteSheet(cliente: cliente));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // La ficha refleja una edición hecha desde ella misma.
    final actual = ref.watch(clientesProvider).clientes.firstWhere(
          (c) => c.id == cliente.id,
          orElse: () => cliente,
        );
    final ordenes = ref
        .watch(ordenesProvider)
        .todasLasOrdenes
        .where((o) => (o.clienteId ?? o.cliente?.id) == actual.id)
        .toList();
    final telefono = actual.telefono ?? '';

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.85),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(AppTheme.margen, 0, AppTheme.margen, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                AvatarIniciales(nombre: actual.nombreCompleto, tamano: 56),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        actual.nombreCompleto,
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textoPrincipalOf(context),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        [
                          if (telefono.isNotEmpty) telefono,
                          if ((actual.dni ?? '').isNotEmpty) 'DNI ${actual.dni}',
                          if ((actual.email ?? '').isNotEmpty) actual.email!,
                        ].join(' · '),
                        style: TextStyle(fontSize: 13, color: AppColors.textoSecundarioOf(context)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: BotonApp(
                    texto: 'WhatsApp',
                    icono: Icons.chat_rounded,
                    tipo: TipoBoton.whatsapp,
                    alto: 44,
                    tamanoTexto: 13,
                    onPressed: telefono.isEmpty
                        ? null
                        : () => WhatsappService.abrirChat(telefono: telefono),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: BotonApp(
                    texto: 'Llamar',
                    icono: Icons.phone_rounded,
                    tipo: TipoBoton.contorno,
                    alto: 44,
                    tamanoTexto: 13,
                    onPressed: telefono.isEmpty
                        ? null
                        : () => WhatsappService.realizarLlamada(telefono),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: BotonApp(
                    texto: 'Editar',
                    icono: Icons.edit_outlined,
                    tipo: TipoBoton.tonal,
                    alto: 44,
                    tamanoTexto: 13,
                    onPressed: () => FormularioClienteSheet.mostrar(context, cliente: actual),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 22),
            Text(
              ordenes.isEmpty ? 'Órdenes' : 'Órdenes (${ordenes.length})',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: AppColors.textoPrincipalOf(context),
              ),
            ),
            const SizedBox(height: 10),
            if (ordenes.isEmpty)
              Text(
                'Este cliente todavía no tiene órdenes registradas.',
                style: TextStyle(fontSize: 13, color: AppColors.textoSecundarioOf(context)),
              )
            else
              for (final orden in ordenes)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: _FilaOrdenCliente(
                    orden: orden,
                    onTap: () {
                      final navegador = Navigator.of(context);
                      navegador.pop();
                      navegador.push(
                        MaterialPageRoute<void>(
                          builder: (_) => DetalleOrdenScreen(ordenId: orden.id),
                        ),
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

class _FilaOrdenCliente extends StatelessWidget {
  final OrdenModel orden;
  final VoidCallback onTap;

  const _FilaOrdenCliente({required this.orden, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return TarjetaApp(
      padding: const EdgeInsets.all(12),
      onTap: onTap,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  orden.codigoCorto,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.primarioOf(context),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  orden.descripcionEquipo,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textoPrincipalOf(context),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          StatusBadge(estado: orden.estado),
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════
//  Alta y edición de clientes
// ═══════════════════════════════════════════════════════════════════

class FormularioClienteSheet extends ConsumerStatefulWidget {
  /// Con un cliente se edita; sin él se crea uno nuevo.
  final ClienteModel? cliente;

  const FormularioClienteSheet({super.key, this.cliente});

  static Future<void> mostrar(BuildContext context, {ClienteModel? cliente}) {
    return mostrarHoja<void>(
      context,
      builder: (_) => FormularioClienteSheet(cliente: cliente),
    );
  }

  @override
  ConsumerState<FormularioClienteSheet> createState() => _FormularioClienteSheetState();
}

class _FormularioClienteSheetState extends ConsumerState<FormularioClienteSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nombre;
  late final TextEditingController _apellido;
  late final TextEditingController _dni;
  late final TextEditingController _telefono;
  late final TextEditingController _email;
  bool _guardando = false;

  bool get _esEdicion => widget.cliente != null;

  @override
  void initState() {
    super.initState();
    final c = widget.cliente;
    _nombre = TextEditingController(text: c?.nombre ?? '');
    _apellido = TextEditingController(text: c?.apellido ?? '');
    _dni = TextEditingController(text: c?.dni ?? '');
    _telefono = TextEditingController(text: c?.telefono ?? '');
    _email = TextEditingController(text: c?.email ?? '');
  }

  @override
  void dispose() {
    _nombre.dispose();
    _apellido.dispose();
    _dni.dispose();
    _telefono.dispose();
    _email.dispose();
    super.dispose();
  }

  String? _texto(TextEditingController c) {
    final t = c.text.trim();
    return t.isEmpty ? null : t;
  }

  Future<void> _guardar() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _guardando = true);

    final datos = <String, dynamic>{
      'nombre': _nombre.text.trim(),
      'apellido': _texto(_apellido),
      'dni': _texto(_dni),
      'telefono': _texto(_telefono),
      'email': _texto(_email),
    };

    final notifier = ref.read(clientesProvider.notifier);
    final bool ok;
    if (_esEdicion) {
      ok = await notifier.actualizar(widget.cliente!, datos);
    } else {
      datos.removeWhere((_, valor) => valor == null);
      ok = await notifier.crear(datos) != null;
    }

    if (!mounted) return;
    setState(() => _guardando = false);

    if (ok) {
      Navigator.of(context).pop();
      mostrarAviso(
        context,
        _esEdicion ? 'Cliente actualizado' : 'Cliente registrado',
        esExito: true,
      );
    } else {
      mostrarAviso(
        context,
        ref.read(clientesProvider).errorMessage ?? 'No se pudo guardar el cliente',
        esError: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.9),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TituloHoja(
              titulo: _esEdicion ? 'Editar cliente' : 'Nuevo cliente',
              subtitulo: 'El celular se usa para los avisos por WhatsApp',
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: AppTheme.margen),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      CustomTextField(
                        controller: _nombre,
                        label: 'Nombres *',
                        hint: 'Ej. Juan Carlos',
                        prefixIcon: Icons.person_outline_rounded,
                        textCapitalization: TextCapitalization.words,
                        validator: (v) =>
                            (v == null || v.trim().isEmpty) ? 'Ingresa el nombre' : null,
                      ),
                      const SizedBox(height: 14),
                      CustomTextField(
                        controller: _apellido,
                        label: 'Apellidos',
                        hint: 'Ej. Pérez Quispe',
                        prefixIcon: Icons.person_outline_rounded,
                        textCapitalization: TextCapitalization.words,
                      ),
                      const SizedBox(height: 14),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: CustomTextField(
                              controller: _telefono,
                              label: 'Celular *',
                              hint: '987654321',
                              keyboardType: TextInputType.phone,
                              prefixIcon: Icons.phone_android_rounded,
                              validator: (v) {
                                final digitos = (v ?? '').replaceAll(RegExp(r'\D'), '');
                                if (digitos.isEmpty) return 'Ingresa el celular';
                                if (digitos.length < 6) return 'Número incompleto';
                                return null;
                              },
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: CustomTextField(
                              controller: _dni,
                              label: 'DNI',
                              hint: '8 dígitos',
                              keyboardType: TextInputType.number,
                              prefixIcon: Icons.badge_outlined,
                              validator: (v) {
                                final t = (v ?? '').trim();
                                if (t.isEmpty) return null;
                                if (!RegExp(r'^\d{8}$').hasMatch(t)) return 'Deben ser 8 dígitos';
                                return null;
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      CustomTextField(
                        controller: _email,
                        label: 'Correo electrónico',
                        hint: 'cliente@gmail.com',
                        keyboardType: TextInputType.emailAddress,
                        prefixIcon: Icons.mail_outline_rounded,
                        validator: (v) {
                          final t = (v ?? '').trim();
                          if (t.isEmpty) return null;
                          final valido = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(t);
                          return valido ? null : 'Revisa el formato del correo';
                        },
                      ),
                      const SizedBox(height: 20),
                    ],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(AppTheme.margen, 0, AppTheme.margen, 16),
              child: SafeArea(
                top: false,
                child: BotonApp(
                  texto: _esEdicion ? 'Guardar cambios' : 'Registrar cliente',
                  icono: Icons.check_rounded,
                  cargando: _guardando,
                  onPressed: _guardar,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
