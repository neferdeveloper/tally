import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import '../../budgets/widgets/budget_card.dart';
import '../../../app/routes/app_routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../../data/models/transaction.dart';
import '../../../widgets/transaction_card/transaction_card.dart';
import '../../../widgets/ui/app_motion.dart';
import '../../../widgets/ui/section_header.dart';
import '../controllers/dashboard_controller.dart';
import '../widgets/category_strip.dart';
import '../widgets/hero_glass_card.dart';
import '../widgets/period_segmented_control.dart';
import '../widgets/typewriter_greeting.dart';
import '../../home/controllers/home_shell_controller.dart';
import '../../settings/controllers/settings_controller.dart';
import '../../subscriptions/widgets/recurring_summary_card.dart';
import '../../wrapped/widgets/wrapped_entry_card.dart';

class DashboardView extends StatelessWidget {
  const DashboardView({super.key});

  Future<void> _openEntry(String route, DashboardController controller) async {
    await Get.toNamed(route);
    if (!controller.isClosed) controller.loadData();
  }

  @override
  Widget build(BuildContext context) {
    final controller = Get.isRegistered<DashboardController>()
        ? Get.find<DashboardController>()
        : Get.put(DashboardController());
    final settingsController = Get.isRegistered<SettingsController>()
        ? Get.find<SettingsController>()
        : Get.put(SettingsController());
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
        child: RefreshIndicator(
          onRefresh: () async => controller.checkSubscriptions(),
          color: isDark ? AppColors.darkPrimary : AppColors.lightAccent,
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              // Üst Başlık Barı & Dönem Seçici
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Obx(() {
                        final name = settingsController.userName.value.trim();
                        return Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  TypewriterGreeting(
                                    name: name,
                                    fontSize: 27,
                                    color: primaryColor,
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    DateFormat(
                                      'd MMMM yyyy, EEEE',
                                      'tr_TR',
                                    ).format(controller.today.value),
                                    style: AppTypography.footnote(
                                      color: secondaryColor,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (name.isNotEmpty) ...[
                              const SizedBox(width: 12),
                              ExcludeSemantics(
                                child: CircleAvatar(
                                  radius: 21,
                                  backgroundColor: AppColors.accentOf(
                                    isDark,
                                  ).withValues(alpha: .13),
                                  child: Text(
                                    name.characters.first
                                        .replaceAll('i', 'İ')
                                        .toUpperCase(),
                                    style: AppTypography.headline(
                                      color: primaryColor,
                                    ),
                                    textScaler: TextScaler.noScaling,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        );
                      }),
                      const SizedBox(height: 16),

                      // Gün / Hafta / Ay / Yıl Filtresi
                      Obx(
                        () => PeriodSegmentedControl(
                          selected: controller.selectedPeriod.value,
                          onSelected: controller.setPeriod,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Aralık ve Ocak'ta yıllık özet daveti
              const SliverToBoxAdapter(child: WrappedSeasonBanner()),

              // Özet Bakiye & Gelir-Gider Hero Kartı
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 8,
                  ),
                  child: Obx(
                    () => HeroGlassCard(
                      periodTitle: controller.periodTitle.value,
                      daysRemaining: controller.daysRemaining.value,
                      balance: controller.balance.value,
                      income: controller.income.value,
                      expense: controller.expense.value,
                      currencySymbol: settingsController.currencySymbol.value,
                    ),
                  ),
                ),
              ),

              // Ana eylemler ilk ekranda; + menüsü diğer sekmelerde de kullanılabilir.
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 6, 20, 2),
                  child: _EntryActions(
                    onScan: () => _openEntry(AppRoutes.scanReceipt, controller),
                    onManual: () =>
                        _openEntry(AppRoutes.addTransaction, controller),
                  ),
                ),
              ),

              // Kategori dağılımı şeridi
              SliverToBoxAdapter(
                child: Obx(() {
                  final list = controller.transactions.toList();
                  final total = list
                      .where((tx) => tx.type == TransactionType.expense)
                      .fold<double>(0, (sum, tx) => sum + tx.amount);
                  if (total <= 0) return const SizedBox.shrink();
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      CategoryStripHeader(
                        total: total,
                        symbol: settingsController.currencySymbol.value,
                        onSeeAll: () {
                          if (Get.isRegistered<HomeShellController>()) {
                            Get.find<HomeShellController>().showReports();
                          }
                        },
                      ),
                      CategoryStrip(
                        transactions: list,
                        symbol: settingsController.currencySymbol.value,
                        onTap: () {
                          if (Get.isRegistered<HomeShellController>()) {
                            Get.find<HomeShellController>().showReports();
                          }
                        },
                      ),
                    ],
                  );
                }),
              ),

              const SliverToBoxAdapter(child: BudgetCard()),

              // Düzenli gelir & ödemeler özeti
              const SliverToBoxAdapter(child: RecurringSummaryCard()),

              // "Son İşlemler" Başlığı
              SliverToBoxAdapter(
                child: SectionHeader(
                  title: 'Son İşlemler',
                  action: 'Tümünü gör',
                  onAction: () {
                    if (Get.isRegistered<HomeShellController>()) {
                      Get.find<HomeShellController>().showTransactions();
                    }
                  },
                  padding: const EdgeInsets.fromLTRB(20, 20, 12, 6),
                ),
              ),

              // İşlem Listesi veya Boş Durum
              Obx(() {
                final txList = controller.transactions.take(10).toList();
                if (txList.isEmpty) {
                  return SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 24, 20, 140),
                      child: Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              CupertinoIcons.tray,
                              size: 36,
                              color: secondaryColor,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'Bu dönemde kayıtlı işlem yok',
                              textAlign: TextAlign.center,
                              style: AppTypography.subhead(
                                color: secondaryColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }

                return SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 120),
                  sliver: SliverList(
                    delegate: SliverChildBuilderDelegate((context, index) {
                      final tx = txList[index];
                      return AppEntrance(
                        index: index,
                        child: TransactionCard(
                          transaction: tx,
                          onTap: () async {
                            await Get.toNamed(
                              AppRoutes.transactionDetail,
                              arguments: tx,
                            );
                            controller.loadData();
                          },
                          onDelete: () {
                            controller.deleteTransaction(tx.id);
                          },
                          currencySymbol:
                              settingsController.currencySymbol.value,
                        ),
                      );
                    }, childCount: txList.length),
                  ),
                );
              }),
            ],
          ),
        ),
      ),
    );
  }
}

class _EntryActions extends StatelessWidget {
  const _EntryActions({required this.onScan, required this.onManual});

  final VoidCallback onScan;
  final VoidCallback onManual;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final onScanColor = dark
        ? AppColors.darkBackground
        : AppColors.lightSurface;
    final onManualColor = AppColors.primaryOf(dark);
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(15),
    );
    const padding = EdgeInsets.symmetric(horizontal: 12, vertical: 13);
    const target = Size(0, 52);
    final scan = FilledButton.icon(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.actionOf(dark),
        foregroundColor: onScanColor,
        minimumSize: target,
        padding: padding,
        shape: shape,
        textStyle: AppTypography.subhead(
          color: onScanColor,
        ).copyWith(fontWeight: FontWeight.w600),
      ),
      onPressed: onScan,
      icon: const Icon(CupertinoIcons.camera_viewfinder, size: 21),
      label: const Text('Fatura tara', textAlign: TextAlign.center),
    );
    final manual = FilledButton.tonalIcon(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.surfaceVariantOf(dark),
        foregroundColor: onManualColor,
        minimumSize: target,
        padding: padding,
        shape: shape,
        textStyle: AppTypography.subhead(
          color: onManualColor,
        ).copyWith(fontWeight: FontWeight.w600),
      ),
      onPressed: onManual,
      icon: const Icon(CupertinoIcons.add, size: 20),
      label: const Text('İşlem ekle', textAlign: TextAlign.center),
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final fontSize = MediaQuery.textScalerOf(context).scale(15);
        if (constraints.maxWidth < 120 + 11 * fontSize) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [scan, const SizedBox(height: 10), manual],
          );
        }
        return Row(
          children: [
            Expanded(child: scan),
            const SizedBox(width: 10),
            Expanded(child: manual),
          ],
        );
      },
    );
  }
}
