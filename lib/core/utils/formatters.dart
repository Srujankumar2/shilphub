import 'package:intl/intl.dart';

/// Shared currency, date, and number formatting helpers.
abstract final class Formatters {
  static final NumberFormat _inr = NumberFormat.currency(
    locale: 'en_IN',
    symbol: '₹',
    decimalDigits: 0,
  );

  static final DateFormat _shortDate = DateFormat('d MMM yyyy');
  static final DateFormat _timeOnly = DateFormat('h:mm a');

  static String currency(num amount) => _inr.format(amount);

  static String date(DateTime value) => _shortDate.format(value);

  static String time(DateTime value) => _timeOnly.format(value);

  static String dateRange(DateTime start, DateTime end) =>
      '${_shortDate.format(start)} – ${_shortDate.format(end)}';
}
