import 'package:flutter_test/flutter_test.dart';

import 'package:tecrobsys/core/utils/currency_formatter.dart';

void main() {
  group('CurrencyFormatter', () {
    test('escribe los montos como en Perú: S/ delante, punto decimal y coma de miles', () {
      expect(CurrencyFormatter.format(150), 'S/ 150.00');
      expect(CurrencyFormatter.format(1250.5), 'S/ 1,250.50');
      expect(CurrencyFormatter.format(0.004), 'S/ 0.00');
    });

    test('sin monto muestra cero', () {
      expect(CurrencyFormatter.format(null), 'S/ 0.00');
    });
  });
}
