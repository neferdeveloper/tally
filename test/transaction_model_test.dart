import 'package:flutter_test/flutter_test.dart';
import 'package:gelir_gider_takip/core/utils/currency_formatter.dart';
import 'package:gelir_gider_takip/data/models/transaction.dart';

void main() {
  test(
    'düzenlemede isteğe bağlı alanlar silinir, belirtilmeyenler korunur',
    () {
      final tx = Transaction(
        id: '1',
        amount: 100,
        title: 'Market',
        categoryId: 'market',
        date: DateTime(2026, 10, 22),
        type: TransactionType.expense,
        note: 'not',
        companyName: 'Şirket',
        logoLocalPath: 'logo.png',
        rawOcrText: 'OCR',
        receiptLocalPath: 'receipt.jpg',
      );
      expect(tx.copyWith(amount: 200).note, 'not');
      final updated = tx.copyWith(
        note: null,
        companyName: null,
        logoLocalPath: null,
      );
      expect(updated.note, isNull);
      expect(updated.companyName, isNull);
      expect(updated.logoLocalPath, isNull);
      expect(updated.rawOcrText, 'OCR');
      expect(updated.receiptLocalPath, 'receipt.jpg');
      expect(tx.note, 'not');
    },
  );

  test('aynı günün son taranan işlemi üste çıkar', () {
    final earlier = Transaction(
      id: 'a',
      amount: 50,
      title: 'Sabah',
      categoryId: 'market',
      date: DateTime(2026, 10, 23, 9, 0),
      type: TransactionType.expense,
      createdAt: DateTime(2026, 10, 23, 9, 1),
    );
    final scannedLast = Transaction(
      id: 'b',
      amount: 741,
      title: 'Aksa',
      categoryId: 'faturalar',
      date: DateTime(2026, 10, 20, 9, 7),
      type: TransactionType.expense,
      createdAt: DateTime(2026, 10, 23, 18, 30),
    );
    final sameDayLater = Transaction(
      id: 'c',
      amount: 129,
      title: 'BİM',
      categoryId: 'market',
      date: DateTime(2026, 10, 23),
      type: TransactionType.expense,
      createdAt: DateTime(2026, 10, 23, 19, 5),
    );

    final ordered = [earlier, scannedLast, sameDayLater]
      ..sort(compareTransactionsRecentFirst);

    expect(ordered.map((t) => t.id).toList(), ['a', 'c', 'b']);
  });
  test('sonlu olmayan parasal girdiler reddedilir', () {
    for (final input in ['NaN', 'Infinity', '-Infinity', '1e9999']) {
      expect(CurrencyFormatter.parse(input), isNull);
    }
  });
}
