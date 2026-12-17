import 'package:flutter/material.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/constants/category_icons.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../data/models/transaction.dart';
import '../../../widgets/ui/category_chip.dart';

/// Bu dönemin giderlerini kategoriye göre toplayıp yatay şerit olarak gösterir.
///
/// Neden: kullanıcı "para nereye gitti" sorusunun cevabını ana ekranda bir
/// bakışta görmeli. Şerit kaydırılabilir; en çok harcanan kategori solda.
class CategoryStrip extends StatelessWidget {
  const CategoryStrip({
    super.key,
    required this.transactions,
    required this.symbol,
    this.onTap,
    this.maxItems = 8,
  });

  final List<Transaction> transactions;
  final String symbol;
  final VoidCallback? onTap;
  final int maxItems;

  @override
  Widget build(BuildContext context) {
    final totals = <String, double>{};
    for (final tx in transactions) {
      if (tx.type != TransactionType.expense) continue;
      totals.update(
        tx.categoryId,
        (value) => value + tx.amount,
        ifAbsent: () => tx.amount,
      );
    }
    if (totals.isEmpty) return const SizedBox.shrink();

    final entries = totals.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final shown = entries.take(maxItems).toList();
    final grandTotal = totals.values.fold<double>(0, (sum, v) => sum + v);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 40,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            itemCount: shown.length,
            separatorBuilder: (context, index) => const SizedBox(width: 8),
            itemBuilder: (context, index) {
              final entry = shown[index];
              final category = CategoryConstants.findById(entry.key);
              final share = grandTotal == 0 ? 0.0 : entry.value / grandTotal;
              return CategoryChip(
                label: category.name,
                color: category.color,
                icon: category.icon,
                amount: CurrencyFormatter.format(entry.value, symbol: symbol),
                onTap: onTap,
                compact: share < 0.02,
              );
            },
          ),
        ),
      ],
    );
  }
}

/// Kategori şeridinin üstündeki başlık + toplam.
class CategoryStripHeader extends StatelessWidget {
  const CategoryStripHeader({
    super.key,
    required this.total,
    required this.symbol,
    this.onSeeAll,
  });

  final double total;
  final String symbol;
  final VoidCallback? onSeeAll;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final secondary = AppColors.secondaryOf(isDark);
    final accent = AppColors.accentOf(isDark);

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 12, 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              'KATEGORİLER',
              style: AppTypography.eyebrow(color: secondary),
            ),
          ),
          Text(
            CurrencyFormatter.format(total, symbol: symbol),
            style: AppTypography.money(color: secondary, size: 12),
          ),
          if (onSeeAll != null)
            TextButton(
              onPressed: onSeeAll,
              style: TextButton.styleFrom(
                minimumSize: const Size(44, 32),
                padding: const EdgeInsets.symmetric(horizontal: 8),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                foregroundColor: accent,
              ),
              child: Text(
                'Dağılım',
                style: AppTypography.footnote(
                  color: accent,
                ).copyWith(fontWeight: FontWeight.w600),
              ),
            ),
        ],
      ),
    );
  }
}
