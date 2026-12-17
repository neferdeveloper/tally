import 'package:flutter/material.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/constants/category_icons.dart';
import '../../../data/models/transaction.dart';

class CategorySelector extends StatelessWidget {
  final TransactionType transactionType;
  final String selectedCategoryId;
  final ValueChanged<String> onSelected;

  const CategorySelector({
    super.key,
    required this.transactionType,
    required this.selectedCategoryId,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? AppColors.darkPrimary : AppColors.lightPrimary;

    final list = transactionType == TransactionType.expense
        ? CategoryConstants.expenseCategories
        : CategoryConstants.incomeCategories;

    return SizedBox(
      height: 88,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        itemCount: list.length,
        separatorBuilder: (_, _) => const SizedBox(width: 14),
        itemBuilder: (context, index) {
          final item = list[index];
          final isSelected = item.id == selectedCategoryId;

          return GestureDetector(
            onTap: () => onSelected(item.id),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: item.color.withValues(alpha: isSelected ? 0.30 : (isDark ? 0.15 : 0.10)),
                    shape: BoxShape.circle,
                    border: isSelected
                        ? Border.all(color: item.color, width: 2.5)
                        : null,
                  ),
                  child: Icon(
                    item.icon,
                    size: 24,
                    color: item.color,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  item.name,
                  style: AppTypography.caption(color: primaryColor).copyWith(
                    fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
