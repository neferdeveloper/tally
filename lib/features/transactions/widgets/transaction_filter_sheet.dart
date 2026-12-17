import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:gelir_gider_takip/widgets/ui/app_surfaces.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/constants/category_icons.dart';
import '../../../data/models/transaction.dart';
import '../controllers/transactions_list_controller.dart';

/// Arama kutusunun yanındaki cam filtre düğmesi.
class TransactionFilterButton extends StatelessWidget {
  final TransactionsListController controller;
  final Color primary;
  final Color secondary;
  final bool isDark;

  const TransactionFilterButton({
    super.key,
    required this.controller,
    required this.primary,
    required this.secondary,
    required this.isDark,
  });

  int _activeCount() {
    var count = 0;
    if (controller.selectedType.value != null) count++;
    if (controller.selectedCategory.value.isNotEmpty) count++;
    if (controller.dateMode.value != DateFilterMode.all) count++;
    return count;
  }

  Future<void> _open(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => TransactionFilterSheet(
        controller: controller,
        primary: primary,
        secondary: secondary,
        isDark: isDark,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final count = _activeCount();
      return AppButton.custom(
        useOwnLayer: false,
        shape: const AppSuperellipse(borderRadius: 14),
        onTap: () => _open(context),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(CupertinoIcons.slider_horizontal_3, size: 18, color: secondary),
              const SizedBox(width: 6),
              Text('Filtre', style: AppTypography.subhead(color: primary)),
              if (count > 0) ...[
                const SizedBox(width: 6),
                Container(
                  width: 18,
                  height: 18,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: isDark ? AppColors.darkAccent : AppColors.lightAccent,
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    '$count',
                    style: AppTypography.caption(color: Colors.white).copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ],
          ),
        ),
      );
    });
  }
}

class TransactionFilterSheet extends StatelessWidget {
  final TransactionsListController controller;
  final Color primary;
  final Color secondary;
  final bool isDark;

  const TransactionFilterSheet({
    super.key,
    required this.controller,
    required this.primary,
    required this.secondary,
    required this.isDark,
  });

  static const _dateLabels = ['Tümü', 'Gün', 'Ay', 'Yıl'];

  String _dateLabel(DateFilterMode mode, DateTime date) {
    switch (mode) {
      case DateFilterMode.all:
        return '';
      case DateFilterMode.day:
        return DateFormat('d MMMM yyyy', 'tr_TR').format(date);
      case DateFilterMode.month:
        return DateFormat('MMMM yyyy', 'tr_TR').format(date);
      case DateFilterMode.year:
        return DateFormat('yyyy', 'tr_TR').format(date);
    }
  }

  Future<void> _pickDate(BuildContext context, DateTime current) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: DateTime(2015),
      lastDate: DateTime(2100),
      locale: const Locale('tr', 'TR'),
    );
    if (picked != null) controller.setAnchorDate(picked);
  }

  void _clear() {
    controller.setType(null);
    controller.setDateMode(DateFilterMode.all);
    if (controller.selectedCategory.value.isNotEmpty) {
      controller.setCategory(controller.selectedCategory.value);
    }
  }

  @override
  Widget build(BuildContext context) {
    final surface = isDark ? const Color(0xFF161622) : Colors.white;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Container(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.82),
        decoration: BoxDecoration(
          color: surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            child: Obx(() => _body(context)),
          ),
        ),
      ),
    );
  }

  Widget _body(BuildContext context) {
    final type = controller.selectedType.value;
    final mode = controller.dateMode.value;
    final date = controller.anchorDate.value;
    final activeCat = controller.selectedCategory.value;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Center(
          child: Container(
            width: 36,
            height: 4,
            margin: const EdgeInsets.only(bottom: 14),
            decoration: BoxDecoration(
              color: secondary.withValues(alpha: 0.3),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ),
        Row(
          children: [
            Expanded(child: Text('Filtrele', style: AppTypography.title2(color: primary))),
            TextButton(
              onPressed: _clear,
              child: Text('Temizle', style: AppTypography.subhead(color: secondary)),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text('Tür', style: AppTypography.footnote(color: secondary)),
        const SizedBox(height: 8),
        AppSegmentedControl(
          segments: const [
            AppSegment(label: 'Hepsi'),
            AppSegment(label: 'Giderler'),
            AppSegment(label: 'Gelirler'),
          ],
          selectedIndex: type == null ? 0 : (type == TransactionType.expense ? 1 : 2),
          onSegmentSelected: (i) {
            if (i == 0) {
              controller.setType(null);
            } else if (i == 1) {
              controller.setType(TransactionType.expense);
            } else {
              controller.setType(TransactionType.income);
            }
          },
        ),
        const SizedBox(height: 16),
        Text('Tarih', style: AppTypography.footnote(color: secondary)),
        const SizedBox(height: 8),
        AppSegmentedControl(
          segments: [for (final label in _dateLabels) AppSegment(label: label)],
          selectedIndex: mode.index,
          onSegmentSelected: (i) => controller.setDateMode(DateFilterMode.values[i]),
        ),
        if (mode != DateFilterMode.all) ...[
          const SizedBox(height: 6),
          Row(
            children: [
              AppIconButton(
                useOwnLayer: false,
                size: 36,
                iconSize: 16,
                icon: Icon(CupertinoIcons.chevron_left, color: primary),
                onPressed: () => controller.shiftAnchor(-1),
              ),
              Expanded(
                child: GestureDetector(
                  onTap: () => _pickDate(context, date),
                  child: Text(
                    _dateLabel(mode, date),
                    textAlign: TextAlign.center,
                    style: AppTypography.subhead(color: primary).copyWith(fontWeight: FontWeight.w600),
                  ),
                ),
              ),
              AppIconButton(
                useOwnLayer: false,
                size: 36,
                iconSize: 16,
                icon: Icon(CupertinoIcons.chevron_right, color: primary),
                onPressed: () => controller.shiftAnchor(1),
              ),
            ],
          ),
        ],
        const SizedBox(height: 16),
        Text('Kategori', style: AppTypography.footnote(color: secondary)),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final cat in CategoryConstants.allCategories)
              GestureDetector(
                onTap: () => controller.setCategory(cat.id),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  decoration: BoxDecoration(
                    color: activeCat == cat.id
                        ? cat.color
                        : (isDark ? AppColors.darkSurface : AppColors.lightSurface),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(cat.icon, size: 14, color: activeCat == cat.id ? Colors.white : cat.color),
                      const SizedBox(width: 6),
                      Text(
                        cat.name,
                        style: AppTypography.footnote(color: activeCat == cat.id ? Colors.white : primary),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

