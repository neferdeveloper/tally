import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:gelir_gider_takip/widgets/ui/app_surfaces.dart';
import '../../../app/routes/app_routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/constants/category_icons.dart';
import '../../../widgets/glass/animated_glass_background.dart';
import '../../../widgets/transaction_card/transaction_card.dart';
import '../../../widgets/surface_card.dart';
import '../../dashboard/widgets/period_segmented_control.dart';
import '../../settings/controllers/settings_controller.dart';
import '../controllers/reports_controller.dart';
import '../widgets/category_pie_chart.dart';
import '../widgets/income_expense_bar_chart.dart';
import '../widgets/trend_line_chart.dart';

enum ChartInspectionMode { bar, trend, pie }

class DetailedChartInspectionView extends StatefulWidget {
  const DetailedChartInspectionView({super.key});

  @override
  State<DetailedChartInspectionView> createState() =>
      _DetailedChartInspectionViewState();
}

class _DetailedChartInspectionViewState
    extends State<DetailedChartInspectionView> {
  final TransformationController _transformationController =
      TransformationController();
  ChartInspectionMode _mode = ChartInspectionMode.bar;
  double _currentScale = 1.0;

  @override
  void initState() {
    super.initState();
    // Gelen argüman ile başlangıç modu seçilebilir
    final initialMode = Get.arguments as String?;
    if (initialMode == 'trend') {
      _mode = ChartInspectionMode.trend;
    } else if (initialMode == 'pie') {
      _mode = ChartInspectionMode.pie;
    }

    _transformationController.addListener(() {
      final scale = _transformationController.value.getMaxScaleOnAxis();
      if ((scale - _currentScale).abs() > 0.05) {
        setState(() => _currentScale = scale);
      }
    });
  }

  @override
  void dispose() {
    _transformationController.dispose();
    super.dispose();
  }

  void _resetZoom() {
    setState(() {
      _transformationController.value = Matrix4.identity();
      _currentScale = 1.0;
    });
  }

  void _zoomIn() {
    final nextScale = (_currentScale * 1.3).clamp(0.6, 4.0);
    _transformationController.value = Matrix4.diagonal3Values(
      nextScale,
      nextScale,
      1.0,
    );
    setState(() => _currentScale = nextScale);
  }

  void _zoomOut() {
    final nextScale = (_currentScale / 1.3).clamp(0.6, 4.0);
    _transformationController.value = Matrix4.diagonal3Values(
      nextScale,
      nextScale,
      1.0,
    );
    setState(() => _currentScale = nextScale);
  }

  @override
  Widget build(BuildContext context) {
    final controller = Get.isRegistered<ReportsController>()
        ? Get.find<ReportsController>()
        : Get.put(ReportsController());

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark
        ? AppColors.darkPrimary
        : AppColors.lightPrimary;
    final secondaryColor = isDark
        ? AppColors.darkSecondary
        : AppColors.lightSecondary;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: AppScaffold(
        background: const AnimatedGlassBackground(),
        body: SafeArea(
          bottom: false,
          child: Column(
            children: [
              // Üst Gezinme ve Kontrol Barı
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                child: Row(
                  children: [
                    AppIconButton(
                      useOwnLayer: true,
                      size: 44,
                      iconSize: 20,
                      icon: const Icon(CupertinoIcons.chevron_left),
                      onPressed: () => Get.back(),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Detaylı Grafik İnceleme',
                            style: AppTypography.headline(color: primaryColor),
                          ),
                          Obx(
                            () => Text(
                              controller.periodTitle.value,
                              style: AppTypography.caption(
                                color: secondaryColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    // Zoom Sıfırlama Butonu
                    if ((_currentScale - 1.0).abs() > 0.1)
                      AppButton.custom(
                        useOwnLayer: true,
                        shape: const AppSuperellipse(
                          borderRadius: 12,
                        ),
                        onTap: _resetZoom,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                CupertinoIcons.arrow_counterclockwise,
                                size: 14,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                '${_currentScale.toStringAsFixed(1)}x',
                                style: AppTypography.caption(
                                  color: primaryColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),

              // Dönem & Mod Seçicileri
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 4,
                ),
                child: Row(
                  children: [
                    // Dönem Seçici
                    Expanded(
                      flex: 5,
                      child: Obx(
                        () => PeriodSegmentedControl(
                          selected: controller.selectedPeriod.value,
                          onSelected: controller.setPeriod,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // Grafik Tipi Seçimi (Bar / Trend / Pasta)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                child: Row(
                  children: [
                    _buildModeChip(
                      label: 'Bar (Gelir/Gider)',
                      icon: CupertinoIcons.chart_bar_fill,
                      mode: ChartInspectionMode.bar,
                      isDark: isDark,
                      primaryColor: primaryColor,
                    ),
                    const SizedBox(width: 8),
                    _buildModeChip(
                      label: 'Trend Çizgisi',
                      icon: CupertinoIcons.waveform_path,
                      mode: ChartInspectionMode.trend,
                      isDark: isDark,
                      primaryColor: primaryColor,
                    ),
                    const SizedBox(width: 8),
                    _buildModeChip(
                      label: 'Kategori Dağılımı',
                      icon: CupertinoIcons.chart_pie_fill,
                      mode: ChartInspectionMode.pie,
                      isDark: isDark,
                      primaryColor: primaryColor,
                    ),
                  ],
                ),
              ),

              // Dönem Gezinme Okları (< Mart 2026 >)
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 4,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    AppIconButton(
                      useOwnLayer: true,
                      size: 36,
                      iconSize: 16,
                      icon: const Icon(CupertinoIcons.chevron_left),
                      onPressed: controller.previousPeriod,
                    ),
                    Obx(
                      () => Text(
                        controller.periodTitle.value,
                        style: AppTypography.headline(color: primaryColor),
                      ),
                    ),
                    AppIconButton(
                      useOwnLayer: true,
                      size: 36,
                      iconSize: 16,
                      icon: const Icon(CupertinoIcons.chevron_right),
                      onPressed: controller.nextPeriod,
                    ),
                  ],
                ),
              ),

              // Ana İnteraktif Yakınlaştırılabilir Grafik Alanı
              Expanded(
                child: Stack(
                  children: [
                    // Yakınlaştırılıp Kaydırılabilir Tuval (InteractiveViewer)
                    Positioned.fill(
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: AppCard(
                          useOwnLayer: true,
                          padding: const EdgeInsets.all(16),
                          shape: const AppSuperellipse(
                            borderRadius: 22,
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(18),
                            child: InteractiveViewer(
                              transformationController:
                                  _transformationController,
                              boundaryMargin: const EdgeInsets.all(80),
                              minScale: 0.6,
                              maxScale: 4.0,
                              panEnabled: true,
                              scaleEnabled: true,
                              child: Center(
                                child: _buildActiveChart(controller),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),

                    // Zoom Kontrol Butonları (+ / -)
                    Positioned(
                      right: 24,
                      bottom: 24,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          AppIconButton(
                            useOwnLayer: true,
                            size: 42,
                            iconSize: 20,
                            icon: const Icon(CupertinoIcons.plus),
                            onPressed: _zoomIn,
                          ),
                          const SizedBox(height: 8),
                          AppIconButton(
                            useOwnLayer: true,
                            size: 42,
                            iconSize: 20,
                            icon: const Icon(CupertinoIcons.minus),
                            onPressed: _zoomOut,
                          ),
                        ],
                      ),
                    ),

                    // Yakınlaştırma İpucu Rozeti
                    Positioned(
                      left: 24,
                      bottom: 24,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: (isDark ? Colors.black : Colors.white)
                              .withValues(alpha: 0.45),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              CupertinoIcons.hand_draw,
                              size: 14,
                              color: secondaryColor,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'İki parmakla yakınlaştır & kaydır (${_currentScale.toStringAsFixed(1)}x)',
                              style: AppTypography.caption(
                                color: secondaryColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // Alt Bölüm: Seçilen Veri / Kategori Detay Listesi (Drilldown)
              _buildBottomDetails(
                controller,
                isDark,
                primaryColor,
                secondaryColor,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildModeChip({
    required String label,
    required IconData icon,
    required ChartInspectionMode mode,
    required bool isDark,
    required Color primaryColor,
  }) {
    final isSelected = _mode == mode;
    return Expanded(
      child: GestureDetector(
        onTap: () {
          setState(() {
            _mode = mode;
            _resetZoom();
          });
        },
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: isSelected
                ? (isDark
                      ? AppColors.darkPrimary.withValues(alpha: 0.25)
                      : AppColors.lightAccent.withValues(alpha: 0.18))
                : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isSelected
                  ? (isDark ? AppColors.darkPrimary : AppColors.lightAccent)
                  : (isDark ? Colors.white12 : Colors.black12),
              width: 1.2,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 18,
                color: isSelected
                    ? primaryColor
                    : primaryColor.withValues(alpha: 0.6),
              ),
              const SizedBox(height: 4),
              Text(
                label,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  color: isSelected
                      ? primaryColor
                      : primaryColor.withValues(alpha: 0.6),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildActiveChart(ReportsController controller) {
    switch (_mode) {
      case ChartInspectionMode.bar:
        return SizedBox(
          width: 480,
          height: 320,
          child: Obx(
            () => IncomeExpenseBarChart(data: controller.barData.toList()),
          ),
        );
      case ChartInspectionMode.trend:
        return SizedBox(
          width: 520,
          height: 320,
          child: Obx(() => TrendLineChart(data: controller.trendData.toList())),
        );
      case ChartInspectionMode.pie:
        return SizedBox(
          width: 320,
          height: 260,
          child: Obx(
            () => CategoryPieChart(
              data: controller.pieData.toList(),
              totalExpense: controller.totalExpense.value,
              selectedCategoryId: controller.selectedCategoryId.value,
              onCategoryTap: controller.selectCategory,
              showLegend: false,
            ),
          ),
        );
    }
  }

  Widget _buildBottomDetails(
    ReportsController controller,
    bool isDark,
    Color primaryColor,
    Color secondaryColor,
  ) {
    return Container(
      constraints: const BoxConstraints(maxHeight: 180),
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: SurfaceCard(
        padding: const EdgeInsets.all(12),
        borderRadius: 18,
        child: Obx(() {
          final selectedCatId = controller.selectedCategoryId.value;
          final txList = selectedCatId != null
              ? controller.selectedCategoryTransactions.toList()
              : controller.periodTransactions.take(15).toList();

          if (txList.isEmpty) {
            return Center(
              child: Text(
                'Bu dönemde kayıtlı işlem yok',
                style: AppTypography.subhead(color: secondaryColor),
              ),
            );
          }

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    selectedCatId != null
                        ? '${CategoryConstants.findById(selectedCatId).name} İşlemleri (${txList.length})'
                        : 'Dönem İşlemleri (${txList.length})',
                    style: AppTypography.headline(color: primaryColor),
                  ),
                  if (selectedCatId != null)
                    GestureDetector(
                      onTap: () => controller.selectCategory(null),
                      child: Text(
                        'Tümünü Göster',
                        style: AppTypography.caption(
                          color: AppColors.lightAccent,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              Expanded(
                child: ListView.builder(
                  itemCount: txList.length,
                  itemBuilder: (context, index) {
                    final tx = txList[index];
                    return TransactionCard(
                      transaction: tx,
                      key: ValueKey(tx.id),
                      useGlass: false,
                      onTap: () async {
                        await Get.toNamed(
                          AppRoutes.transactionDetail,
                          arguments: tx,
                        );
                        controller.calculateReports();
                      },
                      onDelete: () =>
                          controller.deleteTransactionFromReport(tx.id),
                      currencySymbol:
                          Get.find<SettingsController>().currencySymbol.value,
                    );
                  },
                ),
              ),
            ],
          );
        }),
      ),
    );
  }
}
