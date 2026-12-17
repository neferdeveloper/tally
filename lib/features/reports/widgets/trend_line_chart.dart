import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/utils/currency_formatter.dart';
import '../controllers/reports_controller.dart';

class TrendLineChart extends StatelessWidget {
  final List<TrendPointData> data;

  const TrendLineChart({super.key, required this.data});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final secondaryColor = isDark
        ? AppColors.darkSecondary
        : AppColors.lightSecondary;
    final incomeColor = AppColors.incomeOf(isDark);
    final expenseColor = isDark
        ? Color.alphaBlend(
            AppColors.darkAccent.withValues(alpha: 0.85),
            AppColors.darkSurface,
          )
        : AppColors.lightAccent;

    if (data.isEmpty) {
      return const SizedBox(
        height: 180,
        child: Center(child: Text('Trend verisi yok')),
      );
    }

    final expenseSpots = data.asMap().entries.map((e) {
      return FlSpot(e.key.toDouble(), e.value.expense);
    }).toList();

    final incomeSpots = data.asMap().entries.map((e) {
      return FlSpot(e.key.toDouble(), e.value.income);
    }).toList();

    double maxVal = 0.0;
    for (final item in data) {
      if (item.expense > maxVal) maxVal = item.expense;
      if (item.income > maxVal) maxVal = item.income;
    }
    if (maxVal == 0) maxVal = 1000;

    final lastExp = data.last.expense;
    final lastInc = data.last.income;
    final netDiff = lastInc - lastExp;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Üst Bilgi ve Karşılaştırmalı Lejant
        Wrap(
          spacing: 16,
          runSpacing: 8,
          children: [
            // Gelir Lejantı
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: incomeColor,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  'Gelir:',
                  style: AppTypography.footnote(color: secondaryColor),
                ),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    CurrencyFormatter.format(lastInc),
                    style: AppTypography.footnote(
                      color: incomeColor,
                    ).copyWith(fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
            // Gider Lejantı
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: expenseColor,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  'Gider:',
                  style: AppTypography.footnote(color: secondaryColor),
                ),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    CurrencyFormatter.format(lastExp),
                    style: AppTypography.footnote(
                      color: expenseColor,
                    ).copyWith(fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 6),
        // Net Fark
        Align(
          alignment: Alignment.centerRight,
          child: Text(
            'Net: ${netDiff >= 0 ? '+' : ''}${CurrencyFormatter.format(netDiff)}',
            style: AppTypography.caption(
              color: netDiff >= 0 ? incomeColor : expenseColor,
            ).copyWith(fontWeight: FontWeight.bold),
          ),
        ),
        const SizedBox(height: 16),

        // fl_chart LineChart (Çift Çizgi & Tooltip)
        SizedBox(
          height: 200,
          child: LineChart(
            LineChartData(
              lineTouchData: LineTouchData(
                handleBuiltInTouches: true,
                touchTooltipData: LineTouchTooltipData(
                  getTooltipColor: (_) =>
                      isDark ? AppColors.darkSurfaceVariant : AppColors.lightSurface,
                  tooltipBorderRadius: BorderRadius.circular(12),
                  fitInsideHorizontally: true,
                  fitInsideVertically: true,
                  getTooltipItems: (touchedSpots) {
                    return touchedSpots.map((spot) {
                      final isInc = spot.barIndex == 0;
                      final label = isInc ? 'Gelir' : 'Gider';
                      final color = isInc ? incomeColor : expenseColor;
                      final prefix = isInc ? '+' : '-';
                      return LineTooltipItem(
                        '$label: $prefix${CurrencyFormatter.format(spot.y)}',
                        AppTypography.footnote(
                          color: color,
                        ).copyWith(fontWeight: FontWeight.w600),
                      );
                    }).toList();
                  },
                ),
              ),
              gridData: FlGridData(
                show: true,
                drawVerticalLine: false,
                getDrawingHorizontalLine: (value) => FlLine(
                  color:
                      (isDark
                              ? AppColors.darkSurfaceVariant
                              : AppColors.lightSurfaceVariant)
                          .withValues(alpha: 0.4),
                  strokeWidth: 0.5,
                ),
              ),
              titlesData: FlTitlesData(
                leftTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                rightTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                topTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 26,
                    interval: 1,
                    getTitlesWidget: (value, meta) {
                      final index = value.toInt();
                      if (index < 0 || index >= data.length) {
                        return const SizedBox.shrink();
                      }
                      // Çok fazla etiket varsa aralıklı göster
                      if (data.length > 7 &&
                          index % 2 != 0 &&
                          index != data.length - 1) {
                        return const SizedBox.shrink();
                      }
                      return Padding(
                        padding: const EdgeInsets.only(top: 6.0),
                        child: Text(
                          data[index].label,
                          style: AppTypography.caption(color: secondaryColor),
                        ),
                      );
                    },
                  ),
                ),
              ),
              borderData: FlBorderData(show: false),
              minX: 0,
              maxX: (data.length - 1).toDouble(),
              minY: 0,
              maxY: maxVal * 1.20,
              lineBarsData: [
                // Çizgi 1: Kümülatif Gelir (Yeşil)
                LineChartBarData(
                  spots: incomeSpots,
                  isCurved: true,
                  curveSmoothness: 0.35,
                  color: incomeColor,
                  barWidth: 3.0,
                  isStrokeCapRound: true,
                  dotData: FlDotData(
                    show: data.length <= 8,
                    getDotPainter: (spot, percent, barData, index) =>
                        FlDotCirclePainter(
                          radius: 3.5,
                          color: incomeColor,
                          strokeWidth: 1.5,
                          strokeColor: isDark ? Colors.black : Colors.white,
                        ),
                  ),
                  belowBarData: BarAreaData(
                    show: true,
                    color: incomeColor.withValues(alpha: 0.08),
                  ),
                ),
                // Çizgi 2: Kümülatif Gider (Kırmızı)
                LineChartBarData(
                  spots: expenseSpots,
                  isCurved: true,
                  curveSmoothness: 0.35,
                  color: expenseColor,
                  barWidth: 3.0,
                  isStrokeCapRound: true,
                  dotData: FlDotData(
                    show: data.length <= 8,
                    getDotPainter: (spot, percent, barData, index) =>
                        FlDotCirclePainter(
                          radius: 3.5,
                          color: expenseColor,
                          strokeWidth: 1.5,
                          strokeColor: isDark ? Colors.black : Colors.white,
                        ),
                  ),
                  belowBarData: BarAreaData(
                    show: true,
                    color: expenseColor.withValues(alpha: 0.08),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
