import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../../app/theme/app_colors.dart';
import '../../../widgets/surface_card.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../widgets/ui/company_logo_tile.dart';

/// Dönem özetinin dört kısa istatistiği.
///
/// Ortak bir [_StatCard] kullanır: aynı ikon kutusu boyutu, aynı dikey ritim,
/// tabular rakamlar. Böylece 2×2 ızgara hizalı durur.
class ReportSummaryCards extends StatelessWidget {
  final String topCategory;
  final double topCategoryAmount;
  final String mostFrequentCompany;
  final String mostFrequentCompanyLogo;
  final double percentChange;
  final double dailyAverage;

  const ReportSummaryCards({
    super.key,
    required this.topCategory,
    required this.topCategoryAmount,
    required this.mostFrequentCompany,
    required this.mostFrequentCompanyLogo,
    required this.percentChange,
    required this.dailyAverage,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = AppColors.accentOf(isDark);
    final isPositiveChange = percentChange > 0;
    // Gider arttıysa kötü haber: sıcak ton. Azaldıysa iyi haber: yeşil.
    final changeColor =
        isPositiveChange ? accent : AppColors.incomeOf(isDark);

    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _StatCard(
                icon: CupertinoIcons.flame_fill,
                tint: accent,
                label: 'Lider Kategori',
                value: topCategory,
                footnote: CurrencyFormatter.format(topCategoryAmount),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _StatCard(
                icon: CupertinoIcons.building_2_fill,
                tint: AppColors.incomeOf(isDark),
                label: 'En Sık Kurum',
                value: mostFrequentCompany,
                footnote: 'Favori harcama',
                leading: mostFrequentCompany == '-'
                    ? null
                    : BrandLogoImage(
                        name: mostFrequentCompany,
                        logoPath: mostFrequentCompanyLogo,
                        size: 30,
                      ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _StatCard(
                icon: isPositiveChange
                    ? CupertinoIcons.arrow_up_right
                    : CupertinoIcons.arrow_down_right,
                tint: changeColor,
                label: 'Dönemsel Değişim',
                value: '${isPositiveChange ? '+' : ''}%${percentChange.toStringAsFixed(1)}',
                valueColor: changeColor,
                footnote: 'Önceki döneme kıyasla',
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _StatCard(
                icon: CupertinoIcons.clock_fill,
                tint: AppColors.actionOf(isDark),
                label: 'Günlük Ortalama',
                value: CurrencyFormatter.format(dailyAverage),
                footnote: 'Gider hızı',
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.icon,
    required this.tint,
    required this.label,
    required this.value,
    this.footnote,
    this.valueColor,
    this.leading,
  });

  final IconData icon;
  final Color tint;
  final String label;
  final String value;
  final String? footnote;
  final Color? valueColor;

  /// Etiketin üstünde ikon yerine gerçek bir logo gösterilecekse.
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = AppColors.primaryOf(isDark);
    final secondary = AppColors.secondaryOf(isDark);

    return SurfaceCard(
      padding: const EdgeInsets.all(14),
      borderRadius: 18,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 32,
            child: Align(
              alignment: Alignment.centerLeft,
              child: leading ??
                  Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      color: tint.withValues(alpha: isDark ? 0.18 : 0.12),
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Icon(icon, size: 15, color: tint),
                  ),
            ),
          ),
          const SizedBox(height: 10),
          Text(label, style: AppTypography.eyebrow(color: secondary)),
          const SizedBox(height: 5),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.money(
              color: valueColor ?? primary,
              size: 17,
            ),
          ),
          if (footnote != null) ...[
            const SizedBox(height: 3),
            Text(
              footnote!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.caption(color: secondary),
            ),
          ],
        ],
      ),
    );
  }
}
