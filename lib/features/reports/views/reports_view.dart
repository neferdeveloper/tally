import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:gelir_gider_takip/widgets/ui/app_surfaces.dart';
import '../../../app/routes/app_routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../widgets/surface_card.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/utils/date_helpers.dart';
import '../widgets/report_category_transactions.dart';
import '../../dashboard/widgets/period_segmented_control.dart';
import '../../settings/controllers/settings_controller.dart';
import '../controllers/reports_controller.dart';
import '../widgets/category_pie_chart.dart';
import '../widgets/company_spend_chart.dart';
import '../widgets/income_expense_bar_chart.dart';
import '../widgets/summary_cards.dart';

import '../widgets/trend_line_chart.dart';
import '../../wrapped/widgets/wrapped_entry_card.dart';

class ReportsView extends StatelessWidget {
  const ReportsView({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<ReportsController>();
    final settings = Get.find<SettingsController>();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark
        ? AppColors.darkPrimary
        : AppColors.lightPrimary;
    final secondaryColor = isDark
        ? AppColors.darkSecondary
        : AppColors.lightSecondary;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        bottom: false,
        child: ListView(
          key: const PageStorageKey('reports-scroll'),
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 120),
          children: [
            // Üst Başlık
            Text(
              'Raporlar & Analiz',
              style: AppTypography.largeTitle(color: primaryColor),
            ),
            const SizedBox(height: 16),

            // Dönem Seçici (GlassSegmentedControl)
            Center(
              child: Obx(
                () => PeriodSegmentedControl(
                  selected: controller.selectedPeriod.value,
                  onSelected: controller.setPeriod,
                ),
              ),
            ),
            const SizedBox(height: 12),

            // Dönem Gezinme Barı (< Mart 2026 >) - GlassIconButton ile
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                AppIconButton(
                  useOwnLayer: false,
                  size: 48,
                  iconSize: 18,
                  icon: const Icon(CupertinoIcons.chevron_left),
                  onPressed: controller.previousPeriod,
                ),
                Expanded(
                  child: Obx(
                    () => Text(
                      controller.periodTitle.value,
                      textAlign: TextAlign.center,
                      style: AppTypography.headline(color: primaryColor),
                    ),
                  ),
                ),
                AppIconButton(
                  useOwnLayer: false,
                  size: 48,
                  iconSize: 18,
                  icon: const Icon(CupertinoIcons.chevron_right),
                  onPressed: controller.nextPeriod,
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Yıl görünümünde o yılın hikâye biçimli özeti
            Obx(() {
              final show =
                  controller.selectedPeriod.value == PeriodType.yearly &&
                  controller.periodTransactions.isNotEmpty &&
                  controller.anchorDate.value.year <= DateTime.now().year;
              if (!show) return const SizedBox.shrink();
              return Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: WrappedEntryCard(year: controller.anchorDate.value.year),
              );
            }),

            // Kullanıcının Talebi: Dönem Özeti (Şu aylık şu gelir, şu gider, net bakiye)
            Obx(() {
              final income = controller.totalIncome.value;
              final expense = controller.totalExpense.value;
              final net = income - expense;
              final isNetPositive = net >= 0;
              final symbol = settings.currencySymbol.value;

              return SurfaceCard(
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 16,
                ),
                borderRadius: 20,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          CupertinoIcons.calendar,
                          size: 16,
                          color: isDark
                              ? AppColors.darkAccent
                              : AppColors.lightAccent,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            '${controller.periodTitle.value} Özeti',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.subhead(
                              color: primaryColor,
                            ).copyWith(fontWeight: FontWeight.w600),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color:
                                (isNetPositive
                                        ? AppColors.incomeOf(isDark)
                                        : AppColors.expenseOf(isDark))
                                    .withValues(alpha: isDark ? 0.22 : 0.12),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            'Net: ${isNetPositive ? '+' : ''}${CurrencyFormatter.format(net, symbol: symbol)}',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: isNetPositive
                                  ? AppColors.incomeOf(isDark)
                                  : AppColors.expenseOf(isDark),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        // Toplam Gelir
                        Expanded(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: (isDark ? Colors.white : Colors.black)
                                  .withValues(alpha: 0.04),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      width: 20,
                                      height: 20,
                                      decoration: BoxDecoration(
                                        color: AppColors.incomeOf(isDark).withValues(
                                          alpha: 0.16,
                                        ),
                                        shape: BoxShape.circle,
                                      ),
                                      child: Icon(
                                        CupertinoIcons.arrow_down_left,
                                        size: 11,
                                        color: AppColors.incomeOf(isDark),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        'Toplam Gelir',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppTypography.caption(
                                          color: secondaryColor,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerLeft,
                                  child: Text(
                                    '+${CurrencyFormatter.format(income, symbol: symbol)}',
                                    style: AppTypography.headline(
                                      color: AppColors.incomeOf(isDark),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        // Toplam Gider
                        Expanded(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: (isDark ? Colors.white : Colors.black)
                                  .withValues(alpha: 0.04),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      width: 20,
                                      height: 20,
                                      decoration: BoxDecoration(
                                        color: AppColors.expenseOf(isDark)
                                            .withValues(alpha: 0.16),
                                        shape: BoxShape.circle,
                                      ),
                                      child: Icon(
                                        CupertinoIcons.arrow_up_right,
                                        size: 11,
                                        color: AppColors.expenseOf(isDark),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        'Toplam Gider',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppTypography.caption(
                                          color: secondaryColor,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerLeft,
                                  child: Text(
                                    '-${CurrencyFormatter.format(expense, symbol: symbol)}',
                                    style: AppTypography.headline(
                                      color: AppColors.expenseOf(isDark),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            }),
            const SizedBox(height: 16),

            // Özet Kartları (GlassCard)
            Obx(
              () => ReportSummaryCards(
                topCategory: controller.topCategoryName.value,
                topCategoryAmount: controller.topCategoryAmount.value,
                mostFrequentCompany: controller.mostFrequentCompany.value,
                mostFrequentCompanyLogo:
                    controller.mostFrequentCompanyLogo.value,
                percentChange: controller.percentChangeVsPrev.value,
                dailyAverage: controller.dailyAverage.value,
              ),
            ),
            const SizedBox(height: 24),

            // Grafik 1: Gelir / Gider Bar Grafiği (GlassCard)
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Gelir & Gider Dağılımı',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.title2(color: primaryColor),
                  ),
                ),
                const SizedBox(width: 8),
                AppButton.custom(
                  useOwnLayer: false,
                  shape: const AppSuperellipse(borderRadius: 10),
                  onTap: () =>
                      Get.toNamed(AppRoutes.detailedChart, arguments: 'bar'),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          CupertinoIcons.arrow_up_right_square,
                          size: 13,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'Büyüt',
                          style: AppTypography.caption(color: primaryColor),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            GestureDetector(
              onTap: () =>
                  Get.toNamed(AppRoutes.detailedChart, arguments: 'bar'),
              child: SurfaceCard(
                padding: const EdgeInsets.all(16),
                borderRadius: 18,
                child: Obx(
                  () =>
                      IncomeExpenseBarChart(data: controller.barData.toList()),
                ),
              ),
            ),
            const SizedBox(height: 24),

            // Grafik 2: Kategori Dağılımı (PieChart) + İnteraktif Kategori Filtresi (GlassCard)
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    'Kategori Dağılımı',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.title2(color: primaryColor),
                  ),
                ),
                const SizedBox(width: 8),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Obx(() {
                      if (controller.selectedCategoryId.value == null) {
                        return const SizedBox.shrink();
                      }
                      return Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: AppButton.custom(
                          useOwnLayer: false,
                          shape: const AppSuperellipse(
                            borderRadius: 10,
                          ),
                          onTap: () => controller.selectCategory(null),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 6,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  CupertinoIcons.clear_circled,
                                  size: 13,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  'Tümü',
                                  style: AppTypography.caption(
                                    color: primaryColor,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }),
                    AppButton.custom(
                      useOwnLayer: false,
                      shape: const AppSuperellipse(borderRadius: 10),
                      onTap: () => Get.toNamed(
                        AppRoutes.detailedChart,
                        arguments: 'pie',
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              CupertinoIcons.arrow_up_right_square,
                              size: 13,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              'Büyüt',
                              style: AppTypography.caption(color: primaryColor),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 12),
            SurfaceCard(
              padding: const EdgeInsets.all(16),
              borderRadius: 18,
              child: Column(
                children: [
                  Obx(
                    () => CategoryPieChart(
                      data: controller.pieData.toList(),
                      totalExpense: controller.totalExpense.value,
                      selectedCategoryId: controller.selectedCategoryId.value,
                      onCategoryTap: controller.selectCategory,
                      selectedCategoryDetails:
                          controller.selectedCategoryId.value == null
                          ? null
                          : ReportCategoryTransactions(
                              key: ValueKey(
                                controller.selectedCategoryId.value,
                              ),
                              categoryId: controller.selectedCategoryId.value!,
                              transactions: controller
                                  .selectedCategoryTransactions
                                  .toList(),
                              total: controller.selectedCategoryTotal.value,
                              currencySymbol: settings.currencySymbol.value,
                              onOpen: (tx) async {
                                await Get.toNamed(
                                  AppRoutes.transactionDetail,
                                  arguments: tx,
                                );
                              },
                              onDelete: controller.deleteTransactionFromReport,
                            ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            Text(
              'Şirketlere Göre Harcama',
              style: AppTypography.title2(color: primaryColor),
            ),
            const SizedBox(height: 12),
            SurfaceCard(
              padding: const EdgeInsets.all(16),
              borderRadius: 18,
              child: Obx(
                () => CompanySpendChart(data: controller.companyData.toList()),
              ),
            ),
            const SizedBox(height: 24),

            // Grafik 3: Gelişmiş Gelir / Gider Trend Çizgisi (GlassCard)
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Gelir & Gider Trendi',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.title2(color: primaryColor),
                  ),
                ),
                const SizedBox(width: 8),
                AppButton.custom(
                  useOwnLayer: false,
                  shape: const AppSuperellipse(borderRadius: 10),
                  onTap: () =>
                      Get.toNamed(AppRoutes.detailedChart, arguments: 'trend'),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          CupertinoIcons.arrow_up_right_square,
                          size: 13,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'Büyüt',
                          style: AppTypography.caption(color: primaryColor),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            GestureDetector(
              onTap: () =>
                  Get.toNamed(AppRoutes.detailedChart, arguments: 'trend'),
              child: SurfaceCard(
                padding: const EdgeInsets.all(16),
                borderRadius: 18,
                child: Obx(
                  () => TrendLineChart(data: controller.trendData.toList()),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
