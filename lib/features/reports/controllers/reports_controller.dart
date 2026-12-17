import 'dart:async';

import 'package:get/get.dart';
import 'package:hive/hive.dart';
import '../../../core/constants/category_icons.dart';
import '../../../core/utils/date_helpers.dart';
import '../../../data/models/transaction.dart';
import '../../../data/repositories/transaction_repository.dart';
import '../../settings/controllers/settings_controller.dart';

class CategoryReportData {
  final String categoryId;
  final String name;
  final double amount;
  final double percentage;

  const CategoryReportData({
    required this.categoryId,
    required this.name,
    required this.amount,
    required this.percentage,
  });
}

class BarReportData {
  final String label;
  final double income;
  final double expense;

  const BarReportData({
    required this.label,
    required this.income,
    required this.expense,
  });
}

class TrendPointData {
  final double expense;
  final double income;
  final String label;

  const TrendPointData({
    required this.expense,
    required this.income,
    required this.label,
  });
}

class CompanyReportData {
  final String name;
  final double amount;
  final double percentage;
  final String logoPath;

  const CompanyReportData({
    required this.name,
    required this.amount,
    required this.percentage,
    this.logoPath = '',
  });
}

class ReportsController extends GetxController {
  final TransactionRepository _repository = Get.find<TransactionRepository>();

  final Rx<PeriodType> selectedPeriod = PeriodType.monthly.obs;
  final Rx<DateTime> anchorDate = DateTime.now().obs;

  final RxList<Transaction> periodTransactions = <Transaction>[].obs;
  final RxDouble totalIncome = 0.0.obs;
  final RxDouble totalExpense = 0.0.obs;
  final RxString periodTitle = ''.obs;

  // Grafik verileri
  final RxList<BarReportData> barData = <BarReportData>[].obs;
  final RxList<CategoryReportData> pieData = <CategoryReportData>[].obs;
  final RxList<CompanyReportData> companyData = <CompanyReportData>[].obs;
  final RxList<double> trendPoints = <double>[].obs;
  final RxList<TrendPointData> trendData = <TrendPointData>[].obs;

  // Seçilen Kategoriye Göre Filtreleme (Drilldown)
  final RxnString selectedCategoryId = RxnString();
  final RxList<Transaction> selectedCategoryTransactions = <Transaction>[].obs;
  final RxDouble selectedCategoryTotal = 0.0.obs;

  // Özet Metrikleri
  final RxString topCategoryName = '-'.obs;
  final RxDouble topCategoryAmount = 0.0.obs;
  final RxString mostFrequentCompany = '-'.obs;
  final RxString mostFrequentCompanyLogo = ''.obs;
  final RxDouble percentChangeVsPrev = 0.0.obs;
  final RxDouble dailyAverage = 0.0.obs;

  StreamSubscription<BoxEvent>? _boxSub;

  @override
  void onInit() {
    super.onInit();
    calculateReports();
    _boxSub = _repository.watch().listen((_) => calculateReports());
  }

  @override
  void onClose() {
    _boxSub?.cancel();
    super.onClose();
  }

  void setPeriod(PeriodType period) {
    selectedPeriod.value = period;
    selectedCategoryId.value = null;
    selectedCategoryTransactions.clear();
    selectedCategoryTotal.value = 0.0;
    calculateReports();
  }

  void previousPeriod() => _shiftPeriod(-1);

  void nextPeriod() => _shiftPeriod(1);

  void _shiftPeriod(int delta) {
    anchorDate.value = DateHelpers.shiftPeriod(
      selectedPeriod.value,
      anchorDate.value,
      delta,
    );
    calculateReports();
  }

  /// Pasta diliminde veya legend'da bir kategoriye dokunulduğunda filtreler
  void selectCategory(String? categoryId) {
    if (selectedCategoryId.value == categoryId || categoryId == null) {
      selectedCategoryId.value = null;
      selectedCategoryTransactions.clear();
      selectedCategoryTotal.value = 0.0;
    } else {
      selectedCategoryId.value = categoryId;
      final matched =
          periodTransactions
              .where((t) => t.isExpense && t.categoryId == categoryId)
              .toList()
            ..sort(compareTransactionsRecentFirst);
      selectedCategoryTransactions.value = matched;
      selectedCategoryTotal.value = matched.fold(0.0, (s, t) => s + t.amount);
    }
  }

  void deleteTransactionFromReport(String id) async {
    await _repository.delete(id);
    calculateReports();
  }

  void calculateReports() {
    final mondayFirst = Get.isRegistered<SettingsController>()
        ? Get.find<SettingsController>().isMondayFirst.value
        : true;
    final (start, end) = DateHelpers.getPeriodRange(
      selectedPeriod.value,
      anchorDate.value,
      mondayFirst: mondayFirst,
    );
    periodTitle.value = DateHelpers.getPeriodTitle(
      selectedPeriod.value,
      anchorDate.value,
      mondayFirst: mondayFirst,
    );

    final list = _repository.getByDateRange(start, end);
    periodTransactions.value = list;

    totalIncome.value = list
        .where((t) => t.isIncome)
        .fold(0.0, (sum, t) => sum + t.amount);
    totalExpense.value = list
        .where((t) => t.isExpense)
        .fold(0.0, (sum, t) => sum + t.amount);

    _calculateTimeSeries(start, end, list);
    _calculatePieData(list);
    _calculateCompanyData(list);
    _calculateSummaryCards(start, end, list);

    // Kategori seçimi aktifse güncelle
    if (selectedCategoryId.value != null) {
      final matched =
          list
              .where(
                (t) => t.isExpense && t.categoryId == selectedCategoryId.value,
              )
              .toList()
            ..sort(compareTransactionsRecentFirst);
      selectedCategoryTransactions.value = matched;
      selectedCategoryTotal.value = matched.fold(0.0, (s, t) => s + t.amount);
    }
  }

  /// Grafik ve kümülatif trend aynı zaman dilimlerinden tek geçişte üretilir.
  void _calculateTimeSeries(
    DateTime start,
    DateTime end,
    List<Transaction> list,
  ) {
    const days = ['Pzt', 'Sal', 'Çar', 'Per', 'Cum', 'Cmt', 'Paz'];
    const months = [
      'Oca',
      'Şub',
      'Mar',
      'Nis',
      'May',
      'Haz',
      'Tem',
      'Ağu',
      'Eyl',
      'Eki',
      'Kas',
      'Ara',
    ];
    final period = selectedPeriod.value;
    final labels = switch (period) {
      PeriodType.daily => ['00-06', '06-12', '12-18', '18-24'],
      PeriodType.weekly => List.generate(
        7,
        (i) => days[(start.weekday - 1 + i) % 7],
      ),
      PeriodType.monthly => List.generate(
        (end.day + 6) ~/ 7,
        (i) => '${i + 1}. Hft',
      ),
      PeriodType.yearly => months,
    };
    final incomes = List.filled(labels.length, 0.0);
    final expenses = List.filled(labels.length, 0.0);
    for (final tx in list) {
      final index = switch (period) {
        PeriodType.daily => tx.date.hour ~/ 6,
        PeriodType.weekly =>
          DateHelpers.calendarDaysInclusive(start, tx.date) - 1,
        PeriodType.monthly => (tx.date.day - 1) ~/ 7,
        PeriodType.yearly => tx.date.month - 1,
      };
      if (tx.isIncome) {
        incomes[index] += tx.amount;
      } else {
        expenses[index] += tx.amount;
      }
    }
    var runningIncome = 0.0;
    var runningExpense = 0.0;
    final bars = <BarReportData>[];
    final trend = <TrendPointData>[];
    for (var i = 0; i < labels.length; i++) {
      bars.add(
        BarReportData(
          label: labels[i],
          income: incomes[i],
          expense: expenses[i],
        ),
      );
      runningIncome += incomes[i];
      runningExpense += expenses[i];
      trend.add(
        TrendPointData(
          label: labels[i],
          income: runningIncome,
          expense: runningExpense,
        ),
      );
    }
    barData.value = bars;
    trendData.value = trend;
    trendPoints.value = trend.map((point) => point.expense).toList();
  }

  void _calculatePieData(List<Transaction> list) {
    final expenses = list.where((t) => t.isExpense).toList();
    final totalExp = expenses.fold(0.0, (s, t) => s + t.amount);

    if (totalExp == 0) {
      pieData.value = [];
      return;
    }

    final catMap = <String, double>{};
    for (final t in expenses) {
      catMap[t.categoryId] = (catMap[t.categoryId] ?? 0.0) + t.amount;
    }

    final sortedEntries = catMap.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    pieData.value = sortedEntries.map((e) {
      final cat = CategoryConstants.findById(e.key);
      return CategoryReportData(
        categoryId: e.key,
        name: cat.name,
        amount: e.value,
        percentage: (e.value / totalExp) * 100,
      );
    }).toList();
  }

  void _calculateCompanyData(List<Transaction> list) {
    final expenses = list.where((t) => t.isExpense).toList();
    final totalExp = expenses.fold(0.0, (s, t) => s + t.amount);
    if (totalExp == 0) {
      companyData.value = [];
      return;
    }

    final amounts = <String, double>{};
    final logos = <String, String>{};
    for (final t in expenses) {
      final raw = (t.companyName != null && t.companyName!.trim().isNotEmpty)
          ? t.companyName!.trim()
          : t.title.trim();
      if (raw.isEmpty) continue;
      amounts[raw] = (amounts[raw] ?? 0) + t.amount;
      final logo = t.logoLocalPath;
      if (logo != null && logo.isNotEmpty) logos[raw] = logo;
    }

    final sorted = amounts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    companyData.value = sorted.take(6).map((entry) {
      return CompanyReportData(
        name: entry.key,
        amount: entry.value,
        percentage: (entry.value / totalExp) * 100,
        logoPath: logos[entry.key] ?? '',
      );
    }).toList();
  }

  void _calculateSummaryCards(
    DateTime start,
    DateTime end,
    List<Transaction> list,
  ) {
    final expenses = list.where((t) => t.isExpense).toList();

    // 1. En yüksek harcama kategorisi
    if (pieData.isNotEmpty) {
      topCategoryName.value = pieData.first.name;
      topCategoryAmount.value = pieData.first.amount;
    } else {
      topCategoryName.value = '-';
      topCategoryAmount.value = 0.0;
    }

    // 2. En sık harcama yapılan şirket
    final companyCounts = <String, int>{};
    final companyLogos = <String, String?>{};
    for (final t in expenses) {
      if (t.companyName != null && t.companyName!.trim().isNotEmpty) {
        final name = t.companyName!.trim();
        companyCounts[name] = (companyCounts[name] ?? 0) + 1;
        if (t.logoLocalPath != null) companyLogos[name] = t.logoLocalPath;
      }
    }
    if (companyCounts.isNotEmpty) {
      final sortedCompanies = companyCounts.entries.toList()
        ..sort((a, b) => b.value.compareTo(a.value));
      mostFrequentCompany.value = sortedCompanies.first.key;
      mostFrequentCompanyLogo.value =
          companyLogos[sortedCompanies.first.key] ?? '';
    } else {
      mostFrequentCompany.value = '-';
      mostFrequentCompanyLogo.value = '';
    }

    // 3. Günlük ortalama
    final daysCount = DateHelpers.calendarDaysInclusive(start, end);
    dailyAverage.value = totalExpense.value / daysCount;

    // 4. Önceki döneme kıyasla değişim
    final mondayFirst = Get.isRegistered<SettingsController>()
        ? Get.find<SettingsController>().isMondayFirst.value
        : true;
    final previousAnchor = DateHelpers.shiftPeriod(
      selectedPeriod.value,
      start,
      -1,
    );
    final (prevStart, prevEnd) = DateHelpers.getPeriodRange(
      selectedPeriod.value,
      previousAnchor,
      mondayFirst: mondayFirst,
    );
    final prevExpense = _repository.getTotalExpense(prevStart, prevEnd);

    if (prevExpense > 0) {
      percentChangeVsPrev.value =
          ((totalExpense.value - prevExpense) / prevExpense) * 100;
    } else {
      percentChangeVsPrev.value = 0.0;
    }
  }
}
