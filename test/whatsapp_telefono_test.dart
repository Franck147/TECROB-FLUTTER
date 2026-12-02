import 'package:flutter_test/flutter_test.dart';

import 'package:tecrobsys/core/services/whatsapp_service.dart';

void main() {
  group('formatearNumeroPeru', () {
    const esperado = '51987654321';

    test('antepone 51 a un celular de 9 dígitos', () {
      expect(WhatsappService.formatearNumeroPeru('987654321'), esperado);
    });

    test('quita espacios, guiones y paréntesis', () {
      expect(WhatsappService.formatearNumeroPeru(' 987 654 321 '), esperado);
      expect(WhatsappService.formatearNumeroPeru('987-654-321'), esperado);
      expect(WhatsappService.formatearNumeroPeru('(987) 654-321'), esperado);
    });

    test('no duplica el 51 si ya viene con +51 o 51', () {
      expect(WhatsappService.formatearNumeroPeru('+51987654321'), esperado);
      expect(WhatsappService.formatearNumeroPeru('+51 987 654 321'), esperado);
      expect(WhatsappService.formatearNumeroPeru('51987654321'), esperado);
      expect(WhatsappService.formatearNumeroPeru('0051 987654321'), esperado);
    });

    test('corrige el 51 repetido', () {
      expect(WhatsappService.formatearNumeroPeru('+51 51987654321'), esperado);
      expect(WhatsappService.formatearNumeroPeru('5151987654321'), esperado);
    });

    test('nunca deja el signo +', () {
      expect(WhatsappService.formatearNumeroPeru('+51 987654321'), isNot(contains('+')));
    });

    test('sin dígitos devuelve vacío', () {
      expect(WhatsappService.formatearNumeroPeru(''), '');
      expect(WhatsappService.formatearNumeroPeru('sin telefono'), '');
    });

    test('un número que no es celular peruano no recibe el 51', () {
      // Un fijo de Ayacucho con su código de ciudad, por ejemplo.
      expect(WhatsappService.formatearNumeroPeru('066 312345'), '066312345');
    });
  });

  group('enlaceChat', () {
    test('arma wa.me/519XXXXXXXX sin + ni prefijo duplicado', () {
      final uri = WhatsappService.enlaceChat('+51 987-654-321');
      expect(uri.toString(), 'https://wa.me/51987654321');
    });

    test('codifica el mensaje en el parámetro text', () {
      final uri = WhatsappService.enlaceChat('987654321', mensaje: 'Hola, ¿listo?');
      expect(uri!.path, '/51987654321');
      expect(uri.queryParameters['text'], 'Hola, ¿listo?');
    });

    test('sin teléfono no hay enlace', () {
      expect(WhatsappService.enlaceChat('  '), isNull);
    });
  });

  test('esCelularPeru exige 9 dígitos que empiezan en 9', () {
    expect(WhatsappService.esCelularPeru('987654321'), isTrue);
    expect(WhatsappService.esCelularPeru('87654321'), isFalse);
    expect(WhatsappService.esCelularPeru('887654321'), isFalse);
    expect(WhatsappService.esCelularPeru('9876543210'), isFalse);
  });
}
