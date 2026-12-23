import 'package:flutter/cupertino.dart';
import 'package:get/get.dart';

import '../../../app/routes/app_routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../../widgets/ui/app_motion.dart';
import '../../dashboard/controllers/dashboard_controller.dart';

/// Yıllık özeti açan kart.
class WrappedEntryCard extends StatelessWidget {
  const WrappedEntryCard({super.key, required this.year});

  final int year;

  @override
  Widget build(BuildContext context) {
    final color = AppColors.accentPresets
        .firstWhere((p) => p.id == 'violet')
        .dark;
    const ink = AppColors.darkBackground;
    return Semantics(
      button: true,
      child: AppPressable(
        onTap: () => Get.toNamed(AppRoutes.wrapped, arguments: year),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(AppColors.radiusCard),
          ),
          child: Row(
            children: [
              const Icon(CupertinoIcons.sparkles, size: 28, color: ink),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$year özetin hazır',
                      style: AppTypography.headline(color: ink),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Yılını kart kart izle',
                      style: AppTypography.subhead(color: ink),
                    ),
                  ],
                ),
              ),
              const Icon(CupertinoIcons.play_circle_fill, size: 32, color: ink),
            ],
          ),
        ),
      ),
    );
  }
}

/// Özet ekranında yalnızca Aralık (bu yıl) ve Ocak (geçen yıl) aylarında görünür.
class WrappedSeasonBanner extends StatelessWidget {
  const WrappedSeasonBanner({super.key, this.now});

  final DateTime? now;

  static int? seasonYear(DateTime date) => switch (date.month) {
    DateTime.december => date.year,
    DateTime.january => date.year - 1,
    _ => null,
  };

  @override
  Widget build(BuildContext context) {
    final year = seasonYear(now ?? DateTime.now());
    if (year == null) return const SizedBox.shrink();
    final dashboard = Get.find<DashboardController>();
    return Obx(() {
      final hasData = dashboard.transactions.any(
        (t) => t.isExpense && t.date.year == year,
      );
      if (!hasData) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
        child: WrappedEntryCard(year: year),
      );
    });
  }
}
