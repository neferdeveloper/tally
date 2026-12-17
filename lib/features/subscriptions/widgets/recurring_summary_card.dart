import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../app/routes/app_routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../widgets/ui/app_surfaces.dart';
import '../controllers/subscription_controller.dart';

/// Özet ekranında düzenli gelir/giderleri görünür kılan kompakt kart.
class RecurringSummaryCard extends StatelessWidget {
  const RecurringSummaryCard({super.key});

  @override
  Widget build(BuildContext context) {
    if (!Get.isRegistered<SubscriptionController>()) {
      return const SizedBox.shrink();
    }
    final controller = Get.find<SubscriptionController>();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = isDark ? AppColors.darkPrimary : AppColors.lightPrimary;
    final secondary = isDark ? AppColors.darkSecondary : AppColors.lightSecondary;
    final income = isDark ? AppColors.darkIncome : AppColors.lightIncome;
    final expense = isDark ? AppColors.darkExpense : AppColors.lightExpense;
    final accent = isDark ? AppColors.darkAccent : AppColors.lightAccent;

    return Obx(() {
      final subs = controller.subscriptions;
      final active = subs.where((s) => s.isActive).toList();
      final next = controller.nextUpcomingSubscription;

      return Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 4),
        child: InkWell(
          onTap: () => Get.toNamed(AppRoutes.subscriptions),
          borderRadius: BorderRadius.circular(18),
          child: AppCard(
            padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
            shape: const AppSuperellipse(borderRadius: 18),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Icon(CupertinoIcons.repeat, size: 19, color: accent),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Düzenli Gelir & Ödemeler',
                        style: AppTypography.headline(color: primary).copyWith(
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        active.isEmpty
                            ? 'Maaş, kira veya abonelik ekleyin'
                            : next == null
                                ? '${active.length} aktif kayıt'
                                : 'Sıradaki: ${next.name} • '
                                    '${controller.getDaysUntilNextBilling(next)} gün',
                        style: AppTypography.caption(color: secondary),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '+${CurrencyFormatter.format(controller.totalMonthlyIncome.value)}',
                      style: AppTypography.caption(color: income).copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '-${CurrencyFormatter.format(controller.totalMonthlyExpense.value)}',
                      style: AppTypography.caption(color: expense).copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                const SizedBox(width: 4),
                Icon(CupertinoIcons.chevron_right, size: 16, color: secondary),
              ],
            ),
          ),
        ),
      );
    });
  }
}
