import 'package:get/get.dart';
import '../../features/budgets/views/budgets_view.dart';
import '../../features/home/views/home_shell_view.dart';
import '../../features/reports/views/detailed_chart_inspection_view.dart';
import '../../features/scan/views/scan_view.dart';
import '../../features/settings/views/companies_view.dart';
import '../../features/subscriptions/views/subscriptions_view.dart';
import '../../features/transactions/views/add_transaction_view.dart';
import '../../features/transactions/views/transaction_detail_view.dart';
import '../../features/wrapped/views/wrapped_view.dart';
import 'app_routes.dart';

abstract final class AppPages {
  static const initial = AppRoutes.home;

  static final routes = [
    GetPage(
      name: AppRoutes.wrapped,
      page: () => const WrappedView(),
      transition: Transition.downToUp,
    ),
    GetPage(
      name: AppRoutes.home,
      page: () => const HomeShellView(),
      transition: Transition.fadeIn,
    ),
    GetPage(
      name: AppRoutes.addTransaction,
      page: () => const AddTransactionView(),
      transition: Transition.cupertino,
    ),
    GetPage(
      name: AppRoutes.transactionDetail,
      page: () => const TransactionDetailView(),
      transition: Transition.cupertino,
    ),
    GetPage(
      name: AppRoutes.scanReceipt,
      page: () => const ScanView(),
      transition: Transition.cupertino,
    ),
    GetPage(
      name: AppRoutes.detailedChart,
      page: () => const DetailedChartInspectionView(),
      transition: Transition.cupertino,
    ),
    GetPage(
      name: AppRoutes.subscriptions,
      page: () => const SubscriptionsView(),
      transition: Transition.cupertino,
    ),
    GetPage(
      name: AppRoutes.companies,
      page: () => const CompaniesView(),
      transition: Transition.cupertino,
    ),
    GetPage(
      name: AppRoutes.budgets,
      page: () => const BudgetsView(),
      transition: Transition.cupertino,
    ),
  ];
}
