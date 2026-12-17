import 'dart:io';
import 'package:flutter/material.dart';
import '../core/utils/logo_resolver.dart';
import 'ui/company_logo_tile.dart';

/// Şirket / kurum / fatura logosu.
///
/// Marka logosu varsa onu gösterir ve sağ alt köşeye küçük bir kategori rozeti
/// (elektrik, eczane, su...) koyar. Logo yoksa fatura ikonunun yanında aynı
/// kategori ikonu durur; o da yoksa kategori ikonu tek başına kalır.
class BrandAvatar extends StatelessWidget {
  final String? companyName;
  final String title;
  final String? logoLocalPath;
  final IconData categoryIcon;
  final Color categoryColor;
  final double size;

  const BrandAvatar({
    super.key,
    required this.title,
    required this.categoryIcon,
    required this.categoryColor,
    this.companyName,
    this.logoLocalPath,
    this.size = 44,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final lookup = (companyName != null && companyName!.trim().isNotEmpty)
        ? companyName!
        : title;
    final asset = LogoResolver.getLocalAssetLogo(lookup);
    final badge = LogoResolver.badgeForName(lookup);
    final userFile = LogoResolver.isUserLogo(logoLocalPath) ? _existingFile(logoLocalPath) : null;
    final file = userFile ?? _existingFile(logoLocalPath);

    Widget main;
    if (userFile != null || asset != null || file != null) {
      // Şeffaf zemin + gerekirse ters tonlu tablet: LogoInk kuralı.
      main = BrandLogoImage(
        name: lookup,
        logoPath: userFile?.path ?? asset ?? file?.path,
        size: size,
      );
    } else if (badge != null) {
      main = _pair(categoryIcon, categoryColor, badge);
    } else {
      main = _single(categoryIcon, categoryColor);
    }

    if ((userFile != null || asset != null || file != null) && badge != null) {
      return SizedBox(
        width: size,
        height: size,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            main,
            Positioned(
              right: -2,
              bottom: -2,
              child: _badgeChip(badge, size * 0.42, isDark),
            ),
          ],
        ),
      );
    }
    return main;
  }

  File? _existingFile(String? path) {
    if (path == null || path.isEmpty || path.startsWith('assets/')) return null;
    final file = File(path);
    return file.existsSync() ? file : null;
  }

  Widget _pair(IconData left, Color leftColor, CategoryBadge badge) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: leftColor.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(size * 0.27),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(left, color: leftColor, size: size * 0.40),
          SizedBox(width: size * 0.02),
          Icon(badge.icon, color: badge.color, size: size * 0.36),
        ],
      ),
    );
  }

  Widget _single(IconData icon, Color color) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(size * 0.27),
      ),
      child: Icon(icon, color: color, size: size * 0.5),
    );
  }

  Widget _badgeChip(CategoryBadge badge, double chip, bool isDark) {
    return Container(
      width: chip,
      height: chip,
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1C1C1E) : Colors.white,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white.withValues(alpha: 0.85), width: 1.4),
      ),
      child: Icon(badge.icon, color: badge.color, size: chip * 0.62),
    );
  }
}
