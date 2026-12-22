/// Weight formatting/parsing for KG-based selling.
/// Quantities for weight products are decimal kilograms everywhere.
class Weight {
  /// 0.25 -> "250 g", 0.5 -> "500 g", 1.25 -> "1.25 kg", 2 -> "2 kg".
  static String format(double kg) {
    if (kg < 1) return "${(kg * 1000).round()} g";
    var s = kg.toStringAsFixed(3);
    s = s.replaceFirst(RegExp(r"\.?0+$"), "");
    return "$s kg";
  }

  /// Parse "1.5", "1.5kg", "250g", "250" (with [grams] hint) into kg.
  /// Returns null when invalid or <= 0.
  static double? parseToKg(String input, {bool grams = false}) {
    var t = input.trim().toLowerCase().replaceAll(",", "");
    if (t.isEmpty) return null;
    var isGrams = grams;
    if (t.endsWith("kg")) {
      t = t.substring(0, t.length - 2).trim();
      isGrams = false;
    } else if (t.endsWith("g")) {
      t = t.substring(0, t.length - 1).trim();
      isGrams = true;
    }
    final v = double.tryParse(t);
    if (v == null || v <= 0) return null;
    return isGrams ? v / 1000 : v;
  }

  /// Quantity label for a line: weight or plain units.
  static String qtyLabel(double qty, bool sellByWeight) =>
      sellByWeight ? format(qty) : _trimNum(qty);

  static String _trimNum(double v) =>
      v == v.roundToDouble() ? "${v.round()}" : "$v";
}
