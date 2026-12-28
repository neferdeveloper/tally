import '../../data/models/transaction.dart';

/// Uygulamanın kendi CSV biçimi. Dışa aktarılan dosya geri içe aktarılabilir.
abstract final class CsvExchange {
  static const header = 'ID,Tur,Baslik,Tutar,Kategori,Tarih,Sirket,Not';
  // The additional versioned column makes escaping reversible for Tally.
  // Legacy and third-party CSVs are not unescaped.
  static const _textEncoding = 'TallyMetinV1';
  static final _formulaPrefix = RegExp(
    r'^[\s\u0000-\u001f\u007f\u200b-\u200f\ufeff]*[=+\-@＝＋－＠]',
  );
  static final _controlPrefix = RegExp(r'^[\t\r\n]');

  static String export(List<Transaction> transactions) {
    final buffer = StringBuffer()..writeln('$header,$_textEncoding');
    for (final tx in transactions) {
      buffer.writeln(
        [
          _cell(tx.id),
          tx.isIncome ? 'Gelir' : 'Gider',
          _cell(tx.title),
          tx.amount.toString(),
          _cell(tx.categoryId),
          tx.date.toIso8601String(),
          _cell(tx.companyName ?? ''),
          _cell(tx.note ?? ''),
          '1',
        ].join(','),
      );
    }
    return buffer.toString();
  }

  /// Geçerli satırları döndürür. Boş veya tanınmayan dosyada boş liste.
  static List<Transaction> parse(String raw) {
    final text = raw.replaceFirst('\uFEFF', '');
    final rows = _readRows(text);
    if (rows.isEmpty) return const [];

    final headerCells = rows.first.map((c) => c.trim().toLowerCase()).toList();
    final hasHeader =
        headerCells.contains('tutar') ||
        headerCells.contains('baslik') ||
        headerCells.contains('id');
    final start = hasHeader ? 1 : 0;
    final encodedCol = headerCells.indexOf(_textEncoding.toLowerCase());

    int col(String name, int fallback) {
      final i = headerCells.indexOf(name);
      return i >= 0 ? i : fallback;
    }

    final idCol = hasHeader ? col('id', 0) : 0;
    final typeCol = hasHeader ? col('tur', 1) : 1;
    final titleCol = hasHeader ? col('baslik', 2) : 2;
    final amountCol = hasHeader ? col('tutar', 3) : 3;
    final categoryCol = hasHeader ? col('kategori', 4) : 4;
    final dateCol = hasHeader ? col('tarih', 5) : 5;
    final companyCol = hasHeader ? col('sirket', 6) : 6;
    final noteCol = hasHeader ? col('not', 7) : 7;

    final result = <Transaction>[];
    for (var i = start; i < rows.length; i++) {
      final cells = rows[i];
      if (cells.length <= amountCol) continue;
      final encoded = encodedCol >= 0 && _at(cells, encodedCol) == '1';
      String textAt(int index) {
        if (index < 0 || index >= cells.length) return '';
        final value = cells[index];
        if (!encoded) return value.trim();
        if (value.startsWith("'") && _needsEscape(value.substring(1))) {
          return value.substring(1);
        }
        return value;
      }

      final amount = _parseAmount(cells[amountCol]);
      if (amount == null ||
          !amount.isFinite ||
          amount <= 0 ||
          amount > 1000000000000) {
        continue;
      }

      final typeRaw = _at(cells, typeCol).toLowerCase();
      final isIncome =
          typeRaw == 'gelir' || typeRaw == 'income' || typeRaw == '1';
      final isExpense =
          typeRaw == 'gider' || typeRaw == 'expense' || typeRaw == '0';
      if (!isIncome && !isExpense) continue;
      final title = textAt(titleCol);
      if (title.trim().isEmpty) continue;

      final id = textAt(idCol);
      final category = textAt(categoryCol);
      final company = textAt(companyCol);
      final note = textAt(noteCol);
      final date = DateTime.tryParse(_at(cells, dateCol));
      if (date == null) continue;

      result.add(
        Transaction(
          id: id.isEmpty ? 'csv-${date.millisecondsSinceEpoch}-$i' : id,
          amount: amount,
          title: title,
          categoryId: category.isEmpty
              ? (isIncome ? 'diger_gelir' : 'diger_gider')
              : category,
          date: date,
          note: note.isEmpty ? null : note,
          type: isIncome ? TransactionType.income : TransactionType.expense,
          companyName: company.isEmpty ? null : company,
        ),
      );
    }
    return result;
  }

  static bool _needsEscape(String value) =>
      value.startsWith("'") ||
      _formulaPrefix.hasMatch(value) ||
      _controlPrefix.hasMatch(value);

  static String _cell(String value) {
    final text = _needsEscape(value) ? "'$value" : value;
    final escaped = text.replaceAll('"', '""');
    if (_needsEscape(value) ||
        escaped.contains(',') ||
        escaped.contains(';') ||
        escaped.contains('"') ||
        escaped.contains('\n') ||
        escaped.contains('\r')) {
      return '"$escaped"';
    }
    return escaped;
  }

  static String _at(List<String> cells, int index) {
    if (index < 0 || index >= cells.length) return '';
    return cells[index].trim();
  }

  static double? _parseAmount(String raw) {
    var text = raw.trim().replaceAll('₺', '').replaceAll(' ', '');
    if (text.isEmpty) return null;
    if (text.contains(',') && text.contains('.')) {
      text = text.replaceAll('.', '').replaceAll(',', '.');
    } else if (text.contains(',')) {
      text = text.replaceAll(',', '.');
    }
    return double.tryParse(text);
  }

  /// Tırnak içindeki virgül, çift tırnak ve satır sonlarını korur.
  static List<List<String>> _readRows(String text) {
    final rows = <List<String>>[];
    var cells = <String>[];
    final current = StringBuffer();
    var quoted = false;
    for (var i = 0; i < text.length; i++) {
      final char = text[i];
      if (char == '"') {
        if (quoted && i + 1 < text.length && text[i + 1] == '"') {
          current.write('"');
          i++;
        } else {
          quoted = !quoted;
        }
      } else if (char == ',' && !quoted) {
        cells.add(current.toString());
        current.clear();
      } else if ((char == '\n' || char == '\r') && !quoted) {
        if (char == '\r' && i + 1 < text.length && text[i + 1] == '\n') i++;
        cells.add(current.toString());
        if (cells.any((cell) => cell.trim().isNotEmpty)) rows.add(cells);
        cells = <String>[];
        current.clear();
      } else {
        current.write(char);
      }
    }
    // Kapanmamış tırnak içeren son kayıt güvenle atlanır.
    if (!quoted) {
      cells.add(current.toString());
      if (cells.any((cell) => cell.trim().isNotEmpty)) rows.add(cells);
    }
    return rows;
  }
}
