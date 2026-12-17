import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/utils/date_helpers.dart';
import '../../../widgets/ui/app_motion.dart';

/// Her dönem en az 48 dp dokunma alanına sahiptir. Büyük sistem metninde
/// etiketleri kısaltmak yerine ikişer sütuna geçilir.
class PeriodSegmentedControl extends StatelessWidget {
  final PeriodType selected;
  final ValueChanged<PeriodType> onSelected;

  const PeriodSegmentedControl({
    super.key,
    required this.selected,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final surface = AppColors.surfaceOf(dark);
    final primary = AppColors.primaryOf(dark);
    final muted = AppColors.secondaryOf(dark);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        color: AppColors.surfaceVariantOf(dark),
      ),
      child: Padding(
        padding: const EdgeInsets.all(3),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final fontSize = MediaQuery.textScalerOf(context).scale(14);
            final columns = constraints.maxWidth < 17 * fontSize ? 2 : 4;
            return Wrap(
              children: [
                for (final period in PeriodType.values)
                  SizedBox(
                    width: constraints.maxWidth / columns,
                    child: Semantics(
                      selected: selected == period,
                      inMutuallyExclusiveGroup: true,
                      child: TextButton(
                        onPressed: () {
                          if (selected != period) {
                            HapticFeedback.selectionClick();
                          }
                          onSelected(period);
                        },
                        style: TextButton.styleFrom(
                          foregroundColor: selected == period ? primary : muted,
                          backgroundColor: selected == period
                              ? surface
                              : Colors.transparent,
                          side: selected == period
                              ? BorderSide(
                                  color: AppColors.accentOf(dark),
                                  width: 1.5,
                                )
                              : BorderSide.none,
                          minimumSize: const Size(0, 48),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(13),
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 3,
                            vertical: 6,
                          ),
                          animationDuration: AppMotion.durationOf(
                            context,
                            AppMotion.fast,
                          ),
                          textStyle: AppTypography.footnote(color: primary)
                              .copyWith(
                                fontSize: 14,
                                fontWeight: selected == period
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                              ),
                        ),
                        child: Text(switch (period) {
                          PeriodType.daily => 'Gün',
                          PeriodType.weekly => 'Hafta',
                          PeriodType.monthly => 'Ay',
                          PeriodType.yearly => 'Yıl',
                        }),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}
