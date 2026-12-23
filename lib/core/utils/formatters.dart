import 'package:intl/intl.dart';

/// Formateadores de moneda y fecha para toda la aplicación.
class Formatters {
  static final NumberFormat _moneda = NumberFormat.currency(
    locale: 'es_MX',
    symbol: r'$',
    decimalDigits: 2,
  );

  static final NumberFormat _numero = NumberFormat('#,##0.##');

  static String moneda(double valor) => _moneda.format(valor);

  static String numero(double valor) => _numero.format(valor);

  static String fecha(DateTime fecha) =>
      DateFormat('dd/MM/yyyy', 'es').format(fecha);

  static String fechaHora(DateTime fecha) =>
      DateFormat('dd/MM/yyyy HH:mm', 'es').format(fecha);

  static String fechaISO(DateTime fecha) =>
      '${fecha.year.toString().padLeft(4, '0')}-'
      '${fecha.month.toString().padLeft(2, '0')}-'
      '${fecha.day.toString().padLeft(2, '0')}';
}
