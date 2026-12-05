import 'dart:async';

import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';
import '../../core/utils/status_helper.dart';
import '../../data/models/servicio_catalogo_model.dart';
import 'custom_text_field.dart';

class CreateServiceDialog extends StatefulWidget {
  final ServicioCatalogoModel? servicioExistente;
  final String? tipoEquipoInicial;

  /// Guarda el servicio. Devuelve true si se guardó: recién ahí se cierra el
  /// diálogo. Con false queda abierto para no perder lo escrito.
  final FutureOr<bool> Function(Map<String, dynamic> datos) onSave;

  const CreateServiceDialog({
    super.key,
    this.servicioExistente,
    this.tipoEquipoInicial,
    required this.onSave,
  });

  @override
  State<CreateServiceDialog> createState() => _CreateServiceDialogState();
}

class _CreateServiceDialogState extends State<CreateServiceDialog> {
  final _formKey = GlobalKey<FormState>();
  final _nombreController = TextEditingController();
  final _precioController = TextEditingController();
  final _descController = TextEditingController();
  String _categoriaSeleccionada = 'mantenimiento';

  /// Tipos marcados. Ninguno = el servicio vale para todos los equipos.
  final Set<String> _tiposEquipo = {};
  bool _guardando = false;

  static const List<String> _tiposDisponibles = ServicioCatalogoModel.tiposEquipoDisponibles;

  final List<Map<String, String>> _categorias = [
    {'id': 'mantenimiento', 'label': 'Mantenimiento'},
    {'id': 'reparacion', 'label': 'Reparación'},
    {'id': 'software', 'label': 'Software'},
    {'id': 'repuesto', 'label': 'Repuesto'},
    {'id': 'diagnostico', 'label': 'Diagnóstico'},
    {'id': 'otro', 'label': 'Otro'},
  ];

  @override
  void initState() {
    super.initState();
    final iniciales = widget.servicioExistente != null
        ? widget.servicioExistente!.tiposEquipo
        : ServicioCatalogoModel.separarTipos(widget.tipoEquipoInicial);
    _tiposEquipo.addAll(iniciales.where(_tiposDisponibles.contains));
    if (widget.servicioExistente != null) {
      final s = widget.servicioExistente!;
      _nombreController.text = s.nombre;
      _precioController.text = s.precioBase.toStringAsFixed(2);
      _descController.text = s.descripcion ?? '';
      _categoriaSeleccionada = s.categoria;
    }
  }

  @override
  void dispose() {
    _nombreController.dispose();
    _precioController.dispose();
    _descController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate() || _guardando) return;
    final nombre = _nombreController.text.trim();
    final precio = double.tryParse(_precioController.text.trim().replaceAll(',', '.')) ?? 0.0;
    final desc = _descController.text.trim().isNotEmpty ? _descController.text.trim() : null;

    final datos = <String, dynamic>{
      'nombre': nombre,
      'precio_base': precio,
      'categoria': _categoriaSeleccionada,
      'tipo_equipo': ServicioCatalogoModel.unirTipos(_tiposEquipo),
      'descripcion': desc,
    };

    setState(() => _guardando = true);
    var guardado = false;
    try {
      guardado = await widget.onSave(datos);
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
    if (guardado && mounted) Navigator.of(context).pop(true);
  }

  Widget _tiposDeEquipo(BuildContext context) {
    final gris = AppColors.textoSecundarioOf(context);
    final todos = _tiposEquipo.isEmpty;
    return Container(
      key: const Key('tipos-equipo-servicio'),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      decoration: BoxDecoration(
        color: AppColors.fondoCampoOf(context),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.fondoBordeOf(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.devices_other_rounded, size: 20, color: gris),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Aplica a los equipos',
                  style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: gris),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            todos
                ? 'Sin marcar: se ofrece para todos los equipos'
                : 'Sólo se ofrece en los equipos marcados',
            style: TextStyle(fontSize: 12, color: AppColors.textoMutedOf(context)),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilterChip(
                key: const Key('tipo-equipo-todos'),
                label: const Text('Todos'),
                selected: todos,
                showCheckmark: true,
                onSelected: (_) => setState(_tiposEquipo.clear),
              ),
              for (final tipo in _tiposDisponibles)
                FilterChip(
                  key: Key('tipo-equipo-$tipo'),
                  label: Text(StatusHelper.obtenerTipoEquipoTexto(tipo)),
                  selected: _tiposEquipo.contains(tipo),
                  showCheckmark: true,
                  onSelected: (marcado) => setState(() {
                    if (marcado) {
                      _tiposEquipo.add(tipo);
                    } else {
                      _tiposEquipo.remove(tipo);
                    }
                    // Marcar todos es lo mismo que "Todos".
                    if (_tiposEquipo.length == _tiposDisponibles.length) _tiposEquipo.clear();
                  }),
                ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final esEdicion = widget.servicioExistente != null;

    return AlertDialog(
      title: Text(
        esEdicion ? 'Editar Servicio' : 'Nuevo Servicio',
        style: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.bold,
          color: AppColors.textoPrincipalOf(context),
        ),
      ),
      content: SizedBox(
        // Ancho fijo: sin esto los chips de equipo estirarían el diálogo.
        width: 420,
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CustomTextField(
                  controller: _nombreController,
                  label: 'Nombre del servicio *',
                  hint: 'Ej. Formateo y Mantenimiento',
                  textCapitalization: TextCapitalization.sentences,
                  prefixIcon: Icons.handyman_outlined,
                  validator: (val) {
                    if (val == null || val.trim().isEmpty) {
                      return 'Ingresa el nombre del servicio';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                CustomTextField(
                  controller: _precioController,
                  label: 'Precio base (S/) *',
                  hint: '0.00',
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  prefixIcon: Icons.attach_money_rounded,
                  validator: (val) {
                    if (val == null || val.trim().isEmpty) {
                      return 'Ingresa el precio';
                    }
                    final n = double.tryParse(val.trim().replaceAll(',', '.'));
                    if (n == null || n < 0) {
                      return 'Precio inválido';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _categoriaSeleccionada,
                  dropdownColor: AppColors.fondoTarjetaOf(context),
                  decoration: const InputDecoration(
                    labelText: 'Categoría *',
                    prefixIcon: Icon(Icons.category_outlined, size: 20),
                  ),
                  items: _categorias.map((c) {
                    return DropdownMenuItem<String>(
                      value: c['id'],
                      child: Text(
                        c['label']!,
                        style: TextStyle(color: AppColors.textoPrincipalOf(context)),
                      ),
                    );
                  }).toList(),
                  onChanged: (val) {
                    if (val != null) {
                      setState(() {
                        _categoriaSeleccionada = val;
                      });
                    }
                  },
                ),
                const SizedBox(height: 12),
                _tiposDeEquipo(context),
                const SizedBox(height: 12),
                CustomTextField(
                  controller: _descController,
                  label: 'Descripción (opcional)',
                  hint: 'Detalles del servicio...',
                  prefixIcon: Icons.description_outlined,
                  maxLines: 2,
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _guardando ? null : () => Navigator.of(context).pop(),
          child: Text('Cancelar', style: TextStyle(color: AppColors.textoSecundarioOf(context))),
        ),
        ElevatedButton(
          onPressed: _guardando ? null : _submit,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primario,
            foregroundColor: Colors.white,
          ),
          child: _guardando
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                )
              : Text(esEdicion ? 'Guardar Cambios' : 'Agregar'),
        ),
      ],
    );
  }
}
