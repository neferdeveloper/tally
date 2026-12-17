
import 'package:flutter/material.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../widgets/ui/company_logo_tile.dart';
import '../controllers/reports_controller.dart';

/// Dönemin en çok harcama yapılan şirketlerini logo ve yatay çubukla gösterir.
class CompanySpendChart extends StatelessWidget {
  final List<CompanyReportData> data;

  const CompanySpendChart({super.key, required this.data});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = isDark ? AppColors.darkPrimary : AppColors.lightPrimary;
    final secondary = isDark ? AppColors.darkSecondary : AppColors.lightSecondary;
    if (data.isEmpty) {
      return const SizedBox(height: 120, child: Center(child: Text('Şirket harcaması yok')));
    }

    final maxAmount = data.first.amount == 0 ? 1.0 : data.first.amount;

    return Column(
      children: [
        for (var i = 0; i < data.length; i++) ...[
          _row(data[i], i, maxAmount, primary, secondary, isDark),
          if (i != data.length - 1) const SizedBox(height: 12),
        ],
      ],
    );
  }

  Widget _row(CompanyReportData item, int index, double maxAmount, Color primary, Color secondary, bool isDark) {
    final palette = AppColors.chartColors(isDark);
    final color = palette[index % palette.length];
    final fraction = (item.amount / maxAmount).clamp(0.04, 1.0);
    return Row(
      children: [
        _logo(item, color),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      item.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.subhead(color: primary).copyWith(fontWeight: FontWeight.w600),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    CurrencyFormatter.format(item.amount),
                    style: AppTypography.footnote(color: primary).copyWith(fontWeight: FontWeight.w700),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: SizedBox(
                  height: 8,
                  child: Stack(
                    children: [
                      Container(color: color.withValues(alpha: 0.16)),
                      FractionallySizedBox(
                        widthFactor: fraction,
                        child: Container(color: color),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 3),
              Text('%${item.percentage.toStringAsFixed(1)} pay', style: AppTypography.caption(color: secondary)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _logo(CompanyReportData item, Color color) {
    return CompanyLogoTile(
      name: item.name,
      logoPath: item.logoPath,
      size: 40,
      categoryColor: color,
    );
  }
}
