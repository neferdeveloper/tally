import 'dart:io';

import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../../core/constants/logo_ink.g.dart';
import '../../core/utils/logo_resolver.dart';

/// Logo okunabilirliği.
///
/// Kurumsal logolar şeffaf PNG'dir ama içerikleri her renkte gelir: Trendyol
/// bembeyaz, Garanti koyu yeşil, Starbucks orta tonlu. Tek bir sabit zemin
/// rengi hiçbir zaman hepsini kurtaramaz.
///
/// Kural: arka plan **şeffaf**. Yalnızca logo ile kart zemini arasındaki
/// kontrast 3:1'in altına düşerse, logonun arkasına ters tonlu yumuşak bir
/// "tablet" çizilir. Ölçümler derleme zamanında `logo_ink.g.dart` içine
/// yazıldığı için çalışma anında görüntü çözme maliyeti yoktur.
abstract final class LogoInk {
  /// Koyu tema kart zemini (#1E1A17) relatif parlaklığı.
  static const double _darkSurface = 0.0107;

  /// Açık tema kart zemini (#FFFFFF) relatif parlaklığı.
  static const double _lightSurface = 1.0;

  static const double minContrast = 3.0;

  static LogoInkData? dataFor(String? assetPath) {
    if (assetPath == null) return null;
    return logoInkData[assetPath];
  }

  /// Logonun içerik parlaklığı (0 = siyah, 1 = beyaz). Bilinmiyorsa null.
  static double? luminanceOf({String? assetPath, String? name}) {
    final path = assetPath ?? (name == null ? null : LogoResolver.getLocalAssetLogo(name));
    return dataFor(path)?.luminance;
  }

  /// Arka planla kontrast yetersiz mi? (şeffaf zeminde okunmuyor)
  static bool needsPlate({required double? luminance, required bool isDark}) {
    if (luminance == null) return false;
    final background = isDark ? _darkSurface : _lightSurface;
    final contrast = _contrast(luminance, background);
    return contrast < minContrast;
  }

  /// Kontrast yetersizse logonun arkasına çizilecek ton.
  static Color plateColor(bool isDark) =>
      isDark ? const Color(0xFFF3EDE7) : const Color(0xFF17130F);

  static double _contrast(double a, double b) {
    final high = a > b ? a : b;
    final low = a > b ? b : a;
    return (high + 0.05) / (low + 0.05);
  }
}

/// Ad + yol verilen logoyu doğru boyutta çizer.
///
/// Geniş yazı logoları (Trendyol 512×117) kare kutuya `contain` ile konunca
/// minicik kalıyordu; gerçek piksel oranı bilindiği için `FittedBox` ile kutuyu
/// olabildiğince doldurur.
class BrandLogoImage extends StatelessWidget {
  const BrandLogoImage({
    super.key,
    required this.name,
    this.logoPath,
    this.size = 40,
    this.paddingFactor = 0.06,
  });

  final String name;
  final String? logoPath;
  final double size;
  final double paddingFactor;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final path = _effectivePath();
    final data = LogoInk.dataFor(path);
    final plate = LogoInk.needsPlate(
      luminance: data?.luminance,
      isDark: isDark,
    );
    final inner = size * (1 - paddingFactor * 2);

    final image = _image(path, data);

    final content = image == null
        ? _initials(isDark, inner, plate)
        : Padding(
            padding: EdgeInsets.all(size * paddingFactor),
            child: FittedBox(
              fit: BoxFit.contain,
              child: SizedBox(
                width: (data?.width ?? 100).toDouble(),
                height: (data?.height ?? 100).toDouble(),
                child: image,
              ),
            ),
          );

    if (!plate) return SizedBox(width: size, height: size, child: content);

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: LogoInk.plateColor(isDark),
        borderRadius: BorderRadius.circular(size * 0.28),
      ),
      child: content,
    );
  }

  String? _effectivePath() {
    final explicit = logoPath?.trim();
    if (explicit != null && explicit.isNotEmpty) {
      if (explicit.startsWith('assets/')) return explicit;
      return explicit; // kullanıcı dosyası; ölçüm yok → şeffaf
    }
    return LogoResolver.getLocalAssetLogo(name);
  }

  Widget? _image(String? path, LogoInkData? data) {
    if (path == null) return null;
    if (path.startsWith('assets/')) {
      return Image.asset(
        path,
        fit: BoxFit.contain,
        filterQuality: FilterQuality.medium,
        errorBuilder: (context, error, stack) => const SizedBox.shrink(),
      );
    }
    final file = File(path);
    if (!file.existsSync()) return null;
    return Image.file(
      file,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.medium,
      errorBuilder: (context, error, stack) => const SizedBox.shrink(),
    );
  }

  Widget _initials(bool isDark, double inner, bool plate) {
    final textColor = plate
        ? (isDark ? const Color(0xFF2A211B) : Colors.white)
        : (isDark ? AppColors.darkPrimary : AppColors.lightPrimary);
    return Center(
      child: Text(
        LogoResolver.getInitials(name),
        maxLines: 1,
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: inner * 0.40,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.3,
          color: textColor,
        ),
      ),
    );
  }
}

/// Eski çağrı yerleri için ince sarmalayıcı.
class CompanyLogoTile extends StatelessWidget {
  const CompanyLogoTile({
    super.key,
    required this.name,
    this.logoPath,
    this.size = 40,
    this.categoryIcon,
    this.categoryColor,
    this.radiusFactor = 0.30,
  });

  final String name;
  final String? logoPath;
  final double size;
  final IconData? categoryIcon;
  final Color? categoryColor;
  final double radiusFactor;

  @override
  Widget build(BuildContext context) {
    final hasLogo =
        (logoPath != null && logoPath!.trim().isNotEmpty) ||
        LogoResolver.getLocalAssetLogo(name) != null;

    if (hasLogo) {
      return BrandLogoImage(name: name, logoPath: logoPath, size: size);
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final tint = categoryColor ?? AppColors.accentOf(isDark);
    if (categoryIcon != null) {
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: Color.alphaBlend(
            tint.withValues(alpha: isDark ? 0.22 : 0.13),
            AppColors.surfaceOf(isDark),
          ),
          borderRadius: BorderRadius.circular(size * radiusFactor),
        ),
        child: Icon(categoryIcon, size: size * 0.46, color: tint),
      );
    }
    return BrandLogoImage(name: name, size: size);
  }
}
