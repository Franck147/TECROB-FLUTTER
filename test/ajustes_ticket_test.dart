import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide AuthState;

import 'package:tecrobsys/core/services/pdf_invoice_service.dart';
import 'package:tecrobsys/core/services/sticker_label_service.dart';
import 'package:tecrobsys/core/theme/app_theme.dart';
import 'package:tecrobsys/data/models/ajustes_ticket_model.dart';
import 'package:tecrobsys/data/models/tecnico_model.dart';
import 'package:tecrobsys/data/repositories/ajustes_repository.dart';
import 'package:tecrobsys/data/repositories/auth_repository.dart';
import 'package:tecrobsys/presentation/providers/app_providers.dart';
import 'package:tecrobsys/presentation/screens/configuracion/ajustes_ticket_screen.dart';
import 'package:tecrobsys/presentation/widgets/vista_ticket.dart';

SupabaseClient _clienteFicticio() =>
    SupabaseClient('https://ficticio.supabase.co', 'clave-ficticia');

/// Alto en puntos de la primera página del PDF.
double _altoPagina(List<int> bytes) {
  final m = RegExp(r'/MediaBox\s*\[\s*[\d.]+\s+[\d.]+\s+([\d.]+)\s+([\d.]+)\s*\]')
      .firstMatch(latin1.decode(bytes));
  return double.parse(m!.group(2)!);
}

class _AjustesEnMemoria extends AjustesRepository {
  AjustesTicket guardado;
  int guardadas = 0;

  _AjustesEnMemoria(super.supabase, this.guardado);

  @override
  Future<AjustesTicket> leerTicket() async => guardado;

  @override
  Future<void> guardarTicket(AjustesTicket ajustes) async {
    guardado = ajustes;
    guardadas++;
  }
}

class _AuthSinRed extends AuthRepository {
  _AuthSinRed(super.supabase);

  @override
  User? get currentAuthUser => null;

  @override
  Session? get currentSession => null;
}

class _Sesion extends AuthNotifier {
  _Sesion(super.repo, {required String rol}) {
    state = AuthState(
      isAuthenticated: true,
      tecnico: TecnicoModel(
        id: 1,
        nombre: 'Prueba',
        apellido: 'Taller',
        email: 'prueba@taller.test',
        rol: rol,
      ),
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late final SupabaseClient supabase;

  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    supabase = _clienteFicticio();
  });

  tearDown(() => AjustesTicket.vigentes.value = AjustesTicket.porDefecto);

  group('modelo', () {
    test('ida y vuelta por JSON sin perder nada', () {
      final a = AjustesTicket.porDefecto.copyWith(
        razonSocial: 'MI TALLER',
        ruc: '20123456789',
        terminos: 'Uno\nDos',
        mostrarLogo: false,
        mostrarFirma: false,
        formatoSticker: '40x25',
        stickerCompacto: false,
      );
      final vuelta = AjustesTicket.fromJson(jsonDecode(jsonEncode(a.toJson())) as Map<String, dynamic>);
      expect(vuelta, a);
      expect(vuelta.medidaSticker, (40.0, 25.0));
    });

    test('lo que falta o viene mal toma el valor de fábrica', () {
      final a = AjustesTicket.fromJson(const {
        'razon_social': 'OTRO',
        'mostrar_logo': 'sí',
        'formato_sticker': '99x99',
      });
      expect(a.razonSocial, 'OTRO');
      expect(a.mostrarLogo, AjustesTicket.porDefecto.mostrarLogo);
      expect(a.formatoSticker, AjustesTicket.porDefecto.formatoSticker);
      expect(a.terminos, AjustesTicket.porDefecto.terminos);
    });

    test('los términos se separan por línea y sin viñetas', () {
      final a = AjustesTicket.porDefecto.copyWith(terminos: '• Primero\n\n- Segundo\n  Tercero  ');
      expect(a.listaTerminos, ['Primero', 'Segundo', 'Tercero']);
    });

    test('el encabezado salta los datos vacíos', () {
      final a = AjustesTicket.porDefecto.copyWith(ruc: '', subtitulo: '', email: '');
      expect(a.lineasEncabezado.any((l) => l.contains('RUC')), isFalse);
      expect(a.lineasEncabezado, isNot(contains('')));
    });
  });

  test('el texto del PDF se pasa a caracteres que la fuente puede imprimir', () {
    expect(PdfInvoiceService.textoImprimible('• “Hola” – ok…'), '- "Hola" - ok...');
    expect(PdfInvoiceService.textoImprimible('Garantía ñ 😀'), 'Garantía ñ ');
  });

  group('PDF', () {
    test('el ticket sale con los ajustes que se le pasan', () async {
      final orden = ordenDeMuestra();
      final corto = await PdfInvoiceService.generarTicketBytes(
        orden,
        ajustes: AjustesTicket.porDefecto.copyWith(terminos: '', mostrarFirma: false),
      );
      final largo = await PdfInvoiceService.generarTicketBytes(
        orden,
        ajustes: AjustesTicket.porDefecto.copyWith(
          terminos: List.generate(8, (i) => 'Condición número ${i + 1} del servicio').join('\n'),
        ),
      );
      expect(_altoPagina(largo), greaterThan(_altoPagina(corto)));
    });

    test('los stickers compactos van de dos en dos y acortan la tira', () async {
      final orden = ordenDeMuestra();
      final compactos = await PdfInvoiceService.generarTicketBytes(
        orden,
        conStickers: true,
        ajustes: AjustesTicket.porDefecto.copyWith(stickerCompacto: true),
      );
      final completos = await PdfInvoiceService.generarTicketBytes(
        orden,
        conStickers: true,
        ajustes: AjustesTicket.porDefecto.copyWith(stickerCompacto: false),
      );
      expect(_altoPagina(compactos), lessThan(_altoPagina(completos)));
    });

    test('el rollo de stickers usa la medida elegida', () async {
      AjustesTicket.vigentes.value =
          AjustesTicket.porDefecto.copyWith(formatoSticker: '30x20', stickerCompacto: true);
      final items = StickerLabelService.generarListaStickers(ordenDeMuestra());
      final bytes = await StickerLabelService.generarPdfStickers(items: items);
      // 20 mm = 56,69 puntos.
      expect(_altoPagina(bytes), closeTo(20 * 72 / 25.4, 0.5));
    });
  });

  group('pantalla del administrador', () {
    Future<_AjustesEnMemoria> abrir(
      WidgetTester tester, {
      String rol = 'administrador',
      Size tamano = const Size(1280, 1000),
    }) async {
      tester.view.physicalSize = tamano;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final repo = _AjustesEnMemoria(supabase, AjustesTicket.porDefecto);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authProvider.overrideWith((ref) => _Sesion(_AuthSinRed(supabase), rol: rol)),
            ajustesTicketProvider.overrideWith((ref) => AjustesTicketNotifier(() => repo)),
          ],
          child: MaterialApp(theme: AppTheme.lightTheme, home: const AjustesTicketScreen()),
        ),
      );
      await tester.pumpAndSettle();
      return repo;
    }

    testWidgets('lo escrito se ve en la vista previa y se guarda', (tester) async {
      final repo = await abrir(tester);
      expect(find.byKey(const Key('vista-ticket')), findsOneWidget);

      await tester.enterText(find.byKey(const Key('ajuste-razon-social')), 'TALLER DE PRUEBA');
      await tester.enterText(find.byKey(const Key('ajuste-terminos')), 'Sin garantía en equipos mojados');
      await tester.pumpAndSettle();

      final vista = find.byKey(const Key('vista-ticket'));
      expect(find.descendant(of: vista, matching: find.textContaining('TALLER DE PRUEBA')),
          findsWidgets);
      expect(
        find.descendant(of: vista, matching: find.textContaining('Sin garantía en equipos mojados')),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const Key('guardar-ajustes-ticket')));
      await tester.pumpAndSettle();

      expect(repo.guardadas, 1);
      expect(repo.guardado.razonSocial, 'TALLER DE PRUEBA');
      expect(AjustesTicket.vigentes.value.razonSocial, 'TALLER DE PRUEBA');
    });

    testWidgets('un técnico sin permiso no puede cambiarlo', (tester) async {
      await abrir(tester, rol: 'tecnico');
      expect(find.text('Sólo para el administrador'), findsOneWidget);
      expect(find.byKey(const Key('guardar-ajustes-ticket')), findsNothing);
    });

    testWidgets('cabe en un celular', (tester) async {
      await abrir(tester, tamano: const Size(360, 780));
      await tester.tap(find.text('Vista previa'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('vista-ticket')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
