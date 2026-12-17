import 'dart:async';

import 'package:get/get.dart';
import 'package:hive/hive.dart';
import '../../../core/utils/date_helpers.dart';
import '../../../data/models/transaction.dart';
import '../../../data/repositories/transaction_repository.dart';

enum DateFilterMode { all, day, month, year }

class TransactionsListController extends GetxController {
  final TransactionRepository _repository = Get.find<TransactionRepository>();

  final RxList<Transaction> allTransactions = <Transaction>[].obs;
  final RxList<Transaction> filteredTransactions = <Transaction>[].obs;
  final RxString searchQuery = ''.obs;
  final Rx<TransactionType?> selectedType = Rx<TransactionType?>(null);
  final RxString selectedCategory = ''.obs;
  final Rx<DateFilterMode> dateMode = DateFilterMode.all.obs;
  final Rx<DateTime> anchorDate = DateTime.now().obs;

  StreamSubscription<BoxEvent>? _boxSub;

  @override
  void onInit() {
    super.onInit();
    loadTransactions();
    _boxSub = _repository.watch().listen((_) => loadTransactions());
  }

  @override
  void onClose() {
    _boxSub?.cancel();
    super.onClose();
  }

  void loadTransactions() {
    allTransactions.value = _repository.getAll();
    applyFilter();
  }

  void setSearch(String query) {
    searchQuery.value = query;
    applyFilter();
  }

  void setType(TransactionType? type) {
    selectedType.value = type;
    applyFilter();
  }

  void setCategory(String categoryId) {
    if (selectedCategory.value == categoryId) {
      selectedCategory.value = '';
    } else {
      selectedCategory.value = categoryId;
    }
    applyFilter();
  }

  void setDateMode(DateFilterMode mode) {
    dateMode.value = mode;
    applyFilter();
  }

  void setAnchorDate(DateTime date) {
    anchorDate.value = date;
    applyFilter();
  }

  void shiftAnchor(int delta) {
    final current = anchorDate.value;
    switch (dateMode.value) {
      case DateFilterMode.day:
        anchorDate.value = current.add(Duration(days: delta));
      case DateFilterMode.month:
        anchorDate.value = DateTime(current.year, current.month + delta, 1);
      case DateFilterMode.year:
        anchorDate.value = DateTime(current.year + delta, 1, 1);
      case DateFilterMode.all:
        return;
    }
    applyFilter();
  }

  bool _matchesDate(DateTime date) {
    final anchor = anchorDate.value;
    switch (dateMode.value) {
      case DateFilterMode.all:
        return true;
      case DateFilterMode.day:
        final (start, end) = DateHelpers.getPeriodRange(PeriodType.daily, anchor);
        return !date.isBefore(start) && !date.isAfter(end);
      case DateFilterMode.month:
        final (start, end) = DateHelpers.getPeriodRange(PeriodType.monthly, anchor);
        return !date.isBefore(start) && !date.isAfter(end);
      case DateFilterMode.year:
        final (start, end) = DateHelpers.getPeriodRange(PeriodType.yearly, anchor);
        return !date.isBefore(start) && !date.isAfter(end);
    }
  }

  void applyFilter() {
    var list = allTransactions.toList();

    if (selectedType.value != null) {
      list = list.where((t) => t.type == selectedType.value).toList();
    }

    if (selectedCategory.value.isNotEmpty) {
      list = list.where((t) => t.categoryId == selectedCategory.value).toList();
    }

    if (dateMode.value != DateFilterMode.all) {
      list = list.where((t) => _matchesDate(t.date)).toList();
    }

    if (searchQuery.value.trim().isNotEmpty) {
      final q = searchQuery.value.trim().toLowerCase();
      list = list.where((t) {
        final titleMatch = t.title.toLowerCase().contains(q);
        final companyMatch = t.companyName?.toLowerCase().contains(q) ?? false;
        final noteMatch = t.note?.toLowerCase().contains(q) ?? false;
        return titleMatch || companyMatch || noteMatch;
      }).toList();
    }

    filteredTransactions.value = list..sort(compareTransactionsRecentFirst);
  }

  Future<void> deleteTransaction(String id) async {
    await _repository.delete(id);
    loadTransactions();
  }
}
