import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/constants/category_icons.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../data/models/subscription.dart';
import '../../../data/models/transaction.dart';
import '../../../widgets/brand_avatar.dart';
import '../../../widgets/dialogs/delete_confirmation_dialog.dart';
import '../../../widgets/glass/animated_glass_background.dart';
import '../../../widgets/ui/app_surfaces.dart';
import '../controllers/subscription_controller.dart';
import '../widgets/add_edit_subscription_sheet.dart';

enum _RecurringFilter { all, income, expense }

class SubscriptionsView extends StatefulWidget {
  const SubscriptionsView({super.key});

  @override
  State<SubscriptionsView> createState() => _SubscriptionsViewState();
}

class _SubscriptionsViewState extends State<SubscriptionsView> {
  _RecurringFilter _filter = _RecurringFilter.all;

  SubscriptionController get _controller =>
      Get.isRegistered<SubscriptionController>()
          ? Get.find<SubscriptionController>()
          : Get.put(SubscriptionController());

  TransactionType get _newType => _filter == _RecurringFilter.income
      ? TransactionType.income
      : TransactionType.expense;

  Future<void> _add() async {
    final created = await AddEditSubscriptionSheet.show(
      context,
      initialType: _newType,
    );
    if (created == null) return;
    await _controller.addSubscription(created);
    _notify(
      'Eklendi',
      created.isIncome
          ? '${created.name} her ayın ${created.billingDay}. günü otomatik gelir olarak eklenecek.'
          : '${created.name} her ayın ${created.billingDay}. günü otomatik gider olarak eklenecek.',
      created.isIncome ? AppColors.darkIncome : AppColors.darkAccent,
    );
  }

  void _notify(String title, String message, Color color) {
    Get.snackbar(
      title,
      message,
      snackPosition: SnackPosition.TOP,
      backgroundColor: color.withValues(alpha: 0.95),
      colorText: Colors.white,
      icon: const Icon(
        CupertinoIcons.check_mark_circled_solid,
        color: Colors.white,
      ),
      margin: const EdgeInsets.all(12),
      borderRadius: 12,
      duration: const Duration(seconds: 3),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = isDark ? AppColors.darkPrimary : AppColors.lightPrimary;
    final secondary = isDark
        ? AppColors.darkSecondary
        : AppColors.lightSecondary;
    final income = isDark ? AppColors.darkIncome : AppColors.lightIncome;
    final expense = isDark ? AppColors.darkExpense : AppColors.lightExpense;
    final accent = isDark ? AppColors.darkAccent : AppColors.lightAccent;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Stack(
        children: [
          const AnimatedGlassBackground(),
          SafeArea(
            bottom: false,
            child: Obx(() {
              final all = _controller.subscriptions;
              final visible = switch (_filter) {
                _RecurringFilter.income => all.where((s) => s.isIncome).toList(),
                _RecurringFilter.expense =>
                  all.where((s) => s.isExpense).toList(),
                _RecurringFilter.all => all,
              };
              final activeCount = all.where((s) => s.isActive).length;
              final net = _controller.totalMonthlyIncome.value -
                  _controller.totalMonthlyExpense.value;

              return CustomScrollView(
                physics: const BouncingScrollPhysics(),
                slivers: [
                  SliverAppBar(
                    backgroundColor: Colors.transparent,
                    elevation: 0,
                    pinned: false,
                    floating: true,
                    leadingWidth: 60,
                    leading: Padding(
                      padding: const EdgeInsets.only(left: 16),
                      child: Center(
                        child: AppIconButton(
                          size: 38,
                          iconSize: 18,
                          icon: Icon(
                            CupertinoIcons.chevron_left,
                            color: primary,
                          ),
                          onPressed: () => Get.back(),
                        ),
                      ),
                    ),
                    title: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        'Düzenli Gelir & Ödemeler',
                        style: AppTypography.title2(color: primary),
                      ),
                    ),
                    actions: [
                      Padding(
                        padding: const EdgeInsets.only(right: 16),
                        child: Center(
                          child: AppIconButton(
                            size: 38,
                            iconSize: 20,
                            icon: Icon(CupertinoIcons.plus, color: accent),
                            onPressed: _add,
                          ),
                        ),
                      ),
                    ],
                  ),

                  // Aylık nakit akışı özeti
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 14),
                      child: AppCard(
                        padding: const EdgeInsets.all(22),
                        shape: const AppSuperellipse(borderRadius: 22),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    'AYLIK DÜZENLİ NAKİT AKIŞI',
                                    style: AppTypography.caption(color: secondary)
                                        .copyWith(
                                      letterSpacing: 1,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: accent.withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    '$activeCount aktif',
                                    style: AppTypography.caption(color: accent)
                                        .copyWith(fontWeight: FontWeight.w700),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(
                                CurrencyFormatter.format(net),
                                style: AppTypography.largeTitle(color: primary)
                                    .copyWith(
                                  fontSize: 38,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.8,
                                  color: net >= 0 ? primary : expense,
                                ),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              net >= 0
                                  ? 'Her ay düzenli olarak elinize geçen net tutar'
                                  : 'Düzenli giderleriniz gelirinizi aşıyor',
                              style: AppTypography.caption(color: secondary),
                            ),
                            const SizedBox(height: 18),
                            Row(
                              children: [
                                Expanded(
                                  child: _Metric(
                                    label: 'Aylık Gelir',
                                    value: CurrencyFormatter.format(
                                      _controller.totalMonthlyIncome.value,
                                    ),
                                    color: income,
                                    icon: CupertinoIcons.arrow_down_left,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: _Metric(
                                    label: 'Aylık Gider',
                                    value: CurrencyFormatter.format(
                                      _controller.totalMonthlyExpense.value,
                                    ),
                                    color: expense,
                                    icon: CupertinoIcons.arrow_up_right,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                  // Filtre
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                      child: SizedBox(
                        height: 40,
                        child: AppSegmentedControl(
                          segments: const [
                            AppSegment(label: 'Tümü'),
                            AppSegment(label: 'Gelirler'),
                            AppSegment(label: 'Giderler'),
                          ],
                          selectedIndex: _filter.index,
                          onSegmentSelected: (index) => setState(
                            () => _filter = _RecurringFilter.values[index],
                          ),
                        ),
                      ),
                    ),
                  ),

                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              _filter == _RecurringFilter.income
                                  ? 'Düzenli Gelirler'
                                  : _filter == _RecurringFilter.expense
                                      ? 'Düzenli Giderler'
                                      : 'Tüm Düzenli İşlemler',
                              style: AppTypography.title2(color: primary),
                            ),
                          ),
                          Text(
                            '${visible.length} kayıt',
                            style: AppTypography.caption(color: secondary)
                                .copyWith(fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                    ),
                  ),

                  if (visible.isEmpty)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: AppCard(
                          padding: const EdgeInsets.all(30),
                          shape: const AppSuperellipse(borderRadius: 22),
                          child: Column(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(18),
                                decoration: BoxDecoration(
                                  color: accent.withValues(alpha: 0.12),
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  _filter == _RecurringFilter.income
                                      ? CupertinoIcons.briefcase_fill
                                      : CupertinoIcons.repeat,
                                  size: 38,
                                  color: accent,
                                ),
                              ),
                              const SizedBox(height: 16),
                              Text(
                                _filter == _RecurringFilter.income
                                    ? 'Henüz Düzenli Gelir Yok'
                                    : 'Henüz Düzenli Ödeme Yok',
                                textAlign: TextAlign.center,
                                style: AppTypography.headline(color: primary),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                _filter == _RecurringFilter.income
                                    ? 'Maaş veya kira gelirinizi ekleyin; her ay belirlediğiniz günde otomatik olarak gelir kaydı oluşsun.'
                                    : 'Netflix, Spotify, kira veya faturalarınızı ekleyin; her ay belirlediğiniz günde otomatik gider kaydı oluşsun.',
                                textAlign: TextAlign.center,
                                style: AppTypography.subhead(color: secondary),
                              ),
                              const SizedBox(height: 20),
                              AppButton.custom(
                                onTap: _add,
                                color: accent,
                                shape: const AppSuperellipse(borderRadius: 14),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 20,
                                    vertical: 12,
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(
                                        CupertinoIcons.add,
                                        size: 18,
                                        color: Colors.white,
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        _filter == _RecurringFilter.income
                                            ? 'Gelir Ekle'
                                            : 'Ödeme Ekle',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 15,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    )
                  else
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 110),
                      sliver: SliverList(
                        delegate: SliverChildBuilderDelegate(
                          (context, index) => _RecurringCard(
                            subscription: visible[index],
                            controller: _controller,
                            isDark: isDark,
                            primary: primary,
                            secondary: secondary,
                            income: income,
                            expense: expense,
                            accent: accent,
                            onEdit: () => _edit(visible[index]),
                            onDelete: () => _delete(visible[index]),
                          ),
                          childCount: visible.length,
                        ),
                      ),
                    ),
                ],
              );
            }),
          ),
        ],
      ),
    );
  }

  Future<void> _edit(Subscription sub) async {
    final updated = await AddEditSubscriptionSheet.show(
      context,
      subscription: sub,
    );
    if (updated == null) return;
    await _controller.updateSubscription(updated);
    _notify('Güncellendi', '${updated.name} bilgileri güncellendi.', AppColors.darkAccent);
  }

  Future<void> _delete(Subscription sub) async {
    final confirmed = await DeleteConfirmationDialog.showConfirmation(
      context,
      title: '${sub.name} Silinsin mi?',
      message: sub.isIncome
          ? 'Bu düzenli gelir silinecek ve artık her ay otomatik gelir oluşturulmayacaktır. Geçmiş işlemleriniz korunur.'
          : 'Bu abonelik silinecek ve artık her ay otomatik harcama oluşturulmayacaktır. Geçmiş işlemleriniz korunur.',
      itemBadge: '${sub.name} • ${CurrencyFormatter.format(sub.amount)}',
    );
    if (!confirmed) return;
    await _controller.deleteSubscription(sub.id);
    Get.snackbar(
      'Silindi',
      '${sub.name} kaydı silindi.',
      snackPosition: SnackPosition.TOP,
      backgroundColor: AppColors.darkExpense.withValues(alpha: 0.95),
      colorText: Colors.white,
      margin: const EdgeInsets.all(12),
      borderRadius: 12,
      duration: const Duration(seconds: 3),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({
    required this.label,
    required this.value,
    required this.color,
    required this.icon,
  });

  final String label;
  final String value;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final secondary = isDark ? AppColors.darkSecondary : AppColors.lightSecondary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: AppTypography.caption(color: secondary)),
                const SizedBox(height: 2),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    value,
                    style: AppTypography.headline(color: color).copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RecurringCard extends StatelessWidget {
  const _RecurringCard({
    required this.subscription,
    required this.controller,
    required this.isDark,
    required this.primary,
    required this.secondary,
    required this.income,
    required this.expense,
    required this.accent,
    required this.onEdit,
    required this.onDelete,
  });

  final Subscription subscription;
  final SubscriptionController controller;
  final bool isDark;
  final Color primary;
  final Color secondary;
  final Color income;
  final Color expense;
  final Color accent;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final sub = subscription;
    final cat = CategoryConstants.findById(sub.categoryId);
    final daysUntil = controller.getDaysUntilNextBilling(sub);
    final tone = sub.isIncome ? income : expense;
    final dayLabel = sub.isIncome ? 'Yatış' : 'Ödeme';

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AppCard(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        shape: const AppSuperellipse(borderRadius: 16),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: tone.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(12),
              ),
              child: BrandAvatar(
                companyName: sub.companyName,
                title: sub.name,
                categoryIcon: cat.icon,
                categoryColor: cat.color,
                size: 40,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          sub.name,
                          style: AppTypography.headline(color: primary).copyWith(
                            fontSize: 16,
                            decoration:
                                sub.isActive ? null : TextDecoration.lineThrough,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: tone.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(5),
                        ),
                        child: Text(
                          sub.isIncome ? 'Gelir' : 'Gider',
                          style: AppTypography.caption(color: tone).copyWith(
                            fontSize: 9,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  if (sub.isInstallment) ...[
                    Text(
                      sub.isCompleted
                          ? 'Taksit tamamlandı (${sub.installmentCount}/${sub.installmentCount})'
                          : 'Taksit ${sub.installmentsPaid}/${sub.installmentCount} ödendi',
                      style: AppTypography.caption(color: secondary),
                    ),
                    const SizedBox(height: 2),
                  ],
                  Text(
                    sub.isCompleted
                        ? 'Yeni kayıt oluşmayacak'
                        : !sub.isActive
                        ? 'Her ayın ${sub.billingDay}. günü • Duraklatıldı'
                        : 'Her ayın ${sub.billingDay}. günü • $dayLabel '
                            '${daysUntil == 0 ? 'bugün' : '$daysUntil gün sonra'}',
                    style: AppTypography.caption(
                      color: daysUntil <= 3 && sub.isActive ? tone : secondary,
                    ).copyWith(
                      fontWeight: daysUntil <= 3 && sub.isActive
                          ? FontWeight.w700
                          : FontWeight.normal,
                    ),
                    maxLines: 2,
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
                  '${sub.isIncome ? '+' : '-'}${CurrencyFormatter.format(sub.amount)}',
                  style: AppTypography.headline(
                    color: sub.isActive ? tone : secondary,
                  ).copyWith(fontSize: 15, fontWeight: FontWeight.w700),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Transform.scale(
                      scale: 0.72,
                      child: Switch.adaptive(
                        value: sub.isActive,
                        activeTrackColor: tone,
                        onChanged: (_) => controller.toggleActive(sub),
                      ),
                    ),
                    PopupMenuButton<String>(
                      icon: Icon(
                        CupertinoIcons.ellipsis_vertical,
                        size: 16,
                        color: secondary,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      color: isDark
                          ? AppColors.darkSurface
                          : AppColors.lightSurface,
                      onSelected: (value) {
                        if (value == 'edit') onEdit();
                        if (value == 'delete') onDelete();
                      },
                      itemBuilder: (_) => [
                        PopupMenuItem(
                          value: 'edit',
                          child: Row(
                            children: [
                              Icon(CupertinoIcons.pencil, size: 16, color: primary),
                              const SizedBox(width: 8),
                              Text('Düzenle', style: TextStyle(color: primary)),
                            ],
                          ),
                        ),
                        PopupMenuItem(
                          value: 'delete',
                          child: Row(
                            children: [
                              Icon(
                                CupertinoIcons.trash,
                                size: 16,
                                color: AppColors.darkExpense,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                'Sil',
                                style: TextStyle(color: AppColors.darkExpense),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
