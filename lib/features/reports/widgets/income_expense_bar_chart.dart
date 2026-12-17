import 'dart:math' as math;
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/utils/currency_formatter.dart';
import '../controllers/reports_controller.dart';

class IncomeExpenseBarChart extends StatelessWidget {
  final List<BarReportData> data;

  const IncomeExpenseBarChart({super.key, required this.data});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final incomeColor = isDark ? AppColors.darkIncome : AppColors.lightIncome;
    final expenseColor = isDark ? AppColors.darkExpense : AppColors.lightExpense;
    final secondaryColor = isDark ? AppColors.darkSecondary : AppColors.lightSecondary;

    if (data.isEmpty) {
      return const SizedBox(height: 180, child: Center(child: Text('Veri yok')));
    }

    double maxY = 0.0;
    for (final b in data) {
      if (b.income > maxY) maxY = b.income;
      if (b.expense > maxY) maxY = b.expense;
    }
    if (maxY == 0) maxY = 1000;

    return Column(
      children: [
        // Legend
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            Container(width: 10, height: 10, decoration: BoxDecoration(color: incomeColor, shape: BoxShape.circle)),
            const SizedBox(width: 4),
            Text('Gelir', style: AppTypography.caption(color: secondaryColor)),
            const SizedBox(width: 14),
            Container(width: 10, height: 10, decoration: BoxDecoration(color: expenseColor, shape: BoxShape.circle)),
            const SizedBox(width: 4),
            Text('Gider', style: AppTypography.caption(color: secondaryColor)),
          ],
        ),
        const SizedBox(height: 14),

        SizedBox(
          height: 200,
          child: BarChart(
            BarChartData(
              maxY: maxY * 1.2,
              barTouchData: BarTouchData(
                touchTooltipData: BarTouchTooltipData(
                  getTooltipColor: (_) => isDark ? AppColors.darkSurfaceVariant : AppColors.lightSurfaceVariant,
                  getTooltipItem: (group, groupIndex, rod, rodIndex) {
                    final item = data[groupIndex];
                    final isIncome = rodIndex == 0;
                    final val = isIncome ? item.income : item.expense;
                    final title = isIncome ? 'Gelir: ' : 'Gider: ';
                    return BarTooltipItem(
                      '$title${isIncome ? '+' : '-'}${CurrencyFormatter.format(val)}',
                      TextStyle(
                        color: isIncome ? incomeColor : expenseColor,
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                    );
                  },
                ),
              ),
              titlesData: FlTitlesData(
                show: true,
                rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    getTitlesWidget: (val, meta) {
                      final idx = val.toInt();
                      if (idx >= 0 && idx < data.length) {
                        return Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(
                            data[idx].label,
                            style: AppTypography.caption(color: secondaryColor),
                          ),
                        );
                      }
                      return const SizedBox.shrink();
                    },
                  ),
                ),
              ),
              gridData: const FlGridData(show: false),
              borderData: FlBorderData(show: false),
              barGroups: data.asMap().entries.map((e) {
                final idx = e.key;
                final item = e.value;
                // Minimum bar yüksekliği: Radius'u (4px) tam dolduran kusursuz bir hap kapsülü oluşturması için en az %8 görsel taban
                final minBarHeight = (maxY * 1.2) * 0.08;
                BarChartRodData rod(double value, Color color) {
                  return BarChartRodData(
                    toY: value > 0 ? math.max(value, minBarHeight) : 0,
                    color: color,
                    width: 12,
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
                  );
                }

                return BarChartGroupData(
                  x: idx,
                  barsSpace: 4,
                  barRods: [
                    rod(item.income, incomeColor),
                    rod(item.expense, expenseColor),
                  ],
                );
              }).toList(),
            ),
          ),
        ),
      ],
    );
  }
}
