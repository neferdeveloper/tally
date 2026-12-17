import 'dart:async';

import 'package:get/get.dart';
import 'package:hive/hive.dart';
import '../../../core/utils/date_helpers.dart';
import '../../../data/models/transaction.dart';
import '../../../data/repositories/transaction_repository.dart';

import '../../settings/controllers/settings_controller.dart';
import '../../subscriptions/controllers/subscription_controller.dart';

class DashboardController extends GetxController {
  final TransactionRepository _repository = Get.find<TransactionRepository>();

  final Rx<PeriodType> selectedPeriod = PeriodType.monthly.obs;
  final RxList<Transaction> transactions = <Transaction>[].obs;
  final RxDouble balance = 0.0.obs;
  final RxDouble income = 0.0.obs;
  final RxDouble expense = 0.0.obs;
  final today = DateTime.now().obs;
  final RxInt daysRemaining = 1.obs;
  final RxString periodTitle = ''.obs;

  StreamSubscription<BoxEvent>? _boxSub;

  @override
  void onInit() {
    super.onInit();
    loadData();
    _boxSub = _repository.watch().listen((_) => loadData());
  }

  @override
  void onClose() {
    _boxSub?.cancel();
    super.onClose();
  }

  void loadData() {
    final now = DateTime.now();
    today.value = DateTime(now.year, now.month, now.day);
    final mondayFirst = Get.isRegistered<SettingsController>()
        ? Get.find<SettingsController>().isMondayFirst.value
        : true;
    final (start, end) = DateHelpers.getPeriodRange(
      selectedPeriod.value,
      now,
      mondayFirst: mondayFirst,
    );

    daysRemaining.value = DateHelpers.calendarDaysInclusive(now, end);
    periodTitle.value = DateHelpers.getPeriodTitle(
      selectedPeriod.value,
      now,
      mondayFirst: mondayFirst,
    );
    final list = _repository.getByDateRange(start, end);
    transactions.value = list;
    var totalIncome = 0.0;
    var totalExpense = 0.0;
    for (final tx in list) {
      if (tx.isIncome) {
        totalIncome += tx.amount;
      } else {
        totalExpense += tx.amount;
      }
    }
    income.value = totalIncome;
    expense.value = totalExpense;
    balance.value = income.value - expense.value;
  }

  Future<void> checkSubscriptions() async {
    if (Get.isRegistered<SubscriptionController>()) {
      await Get.find<SubscriptionController>().processDueSubscriptions();
    }
    loadData();
  }

  void setPeriod(PeriodType period) {
    selectedPeriod.value = period;
    loadData();
  }

  Future<void> deleteTransaction(String id) async {
    await _repository.delete(id);
    loadData();
  }
}
