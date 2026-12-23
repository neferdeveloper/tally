import 'package:flutter_test/flutter_test.dart';
import 'package:gelir_gider_takip/data/models/subscription.dart';
import 'package:gelir_gider_takip/features/reminders/reminder_service.dart';

void main() {
  Subscription sub({int day = 10, DateTime? paid, int? count, int done = 0}) =>
      Subscription(
        id: 'a',
        name: 'Telefon',
        amount: 900,
        billingDay: day,
        categoryId: 'teknoloji',
        createdDate: DateTime(2026, 1, 1),
        lastProcessedDate: paid,
        installmentCount: count,
        installmentsPaid: done,
      );

  test('ödeme gününden bir gün önce, sabah hatırlatır', () {
    final plan = ReminderService.plan([sub()], DateTime(2026, 12, 1));
    expect(plan.first.at, DateTime(2026, 12, 9, 9));
    expect(plan.length, 4);
  });

  test('ödenmiş ay atlanır, taksit sayısı aşılmaz', () {
    final plan = ReminderService.plan([
      sub(paid: DateTime(2026, 12, 10), count: 12, done: 11),
    ], DateTime(2026, 12, 12));
    expect(plan.single.at, DateTime(2027, 1, 9, 9));
    expect(plan.single.body, contains('taksit 12/12'));
  });

  test('ayın birinde vadesi olan ödeme önceki ayın sonunda hatırlatılır', () {
    final plan = ReminderService.plan([sub(day: 1)], DateTime(2026, 12, 15));
    expect(plan.first.at, DateTime(2026, 12, 31, 9));
  });
}
