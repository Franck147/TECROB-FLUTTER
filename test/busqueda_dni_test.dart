import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:tecrobsys/core/services/dni_service.dart';
import 'package:tecrobsys/data/models/cliente_model.dart';
import 'package:tecrobsys/data/models/dni_respuesta_model.dart';
import 'package:tecrobsys/data/repositories/cliente_repository.dart';
import 'package:tecrobsys/presentation/providers/app_providers.dart';
import 'package:tecrobsys/presentation/screens/nueva_orden/nueva_orden_screen.dart';
import 'package:tecrobsys/presentation/screens/nueva_orden/widgets/wizard_widgets.dart';
import 'package:tecrobsys/presentation/widgets/custom_text_field.dart';

/// La base no conoce a nadie: toda búsqueda pasa al servicio de DNI.
class _SinClientes extends ClienteRepository {
  _SinClientes()
      : super(SupabaseClient('https://ficticio.supabase.co', 'clave-ficticia'));

  @override
  Future<ClienteModel?> buscarClientePorDni(String dni) async => null;
}

/// Servicio sin respuesta útil, con o sin token según [disponible].
class _DniVacio extends DniService {
  _DniVacio({required this.disponible});

  @override
  final bool disponible;

  int consultas = 0;

  @override
  Future<DniRespuestaModel?> consultarDni(String numeroDni) async {
    consultas++;
    return null;
  }
}

/// Servicio que devuelve una persona encontrada.
class _DniEncontrado extends DniService {
  @override
  bool get disponible => true;

  @override
  Future<DniRespuestaModel?> consultarDni(String numeroDni) async {
    return DniRespuestaModel(
      dni: numeroDni,
      nombres: 'ANA MARIA',
      apellidoPaterno: 'CISNEROS',
      apellidoMaterno: 'AYALA',
    );
  }
}

/// Se crea una sola vez, fuera de las pruebas. El cliente de Supabase arranca
/// un temporizador periódico que, creado dentro, quedaría pendiente al final.
late final ClienteRepository _clientes;

Future<void> _buscar(WidgetTester tester, DniService dni) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        clienteRepositoryProvider.overrideWithValue(_clientes),
        dniServiceProvider.overrideWithValue(dni),
      ],
      child: MaterialApp(home: NuevaOrdenScreen(onOrderCreated: () {})),
    ),
  );

  // Con ocho dígitos la búsqueda arranca sola. La etiqueta va encima del
  // campo, así que se busca el campo completo que la contiene.
  await tester.enterText(
    find.widgetWithText(CustomTextField, 'DNI (8 dígitos)'),
    '74985447',
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    _clientes = _SinClientes();
  });

  testWidgets('sin token avisa que falta configurarlo sin mencionar RENIEC',
      (tester) async {
    final dni = _DniVacio(disponible: false);
    await _buscar(tester, dni);

    expect(find.textContaining('falta el token'), findsOneWidget);
    expect(find.textContaining('RENIEC'), findsNothing);
    expect(dni.consultas, 0);
  });

  testWidgets('con token y sin resultado, dice que no se encontró sin mencionar RENIEC',
      (tester) async {
    final dni = _DniVacio(disponible: true);
    await _buscar(tester, dni);

    expect(find.textContaining('DNI no encontrado'), findsOneWidget);
    expect(find.textContaining('RENIEC'), findsNothing);
    expect(dni.consultas, 1);
  });

  testWidgets('al encontrar DNI muestra el nombre sin texto de RENIEC ni falta celular',
      (tester) async {
    await _buscar(tester, _DniEncontrado());

    expect(
      find.descendant(
        of: find.byType(AvisoEnLinea),
        matching: find.text('ANA MARIA CISNEROS AYALA'),
      ),
      findsOneWidget,
    );
    expect(find.textContaining('Falta el celular'), findsNothing);
    expect(find.textContaining('RENIEC'), findsNothing);
    expect(find.textContaining('Datos traídos'), findsNothing);
  });
}
