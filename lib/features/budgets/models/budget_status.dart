import '../../../data/models/transaction.dart';

/// Bir kategorinin bu aydaki harcaması ile aylık limiti.
class BudgetStatus {
  const BudgetStatus({
    required this.categoryId,
    required this.limit,
    required this.spent,
  });

  final String categoryId;
  final double limit;
  final double spent;

  double get remaining => limit - spent;
  double get ratio => limit <= 0 ? 0 : spent / limit;
  bool get isOver => spent > limit;
  bool get isNear => !isOver && ratio >= 0.8;

  /// Bir aydaki giderleri limitlerle eşleştirir; en dolu bütçe başta.
  static List<BudgetStatus> forMonth(
    Map<String, double> limits,
    Iterable<Transaction> transactions,
    DateTime month,
  ) {
    final spent = <String, double>{};
    for (final tx in transactions) {
      if (tx.isIncome ||
          tx.date.year != month.year ||
          tx.date.month != month.month) {
        continue;
      }
      spent[tx.categoryId] = (spent[tx.categoryId] ?? 0) + tx.amount;
    }
    return [
      for (final entry in limits.entries)
        BudgetStatus(
          categoryId: entry.key,
          limit: entry.value,
          spent: spent[entry.key] ?? 0,
        ),
    ]..sort((a, b) => b.ratio.compareTo(a.ratio));
  }
}
