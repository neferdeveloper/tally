import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_typography.dart';

/// Kategori balonu. Kategori renginin %12 tint'i zemin, tam rengi metin/ikon.
class CategoryChip extends StatelessWidget {
  const CategoryChip({
    super.key,
    required this.label,
    required this.color,
    this.icon,
    this.amount,
    this.selected = false,
    this.onTap,
    this.compact = false,
  });

  final String label;
  final Color color;
  final IconData? icon;
  final String? amount;
  final bool selected;
  final VoidCallback? onTap;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = isDark ? AppColors.darkPrimary : AppColors.lightPrimary;
    final tint = Color.alphaBlend(
      color.withValues(alpha: isDark ? 0.20 : 0.12),
      isDark ? AppColors.darkSurface : AppColors.lightSurface,
    );
    final ring = selected
        ? color
        : (isDark ? AppColors.hairlineDark : AppColors.hairlineLight);

    return Semantics(
      button: onTap != null,
      selected: selected,
      child: Material(
        color: tint,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppColors.radiusChip),
          side: BorderSide(color: ring, width: selected ? 1.5 : 1),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: compact ? 10 : 12,
              vertical: compact ? 6 : 8,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[
                  Icon(icon, size: compact ? 13 : 15, color: color),
                  const SizedBox(width: 5),
                ],
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.footnote(color: primary).copyWith(
                      fontWeight: FontWeight.w600,
                      fontSize: compact ? 12 : 13,
                    ),
                  ),
                ),
                if (amount != null) ...[
                  const SizedBox(width: 6),
                  Text(
                    amount!,
                    style: AppTypography.money(
                      color: color,
                      size: compact ? 12 : 13,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Renkli ikon kutusu: işlem listesinde ve kalem listelerinde ortak.
class CategoryGlyph extends StatelessWidget {
  const CategoryGlyph({
    super.key,
    required this.color,
    required this.icon,
    this.size = 40,
    this.iconSize,
  });

  final Color color;
  final IconData icon;
  final double size;
  final double? iconSize;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Color.alphaBlend(
          color.withValues(alpha: isDark ? 0.22 : 0.13),
          isDark ? AppColors.darkSurface : AppColors.lightSurface,
        ),
        borderRadius: BorderRadius.circular(size * 0.32),
      ),
      child: Icon(icon, size: iconSize ?? size * 0.46, color: color),
    );
  }
}
