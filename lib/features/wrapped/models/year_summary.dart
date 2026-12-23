import 'dart:math' as math;

import '../../../data/models/transaction.dart';

/// Kategori veya işletme sıralamasındaki tek satır.
class Ranked {
  const Ranked({
    required this.key,
    required this.label,
    required this.total,
    required this.count,
    this.logoPath,
  });

  /// Kategoride kimlik, işletmede küçük harfli ad.
  final String key;
  final String label;
  final double total;
  final int count;
  final String? logoPath;
}

/// Bir takvim yılının "yıllık özet" ekranlarında gösterilen rakamları.
class YearSummary {
  const YearSummary({
    required this.year,
    required this.start,
    required this.end,
    required this.isPartial,
    required this.recordCount,
    required this.expenseCount,
    required this.expense,
    required this.income,
    required this.categories,
    required this.places,
    required this.months,
    required this.noSpendDays,
    required this.trackedDays,
    required this.receipts,
    required this.recurring,
    required this.daily,
    required this.longestNoSpendStreak,
    this.mostVisited,
    this.biggest,
    this.peakMonth,
    this.calmMonth,
    this.busiestWeekday,
    this.previousExpense,
  });

  final int year;

  /// Yıl içindeki ilk kayıt günü ve hesaba katılan son gün.
  final DateTime start;
  final DateTime end;

  /// Yıl henüz bitmediyse true.
  final bool isPartial;

  final int recordCount;
  final int expenseCount;
  final double expense;
  final double income;

  /// Harcamaya göre büyükten küçüğe.
  final List<Ranked> categories;
  final List<Ranked> places;

  /// En çok işlem yapılan yer (en az iki işlem).
  final Ranked? mostVisited;
  final Transaction? biggest;

  /// Ocak'tan Aralık'a harcama toplamları.
  final List<double> months;

  /// 1-12. En çok / en az harcanan ay.
  final int? peakMonth;
  final int? calmMonth;

  /// DateTime.monday .. DateTime.sunday
  final int? busiestWeekday;

  /// İlk kayıttan [end] tarihine kadar harcama olmayan gün sayısı.
  final int noSpendDays;
  final int trackedDays;
  final int receipts;

  /// Gün (UTC gece yarısı) başına harcama toplamı.
  final Map<DateTime, double> daily;

  /// Art arda harcama kaydı olmayan en uzun gün sayısı.
  final int longestNoSpendStreak;

  /// Düzenli ödemelerden (abonelik, taksit) gelen harcama.
  final double recurring;

  /// Geçen yılın aynı dönemindeki harcama; adil kıyas yoksa null.
  final double? previousExpense;

  bool get isEmpty => recordCount == 0;
  double get net => income - expense;
  double get dailyAverage => trackedDays == 0 ? 0 : expense / trackedDays;
  int get activeMonths => months.where((m) => m > 0).length;

  double? get changePercent {
    final previous = previousExpense;
    if (previous == null || previous <= 0) return null;
    return (expense - previous) / previous * 100;
  }

  static YearSummary from(
    Iterable<Transaction> transactions, {
    required int year,
    DateTime? now,
  }) {
    final today = now ?? DateTime.now();
    final yearEnd = DateTime(year, 12, 31);
    final isPartial = DateTime(
      today.year,
      today.month,
      today.day,
    ).isBefore(yearEnd);
    final end = isPartial
        ? DateTime(today.year, today.month, today.day)
        : yearEnd;
    // Yaz saati geçişlerinden etkilenmemek için gün sayımı UTC ile yapılır.
    DateTime day(DateTime d) => DateTime.utc(d.year, d.month, d.day);

    final inYear = [
      for (final t in transactions)
        if (t.date.year == year && !day(t.date).isAfter(day(end))) t,
    ];
    final expenses = inYear.where((t) => t.isExpense).toList();

    var expense = 0.0;
    var income = 0.0;
    var recurring = 0.0;
    final months = List<double>.filled(12, 0);
    final weekdays = List<int>.filled(8, 0);
    final daily = <DateTime, double>{};
    final categories = <String, _Bucket>{};
    final places = <String, _Bucket>{};
    Transaction? biggest;

    for (final t in inYear) {
      if (t.isIncome) {
        income += t.amount;
        continue;
      }
      expense += t.amount;
      months[t.date.month - 1] += t.amount;
      weekdays[t.date.weekday]++;
      daily.update(day(t.date), (v) => v + t.amount, ifAbsent: () => t.amount);
      if (t.id.startsWith('subscription:')) recurring += t.amount;
      if (biggest == null || t.amount > biggest.amount) biggest = t;
      categories.putIfAbsent(t.categoryId, () => _Bucket(t.categoryId)).add(t);
      final company = t.companyName?.trim() ?? '';
      if (company.isNotEmpty) {
        places
            .putIfAbsent(company.toLowerCase(), () => _Bucket(company))
            .add(t);
      }
    }

    List<Ranked> ranked(Map<String, _Bucket> buckets) {
      final list = [for (final e in buckets.entries) e.value.toRanked(e.key)];
      list.sort((a, b) {
        final byTotal = b.total.compareTo(a.total);
        return byTotal != 0 ? byTotal : a.key.compareTo(b.key);
      });
      return list;
    }

    final rankedPlaces = ranked(places);
    Ranked? mostVisited;
    for (final place in rankedPlaces) {
      if (place.count >= 2 &&
          (mostVisited == null || place.count > mostVisited.count)) {
        mostVisited = place;
      }
    }

    var start = end;
    for (final t in inYear) {
      if (t.date.isBefore(start)) start = t.date;
    }
    start = DateTime(start.year, start.month, start.day);
    final trackedDays = inYear.isEmpty
        ? 0
        : day(end).difference(day(start)).inDays + 1;

    var streak = 0;
    var longestStreak = 0;
    for (var i = 0; i < trackedDays; i++) {
      final date = day(start).add(Duration(days: i));
      streak = daily.containsKey(date) ? 0 : streak + 1;
      longestStreak = math.max(longestStreak, streak);
    }

    int? peakMonth;
    int? calmMonth;
    for (var m = 1; m <= 12; m++) {
      final total = months[m - 1];
      if (total <= 0) continue;
      if (peakMonth == null || total > months[peakMonth - 1]) peakMonth = m;
      // Süren ay ve kaydın ortasından başlayan ay eksik olduğu için
      // "en sakin ay" sayılmaz.
      final running = isPartial && m == end.month;
      final startedMidway = m == start.month && start.day > 7;
      if (running || startedMidway) continue;
      if (calmMonth == null || total < months[calmMonth - 1]) calmMonth = m;
    }
    if (calmMonth == peakMonth) calmMonth = null;

    int? busiestWeekday;
    for (var d = DateTime.monday; d <= DateTime.sunday; d++) {
      if (weekdays[d] > 0 &&
          (busiestWeekday == null || weekdays[d] > weekdays[busiestWeekday])) {
        busiestWeekday = d;
      }
    }

    // Geçen yıl kıyası yalnızca o yıl da en az bu kadar erken başlanmışsa.
    double? previousExpense;
    final previous = transactions.where((t) => t.date.year == year - 1);
    if (inYear.isNotEmpty && previous.isNotEmpty) {
      final earliest = previous
          .map((t) => t.date)
          .reduce((a, b) => a.isBefore(b) ? a : b);
      if (earliest.month <= start.month) {
        final lastDay = math.min(
          end.day,
          DateTime(year - 1, end.month + 1, 0).day,
        );
        final cutoff = DateTime.utc(year - 1, end.month, lastDay);
        final total = previous
            .where((t) => t.isExpense && !day(t.date).isAfter(cutoff))
            .fold(0.0, (sum, t) => sum + t.amount);
        if (total > 0) previousExpense = total;
      }
    }

    return YearSummary(
      year: year,
      start: start,
      end: end,
      isPartial: isPartial,
      recordCount: inYear.length,
      expenseCount: expenses.length,
      expense: expense,
      income: income,
      categories: ranked(categories),
      places: rankedPlaces,
      mostVisited: mostVisited,
      biggest: biggest,
      months: months,
      peakMonth: peakMonth,
      calmMonth: calmMonth,
      busiestWeekday: busiestWeekday,
      noSpendDays: math.max(0, trackedDays - daily.length),
      trackedDays: trackedDays,
      // Taranan her kayıt OCR metni taşır; görsel saklamak isteğe bağlıdır.
      receipts: inYear
          .where((t) => t.rawOcrText != null || t.receiptLocalPath != null)
          .length,
      recurring: recurring,
      daily: daily,
      longestNoSpendStreak: longestStreak,
      previousExpense: previousExpense,
    );
  }
}

class _Bucket {
  _Bucket(this.label);

  final String label;
  double total = 0;
  int count = 0;
  String? logoPath;

  void add(Transaction t) {
    total += t.amount;
    count++;
    logoPath ??= t.logoLocalPath;
  }

  Ranked toRanked(String key) => Ranked(
    key: key,
    label: label,
    total: total,
    count: count,
    logoPath: logoPath,
  );
}
