import 'package:flutter_test/flutter_test.dart';
import 'package:gelir_gider_takip/data/models/transaction.dart';
import 'package:gelir_gider_takip/features/wrapped/models/year_summary.dart';

var _next = 0;

Transaction tx(
  double amount,
  DateTime date, {
  String category = 'market',
  String? company,
  String? id,
  TransactionType type = TransactionType.expense,
  String? receipt,
  String? ocr,
}) => Transaction(
  id: id ?? 't${_next++}',
  amount: amount,
  title: company ?? category,
  companyName: company,
  categoryId: category,
  date: date,
  type: type,
  receiptLocalPath: receipt,
  rawOcrText: ocr,
);

void main() {
  final now = DateTime(2026, 12, 23, 15);

  test('toplamlar, sıralamalar ve alışkanlıklar', () {
    final s = YearSummary.from(
      [
        tx(100, DateTime(2026, 10, 1), company: 'Migros'),
        tx(50, DateTime(2026, 10, 8), company: 'migros', receipt: 'a.jpg'),
        tx(900, DateTime(2026, 11, 3), category: 'giyim', company: 'Zara'),
        tx(40, DateTime(2026, 12, 23, 23, 30), id: 'subscription:x:2026-12'),
        tx(5000, DateTime(2026, 11, 1), type: TransactionType.income),
        tx(999, DateTime(2026, 12, 30)), // henüz gelmemiş gün
        tx(777, DateTime(2025, 1, 1)),
      ],
      year: 2026,
      now: now,
    );

    expect(s.expense, 1090);
    expect(s.income, 5000);
    expect(s.net, 3910);
    expect(s.recordCount, 5);
    expect(s.expenseCount, 4);
    expect(s.isPartial, isTrue);
    expect(s.start, DateTime(2026, 10, 1));
    expect(s.end, DateTime(2026, 12, 23));
    expect(s.categories.first.key, 'giyim');
    expect(s.places.map((p) => p.label), ['Zara', 'Migros']);
    expect(s.mostVisited!.label, 'Migros');
    expect(s.mostVisited!.count, 2);
    expect(s.biggest!.amount, 900);
    expect(s.peakMonth, 11);
    expect(s.calmMonth, 10); // süren Aralık sayılmaz
    expect(s.busiestWeekday, DateTime.thursday); // 1 ve 8 Ekim
    expect(s.trackedDays, 84);
    expect(s.noSpendDays, 80);
    expect(s.daily.length, 4);
    expect(s.daily[DateTime.utc(2026, 11, 3)], 900);
    expect(s.longestNoSpendStreak, 49); // 4 Kasım – 22 Aralık
    expect(s.receipts, 1);
    expect(s.recurring, 40);
  });

  test('geçen yıl kıyası aynı dönemle yapılır', () {
    final s = YearSummary.from(
      [
        tx(100, DateTime(2025, 1, 5)),
        tx(5000, DateTime(2025, 12, 31)), // aynı dönemin dışında
        tx(150, DateTime(2026, 1, 10)),
      ],
      year: 2026,
      now: now,
    );
    expect(s.previousExpense, 100);
    expect(s.changePercent, 50);
  });

  test('geçen yıl geç başlanmışsa kıyas gösterilmez', () {
    final s = YearSummary.from(
      [tx(100, DateTime(2025, 11, 5)), tx(150, DateTime(2026, 2, 1))],
      year: 2026,
      now: now,
    );
    expect(s.previousExpense, isNull);
    expect(s.changePercent, isNull);
  });

  test('biten yıl tam yıl sayılır, boş yıl boştur', () {
    final done = YearSummary.from(
      [tx(10, DateTime(2025, 3, 1))],
      year: 2025,
      now: now,
    );
    expect(done.isPartial, isFalse);
    expect(done.end, DateTime(2025, 12, 31));
    expect(done.trackedDays, 306);
    expect(done.calmMonth, isNull);
    expect(YearSummary.from(const [], year: 2026, now: now).isEmpty, isTrue);
  });

  test('görseli saklanmayan taramalar da fiş sayılır', () {
    final s = YearSummary.from(
      [
        tx(10, DateTime(2026, 3, 1), ocr: 'TOPLAM 10,00'),
        tx(20, DateTime(2026, 3, 2), ocr: 'TOPLAM 20,00', receipt: 'a.jpg'),
        tx(30, DateTime(2026, 3, 3), receipt: 'b.jpg'),
        tx(40, DateTime(2026, 3, 4)), // elle girilen
      ],
      year: 2026,
      now: now,
    );
    expect(s.receipts, 3);
  });
}
