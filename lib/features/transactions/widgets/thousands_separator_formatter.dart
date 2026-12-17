import 'package:flutter/services.dart';

import '../../../core/utils/currency_formatter.dart';

/// Tutar yazılırken `1000` değerini `1.000` olarak gösterir.
class ThousandsSeparatorFormatter extends TextInputFormatter {
  const ThousandsSeparatorFormatter();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    // Bazı sayısal klavyeler virgül yerine nokta gönderir. Biçimleyicinin
    // eklediği binlik noktasını silme sırasında ondalık sayma.
    var input = newValue.text;
    if (!input.contains(',') && input == '${oldValue.text}.') {
      input = '${oldValue.text},';
    } else if (RegExp(r'^\d+\.\d{1,2}$').hasMatch(input) &&
        !oldValue.text.startsWith(input) &&
        !oldValue.text.contains('.')) {
      input = input.replaceFirst('.', ',');
    }
    final formatted = CurrencyFormatter.formatTyping(input);
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}
