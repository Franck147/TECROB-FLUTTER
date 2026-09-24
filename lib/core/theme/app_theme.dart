import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../constants/app_colors.dart';

/// Tema de la app, traducido del diseño de Figma (Material 3).
///
/// Los dos temas salen de [_construir], así que comparten medidas, radios y
/// tipografía y sólo cambian los colores.
class AppTheme {
  // ── Medidas compartidas ──
  static const double radioTarjeta = 16;
  static const double radioCampo = 12;
  static const double radioBoton = 14;
  static const double radioFab = 18;
  static const double altoBoton = 52;

  /// Margen lateral de las pantallas.
  static const double margen = 20;

  // ── Movimiento ──
  static const Duration duracionCorta = Duration(milliseconds: 180);
  static const Duration duracionMedia = Duration(milliseconds: 250);
  static const Duration duracionLarga = Duration(milliseconds: 320);
  static const Curve curvaSalida = Curves.easeOutCubic;

  static ThemeData get lightTheme => _construir(Brightness.light);
  static ThemeData get darkTheme => _construir(Brightness.dark);

  static ThemeData _construir(Brightness brillo) {
    final oscuro = brillo == Brightness.dark;

    final fondo = oscuro ? AppColors.darkFondoPrincipal : AppColors.lightFondoPrincipal;
    final tarjeta = oscuro ? AppColors.darkFondoTarjeta : AppColors.lightFondoTarjeta;
    final superficie = oscuro ? AppColors.darkFondoSuperficie : AppColors.lightFondoSuperficie;
    final campo = oscuro ? AppColors.darkFondoCampo : AppColors.lightFondoCampo;
    final borde = oscuro ? AppColors.darkFondoBorde : AppColors.lightFondoBorde;
    final bordeSuave = oscuro ? AppColors.darkBordeSuave : AppColors.lightBordeSuave;
    final texto = oscuro ? AppColors.darkTextoPrincipal : AppColors.lightTextoPrincipal;
    final textoCuerpo = oscuro ? AppColors.darkTextoCuerpo : AppColors.lightTextoCuerpo;
    final textoSecundario = oscuro ? AppColors.darkTextoSecundario : AppColors.lightTextoSecundario;
    final textoMuted = oscuro ? AppColors.darkTextoMuted : AppColors.lightTextoMuted;
    final primario = oscuro ? AppColors.primarioSobreOscuro : AppColors.primario;
    final sobrePrimario = oscuro ? AppColors.onPrimary : Colors.white;
    final tonal = oscuro ? AppColors.primarioContenedor : AppColors.primarioContenedorClaro;
    final error = oscuro ? AppColors.errorOscuro : AppColors.errorClaro;

    final base = oscuro ? ThemeData.dark() : ThemeData.light();
    final textTheme = GoogleFonts.interTextTheme(base.textTheme).apply(
      bodyColor: texto,
      displayColor: texto,
    );

    final colorScheme = ColorScheme(
      brightness: brillo,
      primary: primario,
      onPrimary: sobrePrimario,
      primaryContainer: tonal,
      onPrimaryContainer: oscuro ? AppColors.onPrimaryContainer : AppColors.primarioOscuro,
      secondary: oscuro ? AppColors.secondaryOscuro : AppColors.secondaryClaro,
      onSecondary: oscuro ? AppColors.onSecondary : AppColors.onSecondaryClaro,
      secondaryContainer:
          oscuro ? AppColors.secondaryContainer : AppColors.secondaryContainerClaro,
      onSecondaryContainer:
          oscuro ? AppColors.onSecondaryContainer : AppColors.onSecondaryContainerClaro,
      tertiary: oscuro ? AppColors.tertiaryOscuro : AppColors.tertiaryClaro,
      onTertiary: oscuro ? AppColors.onTertiary : AppColors.onTertiaryClaro,
      tertiaryContainer:
          oscuro ? AppColors.tertiaryContainer : AppColors.tertiaryContainerClaro,
      onTertiaryContainer:
          oscuro ? AppColors.onTertiaryContainer : AppColors.onTertiaryContainerClaro,
      error: error,
      onError: oscuro ? AppColors.onError : AppColors.onErrorClaro,
      errorContainer: oscuro ? AppColors.errorContainer : AppColors.errorContainerClaro,
      onErrorContainer: oscuro ? AppColors.onErrorContainer : AppColors.onErrorContainerClaro,
      surface: tarjeta,
      onSurface: texto,
      surfaceContainerHighest: superficie,
      onSurfaceVariant: textoSecundario,
      outline: borde,
      outlineVariant: bordeSuave,
    );

    final formaBoton = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(radioBoton),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brillo,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: fondo,
      canvasColor: fondo,
      primaryColor: primario,
      textTheme: textTheme,
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: primario,
        selectionColor: primario.withValues(alpha: 0.25),
        selectionHandleColor: primario,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: fondo,
        foregroundColor: texto,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        iconTheme: IconThemeData(color: texto),
        titleTextStyle: GoogleFonts.inter(
          color: texto,
          fontSize: 18,
          fontWeight: FontWeight.w700,
        ),
      ),
      cardTheme: CardThemeData(
        color: tarjeta,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radioTarjeta),
          side: BorderSide(color: bordeSuave, width: 1),
        ),
        margin: EdgeInsets.zero,
      ),
      inputDecorationTheme: _inputTheme(
        relleno: campo,
        borde: borde,
        foco: primario,
        error: error,
        hint: textoMuted,
        label: textoSecundario,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primario,
          foregroundColor: sobrePrimario,
          disabledBackgroundColor: superficie,
          disabledForegroundColor: textoMuted,
          elevation: 0,
          shadowColor: Colors.transparent,
          minimumSize: const Size(64, 48),
          shape: formaBoton,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          textStyle: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w600),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: texto,
          backgroundColor: tarjeta,
          side: BorderSide(color: borde, width: 1),
          minimumSize: const Size(64, 48),
          shape: formaBoton,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          textStyle: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w600),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: primario,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          textStyle: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w600),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(foregroundColor: textoSecundario),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: primario,
        foregroundColor: sobrePrimario,
        elevation: 0,
        focusElevation: 0,
        hoverElevation: 0,
        highlightElevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radioFab)),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: tarjeta,
        selectedColor: tonal,
        disabledColor: superficie,
        checkmarkColor: primario,
        showCheckmark: true,
        labelStyle: GoogleFonts.inter(
          color: textoCuerpo,
          fontSize: 13,
          fontWeight: FontWeight.w500,
        ),
        secondaryLabelStyle: GoogleFonts.inter(
          color: primario,
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        side: WidgetStateBorderSide.resolveWith((estados) {
          if (estados.contains(WidgetState.selected)) {
            return BorderSide(color: primario, width: 1);
          }
          return BorderSide(color: borde, width: 1);
        }),
        shape: const StadiumBorder(),
      ),
      checkboxTheme: CheckboxThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
        side: BorderSide(color: oscuro ? AppColors.darkFondoBorde : const Color(0xFFCBD5E1), width: 1.5),
        fillColor: WidgetStateProperty.resolveWith((estados) {
          if (estados.contains(WidgetState.selected)) return primario;
          return Colors.transparent;
        }),
        checkColor: WidgetStatePropertyAll(sobrePrimario),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((estados) {
          if (estados.contains(WidgetState.selected)) return Colors.white;
          return null;
        }),
        trackColor: WidgetStateProperty.resolveWith((estados) {
          if (estados.contains(WidgetState.selected)) return AppColors.verdeWhatsapp;
          return null;
        }),
        trackOutlineColor: WidgetStateProperty.resolveWith((estados) {
          if (estados.contains(WidgetState.selected)) return Colors.transparent;
          return null;
        }),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: tarjeta,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        titleTextStyle: GoogleFonts.inter(
          color: texto,
          fontSize: 18,
          fontWeight: FontWeight.w700,
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: tarjeta,
        modalBackgroundColor: tarjeta,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        dragHandleColor: borde,
        dragHandleSize: const Size(40, 4),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: oscuro ? AppColors.darkFondoSuperficie : AppColors.lightTextoPrincipal,
        contentTextStyle: GoogleFonts.inter(
          color: oscuro ? AppColors.darkTextoPrincipal : Colors.white,
          fontSize: 14,
          fontWeight: FontWeight.w500,
        ),
        actionTextColor: oscuro ? AppColors.primarioSobreOscuro : AppColors.primarioClaro,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: tarjeta,
        surfaceTintColor: Colors.transparent,
        elevation: 6,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: bordeSuave),
        ),
        textStyle: GoogleFonts.inter(color: texto, fontSize: 14),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: textoSecundario,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: primario,
        linearTrackColor: superficie,
      ),
      dividerTheme: DividerThemeData(
        color: bordeSuave,
        thickness: 1,
        space: 1,
      ),
    );
  }

  /// Decoración de campos compartida por ambos temas.
  static InputDecorationTheme _inputTheme({
    required Color relleno,
    required Color borde,
    required Color foco,
    required Color error,
    required Color hint,
    required Color label,
  }) {
    OutlineInputBorder linea(Color color, double ancho) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(radioCampo),
          borderSide: BorderSide(color: color, width: ancho),
        );

    return InputDecorationTheme(
      filled: true,
      fillColor: relleno,
      hintStyle: TextStyle(color: hint, fontSize: 15),
      labelStyle: TextStyle(color: label, fontSize: 14),
      floatingLabelStyle: TextStyle(color: foco, fontSize: 14, fontWeight: FontWeight.w600),
      prefixIconColor: WidgetStateColor.resolveWith((estados) {
        if (estados.contains(WidgetState.focused)) return foco;
        if (estados.contains(WidgetState.error)) return error;
        return label;
      }),
      suffixIconColor: label,
      border: linea(borde, 1),
      enabledBorder: linea(borde, 1),
      disabledBorder: linea(borde.withValues(alpha: 0.6), 1),
      focusedBorder: linea(foco, 1.5),
      errorBorder: linea(error, 1),
      focusedErrorBorder: linea(error, 1.5),
      errorStyle: TextStyle(color: error, fontSize: 12),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
    );
  }
}
