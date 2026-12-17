import 'package:get/get.dart';
import '../../../data/models/subscription.dart';
import '../../../data/repositories/subscription_repository.dart';
import '../../dashboard/controllers/dashboard_controller.dart';
import '../services/subscription_service.dart';

class SubscriptionController extends GetxController {
  final SubscriptionRepository _repository = Get.find<SubscriptionRepository>();
  late final SubscriptionService _service;

  final RxList<Subscription> subscriptions = <Subscription>[].obs;
  final RxDouble totalMonthlyExpense = 0.0.obs;
  final RxDouble totalMonthlyIncome = 0.0.obs;

  List<Subscription> get incomeSubscriptions =>
      subscriptions.where((s) => s.isIncome).toList();

  List<Subscription> get expenseSubscriptions =>
      subscriptions.where((s) => s.isExpense).toList();

  @override
  void onInit() {
    super.onInit();
    _service = SubscriptionService(subRepo: _repository);
    loadSubscriptions();
  }

  void loadSubscriptions() {
    subscriptions.value = _repository.getAll();
    totalMonthlyExpense.value = _repository.getTotalMonthlyExpense();
    totalMonthlyIncome.value = _repository.getTotalMonthlyIncome();
  }

  /// Uygulama açılışında veya abonelik işlemlerinden sonra otomatik vadeleri kontrol et
  Future<int> processDueSubscriptions() async {
    final generated = await _service.checkAndProcessSubscriptions();
    if (generated.isNotEmpty) {
      // Ana sayfayı ve bakiye özetini tazele
      if (Get.isRegistered<DashboardController>()) {
        Get.find<DashboardController>().loadData();
      }
      loadSubscriptions();
    }
    return generated.length;
  }

  Future<void> addSubscription(Subscription sub) async {
    await _repository.add(sub);
    loadSubscriptions();
    // Yeni eklenen aboneliğin ödeme günü bu ay geçmişse hemen işleme al
    await processDueSubscriptions();
  }

  Future<void> updateSubscription(Subscription sub) async {
    await _repository.update(sub);
    loadSubscriptions();
    await processDueSubscriptions();
  }

  Future<void> deleteSubscription(String id) async {
    await _repository.delete(id);
    loadSubscriptions();
  }

  Future<void> clearAll() async {
    await _repository.clearAll();
    loadSubscriptions();
  }

  Future<void> toggleActive(Subscription sub) async {
    final updated = sub.copyWith(isActive: !sub.isActive);
    await _repository.update(updated);
    loadSubscriptions();
    if (updated.isActive) {
      await processDueSubscriptions();
    }
  }

  /// Belirli bir aboneliğin bir sonraki ödemesine kaç gün kaldığını hesaplar
  int getDaysUntilNextBilling(Subscription sub) {
    return sub.daysUntilNextBilling();
  }

  /// Sıradaki en yakın ödeme
  Subscription? get nextUpcomingSubscription {
    final active = subscriptions.where((s) => s.isActive).toList();
    if (active.isEmpty) return null;

    active.sort(
      (a, b) =>
          getDaysUntilNextBilling(a).compareTo(getDaysUntilNextBilling(b)),
    );
    return active.first;
  }
}
