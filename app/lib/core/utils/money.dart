import "package:intl/intl.dart";

/// Money is handled everywhere as integer minor units (e.g. paisa/cents)
/// to avoid floating-point errors. These helpers convert and format.
class Money {
  /// Format minor units, e.g. 123456 -> "1,234.56" (currency symbol
  /// prepended when [currency] is provided, e.g. "PKR 1,234.56").
  static String format(int minorUnits, {String? currency}) {
    final value = minorUnits / 100;
    final formatted = NumberFormat("#,##0.00").format(value);
    return currency == null || currency.isEmpty
        ? formatted
        : "$currency $formatted";
  }

  /// Parse a user-entered major-unit string ("1,234.5") into minor units.
  /// Returns null when the input is not a valid non-negative amount.
  static int? parseToMinor(String input) {
    final cleaned = input.replaceAll(",", "").trim();
    if (cleaned.isEmpty) return null;
    final value = double.tryParse(cleaned);
    if (value == null || value < 0) return null;
    return (value * 100).round();
  }

  /// Minor units -> editable major-unit string without grouping ("1234.50").
  static String toInput(int minorUnits) =>
      (minorUnits / 100).toStringAsFixed(2);
}
