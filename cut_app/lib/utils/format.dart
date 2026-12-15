import 'package:intl/intl.dart';

/// 1234.4 -> "1,234"
String formatWhole(num value) => NumberFormat('#,##0').format(value);

/// Up to two decimals, without trailing zeros: 1.50 -> "1.5", 2.0 -> "2"
String formatAmount(double value) => NumberFormat('0.##').format(value);

/// Reads a typed number; also accepts a decimal comma.
double? parseAmount(String text) =>
    double.tryParse(text.trim().replaceAll(',', '.'));
