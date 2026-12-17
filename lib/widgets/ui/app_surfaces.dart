import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_typography.dart';

/// Yuvarlatılmış köşe tanımı. Eski cam şekillerinin yerini alır.
class AppSuperellipse {
  final double borderRadius;

  const AppSuperellipse({this.borderRadius = AppColors.radiusCard});
}

/// Eski cam ayarlarının yer tutucusu; yeni yüzeyler saydamlık kullanmaz.
class AppSurfaceSettings {
  final double? blur;
  final Color? glassColor;
  final double? thickness;
  final double? chromaticAberration;
  final double? lightIntensity;
  final double? saturation;
  final double? refractiveIndex;
  final double? ambientStrength;

  const AppSurfaceSettings({
    this.blur,
    this.glassColor,
    this.thickness,
    this.chromaticAberration,
    this.lightIntensity,
    this.saturation,
    this.refractiveIndex,
    this.ambientStrength,
  });
}

/// Sıcak kâğıt yüzeyi: 1px hairline + iki katmanlı yumuşak gölge.
///
/// Gölge tek başına yükseklik değil "kâğıt kalınlığı" hissi verir; bu yüzden
/// çok düşük opaklıkta ve geniş bulanıklıkta tutulur.
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    this.child,
    this.padding = const EdgeInsets.all(16),
    this.margin,
    this.shape = const AppSuperellipse(),
    this.settings,
    this.useOwnLayer = false,
    this.quality,
    this.clipBehavior = Clip.none,
    this.width,
    this.height,
    this.color,
    this.elevated = true,
  });

  final Widget? child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final AppSuperellipse shape;
  final AppSurfaceSettings? settings;
  final bool useOwnLayer;
  final Object? quality;
  final Clip clipBehavior;
  final double? width;
  final double? height;
  final Color? color;

  /// `false` verilirse gölge çizilmez (liste içi düz satırlar için).
  final bool elevated;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final radius = BorderRadius.circular(shape.borderRadius);
    final surface =
        color ?? (isDark ? AppColors.darkSurface : AppColors.lightSurface);
    final border = isDark ? AppColors.hairlineDark : AppColors.hairlineLight;

    return Padding(
      padding: margin ?? EdgeInsets.zero,
      child: Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: surface,
          borderRadius: radius,
          border: Border.all(color: border, width: 1),
          boxShadow: elevated
              ? [
                  BoxShadow(
                    color: isDark ? AppColors.shadowDark : AppColors.shadowLight,
                    blurRadius: isDark ? 18 : 22,
                    offset: const Offset(0, 8),
                    spreadRadius: isDark ? 2 : 0,
                  ),
                  BoxShadow(
                    color: isDark
                        ? AppColors.shadowDark.withValues(alpha: 0.18)
                        : AppColors.shadowLightStrong,
                    blurRadius: 3,
                    offset: const Offset(0, 1),
                  ),
                ]
              : null,
        ),
        child: Material(
          type: MaterialType.transparency,
          borderRadius: radius,
          clipBehavior: clipBehavior == Clip.none ? Clip.antiAlias : clipBehavior,
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}

/// Düz yüzeyli, dokunma geri bildirimi olan buton kabuğu.
class AppButton extends StatelessWidget {
  const AppButton({
    super.key,
    required this.child,
    this.onTap,
    this.shape = const AppSuperellipse(borderRadius: 12),
    this.useOwnLayer = false,
    this.color,
    this.padding = EdgeInsets.zero,
  });

  final Widget child;
  final VoidCallback? onTap;
  final AppSuperellipse shape;
  final bool useOwnLayer;
  final Color? color;
  final EdgeInsetsGeometry padding;

  static Widget custom({
    Key? key,
    required Widget child,
    VoidCallback? onTap,
    AppSuperellipse shape = const AppSuperellipse(borderRadius: 12),
    bool useOwnLayer = false,
    Color? color,
    EdgeInsetsGeometry padding = EdgeInsets.zero,
    Object? settings,
  }) {
    return AppButton(
      key: key,
      onTap: onTap,
      shape: shape,
      useOwnLayer: useOwnLayer,
      color: color,
      padding: padding,
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final radius = BorderRadius.circular(shape.borderRadius);
    final surface = color ??
        (isDark ? AppColors.darkSurfaceVariant : AppColors.lightSurfaceVariant);
    final border = isDark ? AppColors.hairlineDark : AppColors.hairlineLight;

    return Material(
      color: surface,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(color: border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        borderRadius: radius,
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

/// Dairesel ikon butonu; cam yerine düz yüzey ve ince kenarlık.
class AppIconButton extends StatelessWidget {
  const AppIconButton({
    super.key,
    required this.icon,
    required this.onPressed,
    this.size = 38,
    this.iconSize = 18,
    this.useOwnLayer = false,
    this.backgroundColor,
    this.foregroundColor,
  });

  final Widget icon;
  final VoidCallback? onPressed;
  final double size;
  final double iconSize;
  final bool useOwnLayer;
  final Color? backgroundColor;
  final Color? foregroundColor;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = backgroundColor ??
        (isDark ? AppColors.darkSurfaceVariant : AppColors.lightSurfaceVariant);
    final border = isDark ? AppColors.hairlineDark : AppColors.hairlineLight;

    return Material(
      color: surface,
      shape: CircleBorder(side: BorderSide(color: border)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onPressed,
        customBorder: const CircleBorder(),
        child: SizedBox(
          width: size,
          height: size,
          child: Center(
            child: IconTheme(
              data: IconThemeData(
                size: iconSize,
                color: foregroundColor ??
                    (isDark ? AppColors.darkPrimary : AppColors.lightPrimary),
              ),
              child: icon,
            ),
          ),
        ),
      ),
    );
  }
}

class AppSegment {
  final String label;
  final Widget? icon;

  const AppSegment({required this.label, this.icon});
}

/// Düz, iOS benzeri segment kontrolü. Seçili segment terracotta dolgu alır.
class AppSegmentedControl extends StatelessWidget {
  const AppSegmentedControl({
    super.key,
    required this.segments,
    required this.selectedIndex,
    required this.onSegmentSelected,
    this.height,
  });

  final List<AppSegment> segments;
  final int selectedIndex;
  final ValueChanged<int> onSegmentSelected;
  final double? height;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = isDark ? AppColors.darkSecondary : AppColors.lightSecondary;
    final accent = isDark ? AppColors.darkAccent : AppColors.lightAccent;
    final track =
        isDark ? AppColors.darkSurfaceVariant : AppColors.lightSurfaceVariant;

    return Container(
      height: height,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: track,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isDark ? AppColors.hairlineDark : AppColors.hairlineLight,
        ),
      ),
      child: Row(
        children: List.generate(segments.length, (index) {
          final selected = index == selectedIndex;
          return Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => onSegmentSelected(index),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                curve: Curves.easeOutCubic,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: selected ? accent : Colors.transparent,
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (segments[index].icon != null) ...[
                      IconTheme(
                        data: IconThemeData(
                          size: 15,
                          color: selected ? Colors.white : muted,
                        ),
                        child: segments[index].icon!,
                      ),
                      const SizedBox(width: 5),
                    ],
                    Flexible(
                      child: Text(
                        segments[index].label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.footnote(
                          color: selected ? Colors.white : muted,
                        ).copyWith(
                          fontWeight:
                              selected ? FontWeight.w700 : FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }),
      ),
    );
  }
}

/// İçerik ekranları için düz zemin; cam katman oluşturmaz.
class AppScaffold extends StatelessWidget {
  const AppScaffold({
    super.key,
    this.background,
    required this.body,
    this.bottomBarHeight = 0,
    this.bottomEdgeFade = false,
  });

  final Widget? background;
  final Widget body;
  final double bottomBarHeight;
  final bool bottomEdgeFade;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        background ?? const SizedBox.shrink(),
        body,
      ],
    );
  }
}
