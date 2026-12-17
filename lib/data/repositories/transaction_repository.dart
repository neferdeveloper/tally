import 'dart:convert';

import 'package:hive/hive.dart';
import '../models/transaction.dart';

class TransactionRepository {
  static const String boxName = 'transactions_box';
  Box<Transaction>? _box;

  Future<void> init() async {
    if (!Hive.isBoxOpen(boxName)) {
      _box = await Hive.openBox<Transaction>(boxName);
    } else {
      _box = Hive.box<Transaction>(boxName);
    }
  }

  Box<Transaction> get _safeBox {
    if (_box != null && _box!.isOpen) return _box!;
    if (Hive.isBoxOpen(boxName)) {
      _box = Hive.box<Transaction>(boxName);
      return _box!;
    }
    throw StateError(
      'TransactionRepository box is not open. Call init() first.',
    );
  }

  Box<Transaction> get box => _safeBox;

  /// Kutu her değiştiğinde (ekle / güncelle / sil) yayınlanır.
  /// Özet, işlem listesi ve raporlar bu akışa bağlanır; silinen kayıt
  /// başka bir sekmede takılı kalmaz.
  Stream<BoxEvent> watch() => _safeBox.watch();

  List<Transaction> getAll() {
    final list = _safeBox.values.toList();
    list.sort(compareTransactionsRecentFirst);
    return list;
  }

  List<Transaction> getByDateRange(DateTime start, DateTime end) {
    final list = _safeBox.values.where((t) {
      return (t.date.isAfter(start) || t.date.isAtSameMomentAs(start)) &&
          (t.date.isBefore(end) || t.date.isAtSameMomentAs(end));
    }).toList();
    list.sort(compareTransactionsRecentFirst);
    return list;
  }

  static void _validate(Transaction tx) {
    if (tx.id.trim().isEmpty || !tx.amount.isFinite || tx.amount <= 0) {
      throw ArgumentError(
        'İşlem kimliği ve sıfırdan büyük, sonlu bir tutar gereklidir.',
      );
    }
    // Hive, anahtarın UTF-8 bayt uzunluğunu tek baytta saklar.
    if (tx.id.length > 255 || utf8.encode(tx.id).length > 255) {
      throw ArgumentError('İşlem kimliği 255 baytı aşamaz.');
    }
  }

  Future<void> add(Transaction tx) async {
    _validate(tx);
    await _safeBox.put(tx.id, tx);
  }

  /// CSV, yerel fiş dosyasını, OCR metnini ve kayıt anını içermez.
  /// Mevcut işlemde bu alanları koru; yinelenen kimlikte son satırı kullan.
  Future<({int added, int updated})> importCsvRows(
    Iterable<Transaction> rows,
  ) async {
    final box = _safeBox;
    final changes = <String, Transaction>{};
    var updated = 0;
    for (final row in rows) {
      _validate(row);
      final existing = box.get(row.id);
      if (existing != null && !changes.containsKey(row.id)) updated++;
      changes[row.id] = existing == null
          ? row
          : row.copyWith(
              createdAt: existing.createdAt,
              receiptLocalPath: existing.receiptLocalPath,
              rawOcrText: existing.rawOcrText,
            );
    }
    // Hatalı bir satır, öncekilerin tek tek kaydedilmesine yol açmasın.
    if (changes.isNotEmpty) await box.putAll(changes);
    return (added: changes.length - updated, updated: updated);
  }

  Future<void> update(Transaction tx) async {
    await add(tx);
  }

  Future<void> delete(String id) async {
    await _safeBox.delete(id);
  }

  /// Aynı şirkete ait eski gider ve gelirlerin logosunu sonradan günceller.
  /// Ayarlardan logo eklenince veya silinince kayıt anındaki eski yol kalmaz.
  Future<int> updateLogosForCompany({
    required bool Function(String name) matches,
    required String? logoPath,
  }) async {
    var updated = 0;
    for (final tx in _safeBox.values) {
      final company = tx.companyName?.trim() ?? '';
      final title = tx.title.trim();
      final source = company.isNotEmpty ? company : title;
      if (source.isEmpty || !matches(source)) continue;
      if (tx.logoLocalPath == logoPath) continue;
      tx.logoLocalPath = logoPath;
      await tx.save();
      updated++;
    }
    return updated;
  }

  Future<void> clearAll() async {
    await _safeBox.clear();
  }

  double getTotalIncome(DateTime start, DateTime end) {
    return _total(start, end, TransactionType.income);
  }

  double getTotalExpense(DateTime start, DateTime end) {
    return _total(start, end, TransactionType.expense);
  }

  double getBalance(DateTime start, DateTime end) {
    return _total(start, end, null);
  }

  double _total(DateTime start, DateTime end, TransactionType? type) {
    var total = 0.0;
    for (final tx in _safeBox.values) {
      if (tx.date.isBefore(start) || tx.date.isAfter(end)) continue;
      if (type != null && tx.type != type) continue;
      total += type == null && tx.isExpense ? -tx.amount : tx.amount;
    }
    return total;
  }
}
