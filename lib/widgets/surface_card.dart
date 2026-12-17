import 'package:flutter/material.dart';

import '../app/theme/app_colors.dart';

/// Kaydırılan içerik için arka plan yakalama ve kırılma gerektirmeyen yüzey.
///
/// Sıcak kâğıt dili: hairline kenarlık + çok yumuşak gölge. Gölge `Material`
/// yerine `Container` ile çizilir; kaydırma sırasında arka planla çakışmaz.
class SurfaceCard extends StatelessWidget {
  const SurfaceCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.borderRadius = AppColors.radiusCard,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final radius = BorderRadius.circular(borderRadius);

    return Container(
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
        borderRadius: radius,
        border: Border.all(
          color: isDark ? AppColors.hairlineDark : AppColors.hairlineLight,
        ),
        boxShadow: [
          BoxShadow(
            color: isDark
                ? AppColors.shadowDark.withValues(alpha: 0.55)
                : AppColors.shadowLightStrong,
            blurRadius: isDark ? 14 : 18,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}
