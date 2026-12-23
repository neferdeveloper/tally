import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/constants/category_icons.dart';
import '../../../core/utils/currency_formatter.dart';
import '../models/budget_status.dart';

/// Kategori adı, ilerleme çubuğu ve durum metni.
/// Durum yalnız renkle değil, ikon ve yazıyla da verilir.
class BudgetProgress extends StatelessWidget {
  const BudgetProgress({
    super.key,
    required this.status,
    required this.symbol,
  });

  final BudgetStatus status;
  final String symbol;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = AppColors.primaryOf(isDark);
    final secondary = AppColors.secondaryOf(isDark);
    final category = CategoryConstants.findById(status.categoryId);
    String money(double v) => CurrencyFormatter.format(v, symbol: symbol);

    final (tone, icon, label) = status.isOver
        ? (
            AppColors.dangerOf(isDark),
            CupertinoIcons.exclamationmark_triangle_fill,
            'Limit ${money(-status.remaining)} aşıldı',
          )
        : status.isNear
        ? (
            const Color(0xFFFF9F0A),
            CupertinoIcons.exclamationmark_circle_fill,
            'Limite yaklaştın, ${money(status.remaining)} kaldı',
          )
        : (
            AppColors.incomeOf(isDark),
            CupertinoIcons.check_mark_circled_solid,
            '${money(status.remaining)} kaldı',
          );

    return MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(category.icon, size: 16, color: category.color),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  category.name,
                  style: AppTypography.body(color: primary),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Text(
                '${money(status.spent)} / ${money(status.limit)}',
                style: AppTypography.caption(color: secondary),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: status.ratio.clamp(0.0, 1.0),
              minHeight: 6,
              color: tone,
              backgroundColor: AppColors.surfaceVariantOf(isDark),
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Icon(icon, size: 13, color: tone),
              const SizedBox(width: 6),
              Expanded(
                child: Text(label, style: AppTypography.caption(color: tone)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
