import 'package:intl/intl.dart';

/// Montos en soles como se escriben en Perú: "S/ 1,250.00".
///
/// No usa el locale 'es_PE' porque intl no trae sus datos numéricos y cae al
/// español de España, que da "1.250,00 S/". Los separadores de en_US (punto
/// decimal y coma de miles) son los mismos que se usan en Perú.
class CurrencyFormatter {
  static final NumberFormat _formato = NumberFormat.currency(
    locale: 'en_US',
    symbol: 'S/ ',
    decimalDigits: 2,
  );

  static String format(num? amount) => _formato.format(amount ?? 0);
}
