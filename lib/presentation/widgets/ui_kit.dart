import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/constants/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/responsive.dart';

// ── Adaptación al ancho ──

/// Centra a su hijo y le pone un ancho máximo, para que una pantalla pensada
/// para celular no se estire de lado a lado en un monitor.
class AnchoMaximo extends StatelessWidget {
  final Widget child;
  final double ancho;
  final AlignmentGeometry alineacion;

  const AnchoMaximo({
    super.key,
    required this.child,
    this.ancho = Responsive.anchoLectura,
    this.alineacion = Alignment.topCenter,
  });

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: alineacion,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: ancho),
        child: child,
      ),
    );
  }
}

/// Una fila de la rejilla de tarjetas: reparte [children] en [columnas]
/// huecos del mismo ancho y alto. Con una sola columna devuelve la tarjeta
/// tal cual, así el celular no paga el costo de medir alturas.
class FilaTarjetas extends StatelessWidget {
  final List<Widget> children;
  final int columnas;
  final double espacio;

  const FilaTarjetas({
    super.key,
    required this.children,
    required this.columnas,
    this.espacio = 12,
  });

  /// Los elementos de [lista] que caen en la fila [fila] de una rejilla de
  /// [columnas] columnas.
  static List<T> tramo<T>(List<T> lista, int fila, int columnas) {
    final desde = fila * columnas;
    return lista.sublist(desde, math.min(desde + columnas, lista.length));
  }

  /// Filas que ocupa una lista de [total] elementos.
  static int filas(int total, int columnas) => (total / columnas).ceil();

  @override
  Widget build(BuildContext context) {
    if (columnas <= 1) return children.first;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < columnas; i++) ...[
            if (i > 0) SizedBox(width: espacio),
            Expanded(child: i < children.length ? children[i] : const SizedBox.shrink()),
          ],
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════
//  Piezas del diseño de Figma, compartidas por todas las pantallas.
// ═══════════════════════════════════════════════════════════════════

/// Tarjeta blanca con borde suave y sombra ligera. Con [onTap] se vuelve
/// pulsable y muestra la onda de Material dentro de sus esquinas.
class TarjetaApp extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final double radio;
  final Color? color;
  final Color? colorBorde;

  const TarjetaApp({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
    this.radio = AppTheme.radioTarjeta,
    this.color,
    this.colorBorde,
  });

  @override
  Widget build(BuildContext context) {
    final borde = BorderRadius.circular(radio);
    return Container(
      decoration: BoxDecoration(
        color: color ?? AppColors.fondoTarjetaOf(context),
        borderRadius: borde,
        border: Border.all(color: colorBorde ?? AppColors.bordeSuaveOf(context)),
        boxShadow: AppColors.sombraTarjeta(context),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          borderRadius: borde,
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}

/// Ícono centrado en un cuadrado de esquinas redondeadas.
class IconoCuadro extends StatelessWidget {
  final IconData icono;
  final Color color;
  final Color fondo;
  final double tamano;
  final double tamanoIcono;
  final double radio;

  const IconoCuadro({
    super.key,
    required this.icono,
    required this.color,
    required this.fondo,
    this.tamano = 44,
    this.tamanoIcono = 22,
    this.radio = 12,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: tamano,
      height: tamano,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: fondo,
        borderRadius: BorderRadius.circular(radio),
      ),
      child: Icon(icono, color: color, size: tamanoIcono),
    );
  }
}

/// Círculo con las iniciales de una persona.
class AvatarIniciales extends StatelessWidget {
  final String nombre;
  final double tamano;
  final Color? fondo;
  final Color? colorTexto;

  const AvatarIniciales({
    super.key,
    required this.nombre,
    this.tamano = 44,
    this.fondo,
    this.colorTexto,
  });

  /// Primeras letras de las dos primeras palabras del nombre.
  static String iniciales(String nombre) {
    final partes = nombre
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .take(2)
        .map((p) => p[0].toUpperCase())
        .join();
    return partes.isEmpty ? '?' : partes;
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: tamano,
      height: tamano,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: fondo ?? AppColors.primarioOf(context),
        shape: BoxShape.circle,
      ),
      child: Text(
        iniciales(nombre),
        style: TextStyle(
          fontSize: tamano * 0.34,
          fontWeight: FontWeight.w700,
          color: colorTexto ?? Colors.white,
        ),
      ),
    );
  }
}

// ── Botones ──

enum TipoBoton { primario, contorno, tonal, whatsapp, peligro }

/// Botón de la app: 52 px de alto, esquinas de 14 y un leve encogimiento al
/// pulsarlo. El primario lleva la sombra azul del diseño.
class BotonApp extends StatefulWidget {
  final String texto;
  final IconData? icono;
  final VoidCallback? onPressed;
  final TipoBoton tipo;
  final double alto;
  final bool cargando;
  final double tamanoTexto;

  const BotonApp({
    super.key,
    required this.texto,
    required this.onPressed,
    this.icono,
    this.tipo = TipoBoton.primario,
    this.alto = AppTheme.altoBoton,
    this.cargando = false,
    this.tamanoTexto = 15,
  });

  @override
  State<BotonApp> createState() => _BotonAppState();
}

class _BotonAppState extends State<BotonApp> {
  bool _presionado = false;

  @override
  Widget build(BuildContext context) {
    final activo = widget.onPressed != null && !widget.cargando;
    final oscuro = AppColors.isDark(context);

    Color colorFondo = AppColors.primarioOf(context);
    Color colorTexto = oscuro ? AppColors.onPrimary : Colors.white;
    Color? colorBorde;
    List<BoxShadow>? sombra;

    if (widget.tipo == TipoBoton.primario) {
      sombra = activo ? AppColors.sombraPrimaria(context, intensidad: 0.8) : null;
    } else if (widget.tipo == TipoBoton.contorno) {
      colorFondo = AppColors.fondoTarjetaOf(context);
      colorTexto = AppColors.textoPrincipalOf(context);
      colorBorde = AppColors.fondoBordeOf(context);
    } else if (widget.tipo == TipoBoton.tonal) {
      colorFondo = AppColors.primarioContenedorOf(context);
      colorTexto = AppColors.primarioOf(context);
    } else if (widget.tipo == TipoBoton.whatsapp) {
      colorFondo = AppColors.verdeWhatsapp;
      colorTexto = Colors.white;
    } else {
      colorFondo = AppColors.errorOf(context).withValues(alpha: oscuro ? 0.18 : 0.1);
      colorTexto = AppColors.errorOf(context);
    }

    final compacto = widget.alto < 48;
    final radio = BorderRadius.circular(AppTheme.radioBoton);

    final Widget contenido = widget.cargando
        ? SizedBox(
            key: const ValueKey('cargando'),
            width: 20,
            height: 20,
            child: CircularProgressIndicator(strokeWidth: 2.2, color: colorTexto),
          )
        : Row(
            key: const ValueKey('contenido'),
            mainAxisSize: MainAxisSize.min,
            children: [
              if (widget.icono != null) ...[
                Icon(widget.icono, size: compacto ? 18 : 20, color: colorTexto),
                SizedBox(width: compacto ? 6 : 8),
              ],
              Flexible(
                child: Text(
                  widget.texto,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: colorTexto,
                    fontSize: widget.tamanoTexto,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          );

    return AnimatedScale(
      scale: _presionado ? 0.97 : 1,
      duration: const Duration(milliseconds: 120),
      child: AnimatedOpacity(
        opacity: activo || widget.cargando ? 1 : 0.5,
        duration: AppTheme.duracionCorta,
        child: Container(
          height: widget.alto,
          decoration: BoxDecoration(borderRadius: radio, boxShadow: sombra),
          child: Material(
            color: colorFondo,
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(
              borderRadius: radio,
              side: colorBorde == null ? BorderSide.none : BorderSide(color: colorBorde),
            ),
            child: InkWell(
              onTap: activo
                  ? () {
                      HapticFeedback.selectionClick();
                      widget.onPressed!();
                    }
                  : null,
              onHighlightChanged: (valor) {
                if (mounted) setState(() => _presionado = valor);
              },
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: compacto ? 10 : 20),
                child: Center(
                  child: AnimatedSwitcher(
                    duration: AppTheme.duracionCorta,
                    child: contenido,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Botón cuadrado de 44 px con borde, el de "volver" y las acciones de las
/// cabeceras. [conPunto] dibuja el aviso rojo de la campana.
class BotonIcono extends StatelessWidget {
  final IconData icono;
  final VoidCallback? onPressed;
  final String? tooltip;
  final double tamano;
  final Color? color;
  final Color? fondo;
  final bool conBorde;
  final bool conPunto;

  const BotonIcono({
    super.key,
    required this.icono,
    required this.onPressed,
    this.tooltip,
    this.tamano = 44,
    this.color,
    this.fondo,
    this.conBorde = true,
    this.conPunto = false,
  });

  @override
  Widget build(BuildContext context) {
    Widget boton = Material(
      color: fondo ?? AppColors.fondoTarjetaOf(context),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: conBorde
            ? BorderSide(color: AppColors.fondoBordeOf(context))
            : BorderSide.none,
      ),
      child: InkWell(
        onTap: onPressed,
        child: SizedBox(
          width: tamano,
          height: tamano,
          child: Icon(
            icono,
            size: tamano * 0.46,
            color: color ?? AppColors.textoPrincipalOf(context),
          ),
        ),
      ),
    );

    if (conPunto) {
      boton = Stack(
        clipBehavior: Clip.none,
        children: [
          boton,
          Positioned(
            top: tamano * 0.2,
            right: tamano * 0.2,
            child: Container(
              width: 9,
              height: 9,
              decoration: BoxDecoration(
                color: AppColors.peligro,
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.fondoTarjetaOf(context), width: 2),
              ),
            ),
          ),
        ],
      );
    }

    if (tooltip == null) return boton;
    return Tooltip(message: tooltip!, child: boton);
  }
}

/// Botón flotante que se contrae a sólo el ícono cuando [extendido] es false.
class FabExtendible extends StatelessWidget {
  final IconData icono;
  final String texto;
  final bool extendido;
  final VoidCallback onPressed;

  const FabExtendible({
    super.key,
    required this.icono,
    required this.texto,
    required this.onPressed,
    this.extendido = true,
  });

  @override
  Widget build(BuildContext context) {
    final colorTexto = AppColors.isDark(context) ? AppColors.onPrimary : Colors.white;
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppTheme.radioFab),
        boxShadow: AppColors.sombraPrimaria(context),
      ),
      child: Material(
        color: AppColors.primarioOf(context),
        borderRadius: BorderRadius.circular(AppTheme.radioFab),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () {
            HapticFeedback.lightImpact();
            onPressed();
          },
          child: SizedBox(
            height: 56,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icono, color: colorTexto, size: 24),
                  AnimatedSize(
                    duration: AppTheme.duracionMedia,
                    curve: AppTheme.curvaSalida,
                    child: extendido
                        ? Padding(
                            padding: const EdgeInsets.only(left: 10, right: 4),
                            child: Text(
                              texto,
                              maxLines: 1,
                              style: TextStyle(
                                color: colorTexto,
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          )
                        : const SizedBox.shrink(),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ── Cabeceras ──

/// Barra superior del diseño: botón de volver cuadrado, título con subtítulo
/// y acciones a la derecha.
class BarraApp extends StatelessWidget implements PreferredSizeWidget {
  final String titulo;
  final String? subtitulo;
  final List<Widget> acciones;
  final bool mostrarAtras;
  final VoidCallback? onAtras;
  final Color? fondo;

  const BarraApp({
    super.key,
    required this.titulo,
    this.subtitulo,
    this.acciones = const [],
    this.mostrarAtras = true,
    this.onAtras,
    this.fondo,
  });

  @override
  Size get preferredSize => const Size.fromHeight(64);

  @override
  Widget build(BuildContext context) {
    final puedeVolver =
        mostrarAtras && (onAtras != null || Navigator.of(context).canPop());

    return Material(
      color: fondo ?? AppColors.fondoPrincipalOf(context),
      child: SafeArea(
        bottom: false,
        child: SizedBox(
          height: 64,
          child: Padding(
            padding: EdgeInsets.fromLTRB(puedeVolver ? 12 : AppTheme.margen, 6, 12, 6),
            child: Row(
              children: [
                if (puedeVolver) ...[
                  BotonIcono(
                    icono: Icons.arrow_back_rounded,
                    tooltip: 'Volver',
                    onPressed: onAtras ?? () => Navigator.of(context).maybePop(),
                  ),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        titulo,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textoPrincipalOf(context),
                        ),
                      ),
                      if (subtitulo != null && subtitulo!.isNotEmpty)
                        Text(
                          subtitulo!,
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
                ),
                for (final accion in acciones) ...[
                  const SizedBox(width: 8),
                  accion,
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Cabecera grande de las pestañas principales ("Órdenes", "Clientes"...).
class CabeceraPestana extends StatelessWidget {
  final String titulo;
  final String? subtitulo;
  final List<Widget> acciones;

  const CabeceraPestana({
    super.key,
    required this.titulo,
    this.subtitulo,
    this.acciones = const [],
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppTheme.margen, 8, AppTheme.margen, 14),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  titulo,
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w700,
                    height: 1.15,
                    color: AppColors.textoPrincipalOf(context),
                  ),
                ),
                if (subtitulo != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitulo!,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: AppColors.textoSecundarioOf(context),
                    ),
                  ),
                ],
              ],
            ),
          ),
          for (final accion in acciones) ...[
            const SizedBox(width: 10),
            accion,
          ],
        ],
      ),
    );
  }
}

/// Título de un bloque con un enlace opcional a la derecha ("Ver todas").
class EncabezadoSeccion extends StatelessWidget {
  final String titulo;
  final String? accion;
  final VoidCallback? onAccion;

  const EncabezadoSeccion({
    super.key,
    required this.titulo,
    this.accion,
    this.onAccion,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            titulo,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: AppColors.textoPrincipalOf(context),
            ),
          ),
        ),
        if (accion != null)
          InkWell(
            onTap: onAccion,
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
              child: Text(
                accion!,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.primarioOf(context),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Etiqueta en negrita que encabeza un grupo de campos de formulario.
class TituloCampo extends StatelessWidget {
  final String texto;
  final Widget? trailing;

  const TituloCampo(this.texto, {super.key, this.trailing});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Expanded(
            child: Text(
              texto,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: AppColors.textoPrincipalOf(context),
              ),
            ),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

// ── Chips ──

/// Chip de filtro de las listas: el activo va en negro, como en el diseño.
class ChipFiltro extends StatelessWidget {
  final String texto;
  final bool activo;
  final VoidCallback onTap;

  const ChipFiltro({
    super.key,
    required this.texto,
    required this.activo,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final fondo = activo ? AppColors.chipActivoOf(context) : AppColors.fondoTarjetaOf(context);
    return AnimatedContainer(
      duration: AppTheme.duracionCorta,
      curve: Curves.easeOut,
      decoration: BoxDecoration(
        color: fondo,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: activo ? AppColors.chipActivoOf(context) : AppColors.fondoBordeOf(context),
        ),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(999),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            child: Text(
              texto,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: activo
                    ? AppColors.sobreChipActivoOf(context)
                    : AppColors.textoCuerpoOf(context),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Opción seleccionable en forma de píldora, con check cuando está marcada.
class ChipOpcion extends StatelessWidget {
  final String texto;
  final bool seleccionado;
  final VoidCallback onTap;
  final IconData? icono;

  const ChipOpcion({
    super.key,
    required this.texto,
    required this.seleccionado,
    required this.onTap,
    this.icono,
  });

  @override
  Widget build(BuildContext context) {
    final azul = AppColors.primarioOf(context);
    return AnimatedContainer(
      duration: AppTheme.duracionCorta,
      curve: Curves.easeOut,
      decoration: BoxDecoration(
        color: seleccionado
            ? AppColors.primarioContenedorOf(context)
            : AppColors.fondoTarjetaOf(context),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: seleccionado ? azul : AppColors.fondoBordeOf(context)),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: () {
            HapticFeedback.selectionClick();
            onTap();
          },
          borderRadius: BorderRadius.circular(999),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (seleccionado)
                  Icon(Icons.check_rounded, size: 15, color: azul)
                else if (icono != null)
                  Icon(icono, size: 15, color: AppColors.textoSecundarioOf(context)),
                if (seleccionado || icono != null) const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    texto,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: seleccionado ? FontWeight.w600 : FontWeight.w500,
                      color: seleccionado ? azul : AppColors.textoCuerpoOf(context),
                    ),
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

/// Selector de dos o tres opciones con una pastilla blanca que se desliza.
class SelectorSegmentado extends StatelessWidget {
  final List<String> opciones;
  final int seleccionado;
  final ValueChanged<int> onCambio;

  const SelectorSegmentado({
    super.key,
    required this.opciones,
    required this.seleccionado,
    required this.onCambio,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.fondoSuperficieOf(context),
        borderRadius: BorderRadius.circular(14),
      ),
      child: LayoutBuilder(
        builder: (context, restricciones) {
          final ancho = restricciones.maxWidth / opciones.length;
          return Stack(
            children: [
              AnimatedPositioned(
                duration: AppTheme.duracionMedia,
                curve: AppTheme.curvaSalida,
                left: ancho * seleccionado,
                top: 0,
                bottom: 0,
                width: ancho,
                child: Container(
                  decoration: BoxDecoration(
                    color: AppColors.fondoTarjetaOf(context),
                    borderRadius: BorderRadius.circular(10),
                    boxShadow: AppColors.sombraTarjeta(context),
                  ),
                ),
              ),
              Row(
                children: [
                  for (var i = 0; i < opciones.length; i++)
                    Expanded(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () {
                          if (i == seleccionado) return;
                          HapticFeedback.selectionClick();
                          onCambio(i);
                        },
                        child: SizedBox(
                          height: 40,
                          child: Center(
                            child: Text(
                              opciones[i],
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight:
                                    i == seleccionado ? FontWeight.w600 : FontWeight.w500,
                                color: i == seleccionado
                                    ? AppColors.textoPrincipalOf(context)
                                    : AppColors.textoSecundarioOf(context),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

// ── Avisos y filas ──

enum TonoBanner { info, exito, alerta, peligro }

/// Aviso con ícono en recuadro, como el de "Cada accesorio marcado imprime
/// un sticker" del diseño.
class BannerAviso extends StatelessWidget {
  final String texto;
  final IconData icono;
  final TonoBanner tono;
  final String? accion;
  final VoidCallback? onAccion;

  const BannerAviso({
    super.key,
    required this.texto,
    this.icono = Icons.info_outline_rounded,
    this.tono = TonoBanner.info,
    this.accion,
    this.onAccion,
  });

  @override
  Widget build(BuildContext context) {
    final oscuro = AppColors.isDark(context);
    Color color;
    switch (tono) {
      case TonoBanner.info:
        color = AppColors.primarioOf(context);
      case TonoBanner.exito:
        color = AppColors.exitoOf(context);
      case TonoBanner.alerta:
        color = AppColors.avisoOf(context);
      case TonoBanner.peligro:
        color = AppColors.errorOf(context);
    }
    final fondo = tono == TonoBanner.info
        ? AppColors.primarioContenedorOf(context)
        : color.withValues(alpha: oscuro ? 0.16 : 0.1);
    final colorTexto = tono == TonoBanner.info
        ? AppColors.primarioSobreContenedorOf(context)
        : (oscuro ? color : Color.lerp(color, Colors.black, 0.35)!);

    return Material(
      color: fondo,
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onAccion,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              IconoCuadro(
                icono: icono,
                color: color,
                fondo: AppColors.fondoTarjetaOf(context),
                tamano: 36,
                tamanoIcono: 18,
                radio: 10,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  texto,
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.4,
                    fontWeight: FontWeight.w500,
                    color: colorTexto,
                  ),
                ),
              ),
              if (accion != null) ...[
                const SizedBox(width: 8),
                Text(
                  accion!,
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: color),
                ),
                Icon(Icons.chevron_right_rounded, size: 18, color: color),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Fila de etiqueta a la izquierda y valor a la derecha.
class FilaDato extends StatelessWidget {
  final String etiqueta;
  final String valor;
  final bool destacado;
  final Color? colorValor;
  final double? tamanoValor;

  const FilaDato({
    super.key,
    required this.etiqueta,
    required this.valor,
    this.destacado = false,
    this.colorValor,
    this.tamanoValor,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Text(
            etiqueta,
            style: TextStyle(
              fontSize: 14,
              fontWeight: destacado ? FontWeight.w600 : FontWeight.w400,
              color: destacado
                  ? AppColors.textoPrincipalOf(context)
                  : AppColors.textoCuerpoOf(context),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Text(
              valor,
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: tamanoValor ?? 14,
                fontWeight: destacado ? FontWeight.w700 : FontWeight.w600,
                color: colorValor ?? AppColors.textoPrincipalOf(context),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Separador de guiones, el de los tickets.
class LineaPunteada extends StatelessWidget {
  final Color? color;

  const LineaPunteada({super.key, this.color});

  @override
  Widget build(BuildContext context) {
    final tono = color ?? AppColors.fondoBordeOf(context);
    return LayoutBuilder(
      builder: (context, restricciones) {
        final cantidad = math.max(1, (restricciones.maxWidth / 7).floor());
        return SizedBox(
          height: 1,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: List<Widget>.generate(
              cantidad,
              (_) => SizedBox(width: 4, height: 1, child: ColoredBox(color: tono)),
            ),
          ),
        );
      },
    );
  }
}

/// Barra fija inferior con borde superior, para los botones de acción.
class BarraAccionInferior extends StatelessWidget {
  final Widget child;

  /// Ancho máximo de los botones; la barra en sí cruza toda la pantalla.
  final double anchoMaximo;

  const BarraAccionInferior({
    super.key,
    required this.child,
    this.anchoMaximo = Responsive.anchoLectura,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.fondoTarjetaOf(context),
        border: Border(top: BorderSide(color: AppColors.fondoBordeOf(context))),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(AppTheme.margen, 12, AppTheme.margen, 12),
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: anchoMaximo),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}

// ── Hojas inferiores ──

/// Título y subtítulo de una hoja inferior.
class TituloHoja extends StatelessWidget {
  final String titulo;
  final String? subtitulo;

  const TituloHoja({super.key, required this.titulo, this.subtitulo});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppTheme.margen, 0, AppTheme.margen, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            titulo,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: AppColors.textoPrincipalOf(context),
            ),
          ),
          if (subtitulo != null) ...[
            const SizedBox(height: 3),
            Text(
              subtitulo!,
              style: TextStyle(fontSize: 13, color: AppColors.textoSecundarioOf(context)),
            ),
          ],
        ],
      ),
    );
  }
}

/// Opción de una hoja inferior: ícono en recuadro, texto y flecha.
class OpcionHoja extends StatelessWidget {
  final IconData icono;
  final String titulo;
  final String? subtitulo;
  final VoidCallback onTap;
  final Color? color;
  final Color? fondoIcono;

  const OpcionHoja({
    super.key,
    required this.icono,
    required this.titulo,
    required this.onTap,
    this.subtitulo,
    this.color,
    this.fondoIcono,
  });

  @override
  Widget build(BuildContext context) {
    final tono = color ?? AppColors.primarioOf(context);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppTheme.margen, vertical: 10),
        child: Row(
          children: [
            IconoCuadro(
              icono: icono,
              color: tono,
              fondo: fondoIcono ?? tono.withValues(alpha: AppColors.isDark(context) ? 0.18 : 0.1),
              tamano: 42,
              tamanoIcono: 20,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    titulo,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textoPrincipalOf(context),
                    ),
                  ),
                  if (subtitulo != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        subtitulo!,
                        style: TextStyle(
                          fontSize: 12.5,
                          color: AppColors.textoSecundarioOf(context),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: AppColors.textoMutedOf(context)),
          ],
        ),
      ),
    );
  }
}

/// Abre una hoja inferior con el estilo de la app. En pantallas anchas
/// (navegador, tablet) la misma hoja se muestra como diálogo centrado: una
/// hoja pegada abajo y estirada a todo el ancho se ve rota en un monitor.
Future<T?> mostrarHoja<T>(BuildContext context, {required WidgetBuilder builder}) {
  if (Responsive.esAncho(context)) {
    return showDialog<T>(
      context: context,
      builder: (ctx) => Dialog(
        clipBehavior: Clip.antiAlias,
        insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: SizedBox(
            width: double.infinity,
            child: Padding(
              padding: const EdgeInsets.only(top: 22),
              child: builder(ctx),
            ),
          ),
        ),
      ),
    );
  }
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: builder,
  );
}

/// Aviso flotante breve.
void mostrarAviso(
  BuildContext context,
  String mensaje, {
  bool esError = false,
  bool esExito = false,
  String? accion,
  VoidCallback? onAccion,
}) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;

  IconData? icono;
  if (esError) icono = Icons.error_outline_rounded;
  if (esExito) icono = Icons.check_circle_rounded;

  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        backgroundColor: esError ? AppColors.errorOf(context) : null,
        duration: Duration(seconds: accion == null ? 3 : 5),
        action: accion == null
            ? null
            : SnackBarAction(
                label: accion,
                textColor: esError ? Colors.white : null,
                onPressed: onAccion ?? () {},
              ),
        content: Row(
          children: [
            if (icono != null) ...[
              Icon(
                icono,
                size: 20,
                color: esExito ? AppColors.tertiaryOscuro : Colors.white,
              ),
              const SizedBox(width: 10),
            ],
            Expanded(child: Text(mensaje)),
          ],
        ),
      ),
    );
}

// ── Movimiento ──

/// Aparición con desvanecido y subida corta. Con [indice] se escalona: cada
/// elemento espera 40 ms más que el anterior, hasta un máximo de ocho.
class EntradaAnimada extends StatefulWidget {
  final Widget child;
  final int indice;
  final double desplazamiento;

  const EntradaAnimada({
    super.key,
    required this.child,
    this.indice = 0,
    this.desplazamiento = 16,
  });

  @override
  State<EntradaAnimada> createState() => _EntradaAnimadaState();
}

class _EntradaAnimadaState extends State<EntradaAnimada>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controlador;
  late final Animation<double> _avance;

  @override
  void initState() {
    super.initState();
    final retraso = 40 * math.min<int>(widget.indice, 8);
    final total = 280 + retraso;
    _controlador = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: total),
    );
    _avance = CurvedAnimation(
      parent: _controlador,
      curve: Interval(retraso / total, 1, curve: Curves.easeOutCubic),
    );
    _controlador.forward();
  }

  @override
  void dispose() {
    _controlador.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _avance,
      builder: (context, hijo) => Opacity(
        opacity: _avance.value,
        child: Transform.translate(
          offset: Offset(0, (1 - _avance.value) * widget.desplazamiento),
          child: hijo,
        ),
      ),
      child: widget.child,
    );
  }
}

/// Punto con un halo que late suave, el del estado actual en la línea de
/// tiempo.
class PuntoPulsante extends StatefulWidget {
  final Color color;
  final Color colorAnillo;
  final double tamano;

  const PuntoPulsante({
    super.key,
    required this.color,
    required this.colorAnillo,
    this.tamano = 22,
  });

  @override
  State<PuntoPulsante> createState() => _PuntoPulsanteState();
}

class _PuntoPulsanteState extends State<PuntoPulsante>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controlador;

  @override
  void initState() {
    super.initState();
    _controlador = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat();
  }

  @override
  void dispose() {
    _controlador.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: widget.tamano,
      height: widget.tamano,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          AnimatedBuilder(
            animation: _controlador,
            builder: (context, _) {
              final t = Curves.easeOut.transform(_controlador.value);
              return Transform.scale(
                scale: 1 + t * 0.7,
                child: Opacity(
                  opacity: (1 - t) * 0.45,
                  child: Container(
                    width: widget.tamano,
                    height: widget.tamano,
                    decoration: BoxDecoration(
                      color: widget.color,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              );
            },
          ),
          Container(
            width: widget.tamano,
            height: widget.tamano,
            decoration: BoxDecoration(
              color: widget.color,
              shape: BoxShape.circle,
              border: Border.all(color: widget.colorAnillo, width: 5),
            ),
          ),
        ],
      ),
    );
  }
}

/// Tarjetas grises que laten mientras carga una lista, en lugar de un
/// indicador giratorio.
class ListaEsqueleto extends StatefulWidget {
  final int cantidad;
  final EdgeInsetsGeometry padding;

  const ListaEsqueleto({
    super.key,
    this.cantidad = 4,
    this.padding = const EdgeInsets.fromLTRB(AppTheme.margen, 4, AppTheme.margen, 24),
  });

  @override
  State<ListaEsqueleto> createState() => _ListaEsqueletoState();
}

class _ListaEsqueletoState extends State<ListaEsqueleto>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controlador;

  @override
  void initState() {
    super.initState();
    _controlador = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controlador.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final base = AppColors.fondoSuperficieOf(context);
    final brillo = AppColors.isDark(context)
        ? AppColors.darkFondoBorde
        : const Color(0xFFE7ECF3);

    return AnimatedBuilder(
      animation: _controlador,
      builder: (context, _) {
        final color = Color.lerp(base, brillo, _controlador.value)!;
        Widget caja(double alto, {double? ancho, double radio = 8}) => Container(
              width: ancho,
              height: alto,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(radio),
              ),
            );

        return ListView.separated(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          padding: widget.padding,
          itemCount: widget.cantidad,
          separatorBuilder: (_, __) => const SizedBox(height: 12),
          itemBuilder: (context, _) => TarjetaApp(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    caja(44, ancho: 44, radio: 12),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          caja(10, ancho: 70),
                          const SizedBox(height: 8),
                          caja(14, ancho: 140),
                          const SizedBox(height: 6),
                          caja(10, ancho: 110),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                caja(10),
                const SizedBox(height: 6),
                caja(10, ancho: 180),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Estado vacío de una lista: ícono en círculo, título y explicación.
class EstadoVacio extends StatelessWidget {
  final IconData icono;
  final String titulo;
  final String? mensaje;
  final Widget? accion;

  const EstadoVacio({
    super.key,
    required this.icono,
    required this.titulo,
    this.mensaje,
    this.accion,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 40),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: AppColors.primarioContenedorOf(context),
              shape: BoxShape.circle,
            ),
            child: Icon(icono, size: 32, color: AppColors.primarioOf(context)),
          ),
          const SizedBox(height: 16),
          Text(
            titulo,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: AppColors.textoPrincipalOf(context),
            ),
          ),
          if (mensaje != null) ...[
            const SizedBox(height: 6),
            Text(
              mensaje!,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                height: 1.4,
                color: AppColors.textoSecundarioOf(context),
              ),
            ),
          ],
          if (accion != null) ...[
            const SizedBox(height: 18),
            accion!,
          ],
        ],
      ),
    );
  }
}
