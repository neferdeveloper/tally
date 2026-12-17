import 'package:intl/intl.dart';

abstract final class CurrencyFormatter {
  static String format(
    double amount, {
    String symbol = '₺',
    bool compact = false,
  }) {
    if (compact && amount.abs() >= 10000) {
      final compactFormat = NumberFormat.compact(locale: 'tr_TR');
      return '$symbol${compactFormat.format(amount)}';
    }
    final formatter = NumberFormat.currency(
      locale: 'tr_TR',
      symbol: symbol,
      decimalDigits: 2,
    );
    return formatter.format(amount);
  }

  static String formatWithoutSymbol(double amount) {
    final formatter = NumberFormat.currency(
      locale: 'tr_TR',
      symbol: '',
      decimalDigits: 2,
    );
    return formatter.format(amount).trim();
  }

  static double? parse(String input) {
    try {
      var clean = input
          .replaceAll('₺', '')
          .replaceAll('TL', '')
          .replaceAll('TRY', '')
          .replaceAll(r'$', '')
          .replaceAll('€', '')
          .replaceAll('£', '')
          .replaceAll(' ', '')
          .trim();

      if (clean.contains('.') && clean.contains(',')) {
        // "1.234,56" -> "1234.56"
        clean = clean.replaceAll('.', '').replaceAll(',', '.');
      } else if (clean.contains(',')) {
        // "150,50" -> "150.50"
        clean = clean.replaceAll(',', '.');
      } else if (RegExp(r'^\d{1,3}(\.\d{3})+$').hasMatch(clean)) {
        // "1.000" / "25.000" -> binlik ayraç, ondalık değil
        clean = clean.replaceAll('.', '');
      }
      // "150.50" or "150" stays valid for double.tryParse

      final amount = double.tryParse(clean.trim());
      return amount != null && amount.isFinite ? amount : null;
    } catch (_) {
      return null;
    }
  }

  /// Numpad girişi. Rakamlar soldan eklenir; `1000` yazılınca `1.000` görünür.
  /// Virgül ondalık ayırıcıdır ve en fazla iki basamak alır.
  static String appendDigit(String current, String key) {
    var raw = current.replaceAll('.', '');
    if (key == ',') {
      if (raw.contains(',')) return current;
      if (raw.isEmpty) raw = '0';
      return '${_groupThousands(raw)},';
    }
    if (!RegExp(r'^\d$').hasMatch(key)) return current;

    final comma = raw.indexOf(',');
    if (comma >= 0) {
      final decimals = raw.substring(comma + 1);
      if (decimals.length >= 2) return current;
      raw += key;
    } else if (raw == '0' || raw.isEmpty) {
      raw = key;
    } else if (raw.length >= 9) {
      return current;
    } else {
      raw += key;
    }
    return formatEntry(raw);
  }

  /// Son karakteri siler. Binlik noktaları yeniden hesaplanır.
  static String backspace(String current) {
    var raw = current.replaceAll('.', '');
    if (raw.length <= 1) return '0';
    raw = raw.substring(0, raw.length - 1);
    if (raw.isEmpty || raw == ',') return '0';
    return formatEntry(raw);
  }

  /// `1000` veya `1000,5` gibi ham girişi Türkçe görünüme çevirir: `1.000`, `1.000,5`.
  /// Sondaki virgül korunur ki kullanıcı kuruş yazmaya devam edebilsin.
  static String formatEntry(String raw) {
    final clean = raw.replaceAll('.', '');
    if (clean.isEmpty) return '0';
    final comma = clean.indexOf(',');
    final whole = comma >= 0 ? clean.substring(0, comma) : clean;
    final fraction = comma >= 0 ? clean.substring(comma) : '';
    final grouped = _groupThousands(whole.isEmpty ? '0' : whole);
    return '$grouped$fraction';
  }

  /// Serbest metin alanları için. Yazarken imleç bozulmasın diye yalnızca
  /// binlik noktaları ekler; ondalık basamak sayısını zorlamaz.
  static String formatTyping(String input) {
    var clean = input.replaceAll('.', '').replaceAll(' ', '');
    clean = clean.replaceAll(RegExp(r'[^0-9,]'), '');
    if (clean.isEmpty) return '';

    final firstComma = clean.indexOf(',');
    if (firstComma >= 0) {
      final whole = clean.substring(0, firstComma);
      var fraction = clean.substring(firstComma + 1).replaceAll(',', '');
      if (fraction.length > 2) fraction = fraction.substring(0, 2);
      final grouped = _groupThousands(whole.isEmpty ? '0' : whole);
      if (firstComma == clean.length - 1 && fraction.isEmpty) {
        return '$grouped,';
      }
      return fraction.isEmpty ? grouped : '$grouped,$fraction';
    }
    return _groupThousands(clean);
  }

  static String _groupThousands(String digits) {
    final normalized = digits.replaceFirst(RegExp(r'^0+(?=\d)'), '');
    final value = normalized.isEmpty ? '0' : normalized;
    final buffer = StringBuffer();
    for (var i = 0; i < value.length; i++) {
      if (i > 0 && (value.length - i) % 3 == 0) buffer.write('.');
      buffer.write(value[i]);
    }
    return buffer.toString();
  }
}
