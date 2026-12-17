import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../app/routes/app_routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import 'package:gelir_gider_takip/widgets/ui/app_surfaces.dart';
import '../../../widgets/transaction_card/transaction_card.dart';
import '../../../widgets/ui/app_motion.dart';
import '../../settings/controllers/settings_controller.dart';
import '../widgets/transaction_filter_sheet.dart';
import '../controllers/transactions_list_controller.dart';

class TransactionsListView extends StatelessWidget {
  const TransactionsListView({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<TransactionsListController>();
    final settingsController = Get.find<SettingsController>();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? AppColors.darkPrimary : AppColors.lightPrimary;
    final secondaryColor = isDark ? AppColors.darkSecondary : AppColors.lightSecondary;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Başlık
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Text(
                      'Tüm İşlemler',
                      style: AppTypography.title1(color: primaryColor),
                    ),
                  ),
                  Obx(() {
                    final count = controller.filteredTransactions.length;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Text(
                        '$count kayıt',
                        style: AppTypography.footnote(color: secondaryColor),
                      ),
                    );
                  }),
                ],
              ),
            ),

          // Arama + cam filtre
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                Expanded(
                  child: AppCard(
                    useOwnLayer: false,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
                    shape: const AppSuperellipse(borderRadius: 14),
                    child: TextField(
                      onChanged: controller.setSearch,
                      style: AppTypography.body(color: primaryColor),
                      decoration: InputDecoration(
                        icon: Icon(CupertinoIcons.search, color: secondaryColor, size: 20),
                        border: InputBorder.none,
                        hintText: 'Başlık, şirket veya not ara...',
                        hintStyle: AppTypography.body(color: secondaryColor.withValues(alpha: 0.6)),
                      ),
                      textCapitalization: TextCapitalization.sentences,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                TransactionFilterButton(
                  controller: controller,
                  primary: primaryColor,
                  secondary: secondaryColor,
                  isDark: isDark,
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
            // Liste
            Expanded(
              child: Obx(() {
                final list = controller.filteredTransactions.toList();
                if (list.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(CupertinoIcons.search, size: 40, color: secondaryColor.withValues(alpha: 0.5)),
                        const SizedBox(height: 10),
                        Text(
                          'Kriterlere uygun işlem bulunamadı',
                          style: AppTypography.subhead(color: secondaryColor),
                        ),
                      ],
                    ),
                  );
                }

                return ListView.builder(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 100),
                  itemCount: list.length,
                  itemBuilder: (context, index) {
                    final tx = list[index];
                    final previous = index == 0 ? null : list[index - 1];
                    final showHeader = previous == null ||
                        previous.date.year != tx.date.year ||
                        previous.date.month != tx.date.month ||
                        previous.date.day != tx.date.day;
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (showHeader)
                          Padding(
                            padding: EdgeInsets.only(
                              top: index == 0 ? 0 : 14,
                              bottom: 6,
                            ),
                            child: Text(
                              _dayLabel(tx.date),
                              style: AppTypography.eyebrow(color: secondaryColor),
                            ),
                          ),
                        AppEntrance(
                          index: index,
                          child: TransactionCard(
                            transaction: tx,
                            onTap: () async {
                              await Get.toNamed(
                                AppRoutes.transactionDetail,
                                arguments: tx,
                              );
                              controller.loadTransactions();
                            },
                            onDelete: () => controller.deleteTransaction(tx.id),
                            currencySymbol:
                                settingsController.currencySymbol.value,
                          ),
                        ),
                      ],
                    );
                  },
                );
              }),
            ),
          ],
        ),
      ),
    );
  }

  /// Gün grubu başlığı: "BUGÜN", "DÜN", "12 KASIM 2026".
  static String _dayLabel(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(date.year, date.month, date.day);
    final diff = today.difference(day).inDays;
    if (diff == 0) return 'Bugün';
    if (diff == 1) return 'Dün';
    const months = [
      'Ocak', 'Şubat', 'Mart', 'Nisan', 'Mayıs', 'Haziran',
      'Temmuz', 'Ağustos', 'Eylül', 'Ekim', 'Kasım', 'Aralık',
    ];
    final month = months[date.month - 1];
    if (date.year == now.year) return '${date.day} $month';
    return '${date.day} $month ${date.year}';
  }
}
