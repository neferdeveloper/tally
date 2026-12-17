import 'package:flutter/material.dart';

/// Yüksek performanslı ve rafine organik cam arka planı:
/// - Açık Tema: Krem beyaz ile çok açık pastel pembe arasında akıcı gradyan.
/// - Kara Tema: En koyu gri (siyaha çalan) ile çok koyu mavi (siyaha yakın) arasında akıcı gradyan.
/// GPU'yu yormayan statik RepaintBoundary önbelleklemesi ile Liquid Glass efektlerinin
/// 60/120 FPS sabit hızda akmasını sağlar.
class AnimatedGlassBackground extends StatelessWidget {
  final Widget? child;

  const AnimatedGlassBackground({super.key, this.child});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    // Aydınlık Mod: Krem beyaz ile çok açık pastel pembe
    const lightColors = [
      Color(0xFFFFFDF8), // Krem beyaz
      Color(0xFFFDEEF2), // Çok açık pastel pembe
      Color(0xFFFAF6F0), // Yumuşak krem fildişi
      Color(0xFFFDE8EC), // Narin pastel pembe
      Color(0xFFFCF9F3), // Sıcak krem kemik
    ];

    // Kara Tema: En koyu gri (siyaha çalan) ve çok koyu mavi (siyaha yakın)
    const darkColors = [
      Color(0xFF0C0C0F), // En koyu gri (siyaha çalan)
      Color(0xFF050811), // Çok koyu mavi (siyaha yakın)
      Color(0xFF0F0F13), // En koyu antrasit gri
      Color(0xFF070B18), // Çok koyu gece mavisi
      Color(0xFF08080C), // Siyaha çalan koyu gri
    ];

    return RepaintBoundary(
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: isDark ? darkColors : lightColors,
            stops: const [0.0, 0.26, 0.52, 0.78, 1.0],
          ),
        ),
        child: child,
      ),
    );
  }
}
