import 'package:get/get.dart';
import '../../data/repositories/logo_repository.dart';
import '../../data/repositories/subscription_repository.dart';
import '../../data/repositories/transaction_repository.dart';
import '../../features/dashboard/controllers/dashboard_controller.dart';
import '../../features/reports/controllers/reports_controller.dart';
import '../../features/settings/controllers/settings_controller.dart';
import '../../features/subscriptions/controllers/subscription_controller.dart';
import '../../features/transactions/controllers/transactions_list_controller.dart';

class InitialBinding extends Bindings {
  @override
  void dependencies() {
    if (!Get.isRegistered<TransactionRepository>()) {
      Get.lazyPut<TransactionRepository>(() => TransactionRepository(), fenix: true);
    }
    if (!Get.isRegistered<SubscriptionRepository>()) {
      Get.lazyPut<SubscriptionRepository>(() => SubscriptionRepository(), fenix: true);
    }
    if (!Get.isRegistered<LogoRepository>()) {
      Get.lazyPut<LogoRepository>(() => LogoRepository(), fenix: true);
    }
    if (!Get.isRegistered<DashboardController>()) {
      Get.lazyPut<DashboardController>(() => DashboardController(), fenix: true);
    }
    if (!Get.isRegistered<TransactionsListController>()) {
      Get.lazyPut<TransactionsListController>(() => TransactionsListController(), fenix: true);
    }
    if (!Get.isRegistered<ReportsController>()) {
      Get.lazyPut<ReportsController>(() => ReportsController(), fenix: true);
    }
    if (!Get.isRegistered<SettingsController>()) {
      Get.lazyPut<SettingsController>(() => SettingsController(), fenix: true);
    }
    if (!Get.isRegistered<SubscriptionController>()) {
      Get.lazyPut<SubscriptionController>(() => SubscriptionController(), fenix: true);
    }
  }
}
