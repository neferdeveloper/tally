import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/constants/category_icons.dart';
import '../../../core/utils/currency_formatter.dart';
import '../controllers/reports_controller.dart';

class CategoryPieChart extends StatefulWidget {
  final List<CategoryReportData> data;
  final double totalExpense;
  final String? selectedCategoryId;
  final ValueChanged<String>? onCategoryTap;
  final bool showLegend;
  final Widget? selectedCategoryDetails;

  const CategoryPieChart({
    super.key,
    required this.data,
    required this.totalExpense,
    this.selectedCategoryId,
    this.onCategoryTap,
    this.showLegend = true,
    this.selectedCategoryDetails,
  });

  @override
  State<CategoryPieChart> createState() => _CategoryPieChartState();
}

class _CategoryPieChartState extends State<CategoryPieChart> {
  int _hoveredIndex = -1;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark
        ? AppColors.darkPrimary
        : AppColors.lightPrimary;
    final secondaryColor = isDark
        ? AppColors.darkSecondary
        : AppColors.lightSecondary;

    if (widget.data.isEmpty || widget.totalExpense == 0) {
      return const SizedBox(
        height: 180,
        child: Center(child: Text('Harcama verisi yok')),
      );
    }

    return Column(
      children: [
        // Pie Chart & Ortasında Toplam Tutar
        SizedBox(
          height: 220,
          child: Stack(
            alignment: Alignment.center,
            children: [
              PieChart(
                PieChartData(
                  pieTouchData: PieTouchData(
                    touchCallback: (FlTouchEvent event, pieTouchResponse) {
                      if (!event.isInterestedForInteractions ||
                          pieTouchResponse == null ||
                          pieTouchResponse.touchedSection == null) {
                        if (_hoveredIndex != -1) {
                          setState(() => _hoveredIndex = -1);
                        }
                        return;
                      }

                      final touchedIdx =
                          pieTouchResponse.touchedSection!.touchedSectionIndex;
                      if (_hoveredIndex != touchedIdx) {
                        setState(() => _hoveredIndex = touchedIdx);
                      }

                      if (event is FlTapUpEvent) {
                        if (touchedIdx >= 0 &&
                            touchedIdx < widget.data.length) {
                          final catId = widget.data[touchedIdx].categoryId;
                          widget.onCategoryTap?.call(catId);
                        }
                      }
                    },
                  ),
                  borderData: FlBorderData(show: false),
                  sectionsSpace: 3,
                  centerSpaceRadius: 65,
                  sections: widget.data.asMap().entries.map((e) {
                    final item = e.value;
                    final isSelected =
                        widget.selectedCategoryId == item.categoryId;
                    final isHovered = e.key == _hoveredIndex;
                    final category = CategoryConstants.findById(
                      item.categoryId,
                    );
                    final radius = (isSelected || isHovered) ? 62.0 : 52.0;
                    final showTitle =
                        isSelected || isHovered || item.percentage >= 10;

                    return PieChartSectionData(
                      color: category.color,
                      value: item.amount,
                      title: showTitle
                          ? '%${item.percentage.toStringAsFixed(0)}'
                          : '',
                      titleStyle: AppTypography.caption(
                        color: Colors.white,
                      ).copyWith(fontWeight: FontWeight.bold),
                      radius: radius,
                    );
                  }).toList(),
                ),
              ),
              // Merkezdeki Toplam Tutar
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    widget.selectedCategoryId != null
                        ? 'Kategori Tutarı'
                        : 'Toplam Gider',
                    style: AppTypography.caption(color: secondaryColor),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    CurrencyFormatter.format(
                      widget.selectedCategoryId != null
                          ? (widget.data
                                .firstWhere(
                                  (d) =>
                                      d.categoryId == widget.selectedCategoryId,
                                  orElse: () => widget.data.first,
                                )
                                .amount)
                          : widget.totalExpense,
                    ),
                    style: AppTypography.headline(color: primaryColor),
                  ),
                ],
              ),
            ],
          ),
        ),
        if (widget.showLegend) ...[
          const SizedBox(height: 16),
          // Alt Legend Listesi: İkon + İsim + Yüzde + Tıklanabilir
          Column(
            children: widget.data.map((item) {
              final isSelected = widget.selectedCategoryId == item.categoryId;
              final category = CategoryConstants.findById(item.categoryId);

              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Material(
                    color: isSelected
                        ? category.color.withValues(alpha: isDark ? 0.20 : 0.12)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(12),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => widget.onCategoryTap?.call(item.categoryId),
                      key: ValueKey('report-category-${item.categoryId}'),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: 8,
                          horizontal: 8,
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 32,
                              height: 32,
                              decoration: BoxDecoration(
                                color: category.color.withValues(
                                  alpha: isSelected ? 0.35 : 0.16,
                                ),
                                borderRadius: BorderRadius.circular(8),
                                border: isSelected
                                    ? Border.all(
                                        color: category.color,
                                        width: 2,
                                      )
                                    : null,
                              ),
                              child: Icon(
                                category.icon,
                                size: 16,
                                color: category.color,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    category.name,
                                    style:
                                        AppTypography.body(
                                          color: primaryColor,
                                        ).copyWith(
                                          fontWeight: isSelected
                                              ? FontWeight.bold
                                              : FontWeight.normal,
                                        ),
                                  ),
                                  Text(
                                    '%${item.percentage.toStringAsFixed(1)} pay',
                                    style: AppTypography.footnote(
                                      color: secondaryColor,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              CurrencyFormatter.format(item.amount),
                              style: AppTypography.subhead(
                                color: primaryColor,
                              ).copyWith(fontWeight: FontWeight.w600),
                            ),
                            const SizedBox(width: 8),
                            Icon(
                              isSelected
                                  ? CupertinoIcons.chevron_down
                                  : CupertinoIcons.chevron_right,
                              size: 14,
                              color: isSelected
                                  ? category.color
                                  : secondaryColor,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (isSelected && widget.selectedCategoryDetails != null)
                    widget.selectedCategoryDetails!,
                ],
              );
            }).toList(),
          ),
        ],
      ],
    );
  }
}
