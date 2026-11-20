import 'package:flutter/material.dart';

/// Paleta de TecrobSys, alineada con el diseño de Figma.
///
/// El azul es el color de marca y de acción principal. Los colores vivos se
/// reservan para comunicar el estado de una orden; el resto de la interfaz
/// usa blancos, grises y el azul. Cada rol tiene su variante para tema claro
/// y para tema oscuro; usa los helpers `...Of(context)` del final del archivo
/// cuando el color deba adaptarse al tema activo.
class AppColors {
  // ── Marca ──
  static const Color primario = Color(0xFF1F4FD8);
  static const Color primarioOscuro = Color(0xFF0F2A6B);
  static const Color primarioClaro = Color(0xFF7C9CF5);
  static const Color primarioContenedor = Color(0xFF16254D);
  static const Color primarioContenedorClaro = Color(0xFFE8EEFD);

  /// Azul legible sobre superficies oscuras (el primario pierde contraste
  /// sobre negro).
  static const Color primarioSobreOscuro = Color(0xFF7C9CF5);

  /// Fondo de los chips de filtro activos: casi negro en claro, blanco en
  /// oscuro.
  static const Color chipActivoClaro = Color(0xFF0F172A);
  static const Color chipActivoOscuro = Color(0xFFE6E9EF);

  // ── Material 3 Roles (Tema Oscuro) ──
  static const Color primary = primarioSobreOscuro;
  static const Color onPrimary = Color(0xFF0A1A47);
  static const Color primaryContainer = primarioContenedor;
  static const Color onPrimaryContainer = Color(0xFFC7D5FB);

  static const Color secondaryOscuro = Color(0xFFFBBF24);
  static const Color onSecondary = Color(0xFF2A1E05);
  static const Color secondaryContainer = Color(0xFF2E2410);
  static const Color onSecondaryContainer = Color(0xFFFCD34D);

  static const Color tertiaryOscuro = Color(0xFF34D399);
  static const Color onTertiary = Color(0xFF06251A);
  static const Color tertiaryContainer = Color(0xFF0D2A22);
  static const Color onTertiaryContainer = Color(0xFFA7F3D0);

  static const Color errorOscuro = Color(0xFFFF6B6B);
  static const Color onError = Color(0xFF3A0A0A);
  static const Color errorContainer = Color(0xFF3A1414);
  static const Color onErrorContainer = Color(0xFFFFB4AB);

  // ── Tonos Universales ──
  // Legibles tanto sobre blanco como sobre el fondo oscuro. Son los que debe
  // usar el código de las pantallas cuando no tiene un `BuildContext` a mano
  // para decidir según el tema.
  static const Color aviso = Color(0xFFD97706);
  static const Color exito = Color(0xFF059669);
  static const Color peligro = Color(0xFFEF4444);

  static const Color secondary = aviso;
  static const Color tertiary = exito;
  static const Color error = peligro;

  // ── Material 3 Roles (Tema Claro) ──
  static const Color primaryClaro = primario;
  static const Color onPrimaryClaro = Colors.white;
  static const Color primaryContainerClaro = primarioContenedorClaro;
  static const Color onPrimaryContainerClaro = primarioOscuro;

  static const Color secondaryClaro = Color(0xFFF59E0B);
  static const Color onSecondaryClaro = Colors.white;
  static const Color secondaryContainerClaro = Color(0xFFFEF3C7);
  static const Color onSecondaryContainerClaro = Color(0xFF92400E);

  static const Color tertiaryClaro = Color(0xFF059669);
  static const Color onTertiaryClaro = Colors.white;
  static const Color tertiaryContainerClaro = Color(0xFFD1FAE5);
  static const Color onTertiaryContainerClaro = Color(0xFF065F46);

  static const Color errorClaro = Color(0xFFDC2626);
  static const Color onErrorClaro = Colors.white;
  static const Color errorContainerClaro = Color(0xFFFEE2E2);
  static const Color onErrorContainerClaro = Color(0xFF991B1B);

  // ── Paleta Modo Oscuro (Dark) ──
  static const Color darkFondoPrincipal = Color(0xFF0E1117);
  static const Color darkFondoTarjeta = Color(0xFF151A22);
  static const Color darkFondoSuperficie = Color(0xFF1B212B);
  static const Color darkFondoCampo = Color(0xFF1B212B);
  static const Color darkFondoBorde = Color(0xFF262E3A);
  static const Color darkBordeSuave = Color(0xFF1E2530);
  static const Color darkTextoPrincipal = Color(0xFFE6E9EF);
  static const Color darkTextoCuerpo = Color(0xFFC3CAD6);
  static const Color darkTextoSecundario = Color(0xFF94A0B4);
  static const Color darkTextoMuted = Color(0xFF64708A);

  // ── Paleta Modo Claro (Light) ──
  static const Color lightFondoPrincipal = Color(0xFFF5F7FB);
  static const Color lightFondoTarjeta = Color(0xFFFFFFFF);
  static const Color lightFondoSuperficie = Color(0xFFF1F5F9);
  static const Color lightFondoCampo = Color(0xFFF8FAFC);
  static const Color lightFondoBorde = Color(0xFFE2E8F0);
  static const Color lightBordeSuave = Color(0xFFEEF2F7);
  static const Color lightTextoPrincipal = Color(0xFF0F172A);
  static const Color lightTextoCuerpo = Color(0xFF334155);
  static const Color lightTextoSecundario = Color(0xFF64748B);
  static const Color lightTextoMuted = Color(0xFF94A3B8);

  // ── Compatibilidad por Defecto (tema oscuro) ──
  static const Color fondoPrincipal = darkFondoPrincipal;
  static const Color onBackground = darkTextoPrincipal;
  static const Color fondoTarjeta = darkFondoTarjeta;
  static const Color onSurface = darkTextoPrincipal;
  static const Color fondoSuperficie = darkFondoSuperficie;
  static const Color onSurfaceVariant = darkTextoSecundario;
  static const Color fondoBorde = darkFondoBorde;
  static const Color outlineVariant = darkBordeSuave;
  static const Color outlineVariantClaro = lightBordeSuave;

  static const Color textoPrincipal = darkTextoPrincipal;
  static const Color textoSecundario = darkTextoSecundario;
  static const Color textoMuted = darkTextoMuted;

  // ── Estados de Órdenes (Modo Oscuro) ──
  static const Color estadoPendienteFondo = Color(0xFF0E2A33);
  static const Color estadoPendienteTexto = Color(0xFF67E8F9);
  static const Color estadoPendientePunto = Color(0xFF22D3EE);

  static const Color estadoDiagnosticoFondo = Color(0xFF172554);
  static const Color estadoDiagnosticoTexto = Color(0xFF93C5FD);
  static const Color estadoDiagnosticoPunto = Color(0xFF3B82F6);

  static const Color estadoProgresoFondo = Color(0xFF2A1F4A);
  static const Color estadoProgresoTexto = Color(0xFFC4B5FD);
  static const Color estadoProgresoPunto = Color(0xFF8B5CF6);

  static const Color estadoListoFondo = Color(0xFF0D2A22);
  static const Color estadoListoTexto = Color(0xFF6EE7B7);
  static const Color estadoListoPunto = Color(0xFF10B981);

  static const Color estadoEntregadoFondo = Color(0xFF1E2530);
  static const Color estadoEntregadoTexto = Color(0xFF94A0B4);
  static const Color estadoEntregadoPunto = Color(0xFF64748B);

  static const Color estadoCanceladoFondo = Color(0xFF3A1414);
  static const Color estadoCanceladoTexto = Color(0xFFFCA5A5);
  static const Color estadoCanceladoPunto = Color(0xFFEF4444);

  static const Color estadoLaboratorioFondo = Color(0xFF33200A);
  static const Color estadoLaboratorioTexto = Color(0xFFFDBA74);
  static const Color estadoLaboratorioPunto = Color(0xFFF97316);

  static const Color estadoDesconocidoFondo = Color(0xFF1E2530);
  static const Color estadoDesconocidoTexto = Color(0xFF64708A);

  // ── Estados de Órdenes (Modo Claro) ──
  static const Color estadoPendienteFondoClaro = Color(0xFFCFFAFE);
  static const Color estadoPendienteTextoClaro = Color(0xFF0E7490);
  static const Color estadoPendientePuntoClaro = Color(0xFF06B6D4);

  static const Color estadoDiagnosticoFondoClaro = Color(0xFFDBEAFE);
  static const Color estadoDiagnosticoTextoClaro = Color(0xFF1D4ED8);
  static const Color estadoDiagnosticoPuntoClaro = Color(0xFF3B82F6);

  static const Color estadoProgresoFondoClaro = Color(0xFFEDE9FE);
  static const Color estadoProgresoTextoClaro = Color(0xFF6D28D9);
  static const Color estadoProgresoPuntoClaro = Color(0xFF8B5CF6);

  static const Color estadoListoFondoClaro = Color(0xFFD1FAE5);
  static const Color estadoListoTextoClaro = Color(0xFF047857);
  static const Color estadoListoPuntoClaro = Color(0xFF10B981);

  static const Color estadoEntregadoFondoClaro = Color(0xFFF1F5F9);
  static const Color estadoEntregadoTextoClaro = Color(0xFF475569);
  static const Color estadoEntregadoPuntoClaro = Color(0xFF94A3B8);

  static const Color estadoCanceladoFondoClaro = Color(0xFFFEE2E2);
  static const Color estadoCanceladoTextoClaro = Color(0xFFB91C1C);
  static const Color estadoCanceladoPuntoClaro = Color(0xFFEF4444);

  static const Color estadoLaboratorioFondoClaro = Color(0xFFFFEDD5);
  static const Color estadoLaboratorioTextoClaro = Color(0xFFC2410C);
  static const Color estadoLaboratorioPuntoClaro = Color(0xFFEA580C);

  // ── Especiales ──
  static const Color verdeWhatsapp = Color(0xFF25D366);
  static const Color verdeWhatsappTexto = Color(0xFF16A34A);
  static const Color verdeWhatsappFondo = Color(0xFF10281F);
  static const Color verdeWhatsappFondoClaro = Color(0xFFDCFCE7);

  /// Velo detrás de las acciones del botón flotante.
  static const Color velo = Color(0xFF0F172A);

  // ── Sombras ──

  /// Sombra suave de las tarjetas.
  static List<BoxShadow> sombraTarjeta(BuildContext context) {
    if (isDark(context)) return const [];
    return const [
      BoxShadow(
        color: Color(0x0F0F172A),
        blurRadius: 12,
        offset: Offset(0, 2),
      ),
    ];
  }

  /// Sombra azul del botón principal y del botón flotante.
  static List<BoxShadow> sombraPrimaria(BuildContext context, {double intensidad = 1}) {
    return [
      BoxShadow(
        color: primarioOf(context).withValues(alpha: (isDark(context) ? 0.25 : 0.32) * intensidad),
        blurRadius: 20,
        offset: const Offset(0, 8),
      ),
    ];
  }

  // ── Helpers Dinámicos por Contexto ──
  static bool isDark(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark;
  }

  static Color fondoPrincipalOf(BuildContext context) {
    return isDark(context) ? darkFondoPrincipal : lightFondoPrincipal;
  }

  static Color fondoTarjetaOf(BuildContext context) {
    return isDark(context) ? darkFondoTarjeta : lightFondoTarjeta;
  }

  static Color fondoSuperficieOf(BuildContext context) {
    return isDark(context) ? darkFondoSuperficie : lightFondoSuperficie;
  }

  static Color fondoCampoOf(BuildContext context) {
    return isDark(context) ? darkFondoCampo : lightFondoCampo;
  }

  static Color fondoBordeOf(BuildContext context) {
    return isDark(context) ? darkFondoBorde : lightFondoBorde;
  }

  /// Borde casi invisible de tarjetas y separadores.
  static Color bordeSuaveOf(BuildContext context) {
    return isDark(context) ? darkBordeSuave : lightBordeSuave;
  }

  static Color textoPrincipalOf(BuildContext context) {
    return isDark(context) ? darkTextoPrincipal : lightTextoPrincipal;
  }

  /// Texto de párrafos: un punto más suave que el principal.
  static Color textoCuerpoOf(BuildContext context) {
    return isDark(context) ? darkTextoCuerpo : lightTextoCuerpo;
  }

  static Color textoSecundarioOf(BuildContext context) {
    return isDark(context) ? darkTextoSecundario : lightTextoSecundario;
  }

  static Color textoMutedOf(BuildContext context) {
    return isDark(context) ? darkTextoMuted : lightTextoMuted;
  }

  /// Azul de marca legible sobre el fondo del tema activo.
  static Color primarioOf(BuildContext context) {
    return isDark(context) ? primarioSobreOscuro : primario;
  }

  static Color primarioContenedorOf(BuildContext context) {
    return isDark(context) ? primarioContenedor : primarioContenedorClaro;
  }

  /// Texto oscuro sobre el contenedor tonal azul.
  static Color primarioSobreContenedorOf(BuildContext context) {
    return isDark(context) ? onPrimaryContainer : primarioOscuro;
  }

  static Color chipActivoOf(BuildContext context) {
    return isDark(context) ? chipActivoOscuro : chipActivoClaro;
  }

  static Color sobreChipActivoOf(BuildContext context) {
    return isDark(context) ? darkFondoPrincipal : Colors.white;
  }

  static Color errorOf(BuildContext context) {
    return isDark(context) ? errorOscuro : errorClaro;
  }

  static Color exitoOf(BuildContext context) {
    return isDark(context) ? tertiaryOscuro : tertiaryClaro;
  }

  static Color avisoOf(BuildContext context) {
    return isDark(context) ? secondaryOscuro : secondaryClaro;
  }

  static Color verdeWhatsappFondoOf(BuildContext context) {
    return isDark(context) ? verdeWhatsappFondo : verdeWhatsappFondoClaro;
  }

  static Color verdeWhatsappTextoOf(BuildContext context) {
    return isDark(context) ? tertiaryOscuro : verdeWhatsappTexto;
  }
}
