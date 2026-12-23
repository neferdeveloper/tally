import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../app/routes/app_routes.dart';
import '../../../data/models/transaction.dart';
import '../../../data/repositories/transaction_repository.dart';
import '../../../widgets/ui/app_surfaces.dart';
import '../../../widgets/ui/section_header.dart';
import '../../dashboard/controllers/dashboard_controller.dart';
import '../../settings/controllers/settings_controller.dart';
import '../models/budget_status.dart';
import 'budget_progress.dart';

/// Özet ekranındaki bu ayın bütçeleri. Limit tanımlanmadıysa yer kaplamaz.
class BudgetCard extends StatelessWidget {
  const BudgetCard({super.key});

  static const int _visible = 3;

  @override
  Widget build(BuildContext context) {
    final settings = Get.find<SettingsController>();
    final dashboard = Get.find<DashboardController>();
    return Obx(() {
      // Kayıt eklenince veya silinince yeniden hesaplanır.
      dashboard.transactions.length;
      final limits = Map<String, double>.of(settings.budgets);
      if (limits.isEmpty) return const SizedBox.shrink();

      final now = DateTime.now();
      final List<Transaction> month = Get.find<TransactionRepository>()
          .getByDateRange(
            DateTime(now.year, now.month),
            DateTime(now.year, now.month + 1, 0, 23, 59, 59, 999, 999),
          );
      final statuses = BudgetStatus.forMonth(limits, month, now);

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeader(
            title: 'Bu Ayın Bütçesi',
            action: 'Düzenle',
            onAction: () => Get.toNamed(AppRoutes.budgets),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: AppCard(
              useOwnLayer: false,
              padding: const EdgeInsets.all(16),
              shape: const AppSuperellipse(borderRadius: 16),
              child: Column(
                children: [
                  for (final (i, status) in statuses.take(_visible).indexed) ...[
                    if (i > 0) const SizedBox(height: 16),
                    BudgetProgress(
                      status: status,
                      symbol: settings.currencySymbol.value,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      );
    });
  }
}
