import 'package:flutter/material.dart';

/// Manrope (SIL OFL 1.1) tipografi hiyerarşisi.
/// Tek aile kullanılır; ek dekoratif font yüklenmez.
abstract final class AppTypography {
  static const String fontFamily = 'Manrope';

  static TextStyle largeTitle({required Color color}) => TextStyle(
        fontFamily: fontFamily,
        fontSize: 34,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.5,
        color: color,
      );

  static TextStyle title1({required Color color}) => TextStyle(
        fontFamily: fontFamily,
        fontSize: 28,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.3,
        color: color,
      );

  static TextStyle title2({required Color color}) => TextStyle(
        fontFamily: fontFamily,
        fontSize: 22,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.2,
        color: color,
      );

  static TextStyle headline({required Color color}) => TextStyle(
        fontFamily: fontFamily,
        fontSize: 17,
        fontWeight: FontWeight.w600,
        letterSpacing: 0,
        color: color,
      );

  static TextStyle body({required Color color}) => TextStyle(
        fontFamily: fontFamily,
        fontSize: 17,
        fontWeight: FontWeight.w400,
        letterSpacing: 0,
        color: color,
      );

  static TextStyle callout({required Color color}) => TextStyle(
        fontFamily: fontFamily,
        fontSize: 16,
        fontWeight: FontWeight.w400,
        letterSpacing: 0,
        color: color,
      );

  static TextStyle subhead({required Color color}) => TextStyle(
        fontFamily: fontFamily,
        fontSize: 15,
        fontWeight: FontWeight.w400,
        letterSpacing: 0,
        color: color,
      );

  static TextStyle footnote({required Color color}) => TextStyle(
        fontFamily: fontFamily,
        fontSize: 13,
        fontWeight: FontWeight.w400,
        letterSpacing: 0,
        color: color,
      );

  static TextStyle caption({required Color color}) => TextStyle(
        fontFamily: fontFamily,
        fontSize: 12,
        fontWeight: FontWeight.w400,
        letterSpacing: 0.2,
        color: color,
      );

  /// Bölüm etiketi: küçük, geniş harf aralıklı, büyük harf.
  /// "BUGÜN", "KATEGORİLER" gibi grup başlıkları için.
  static TextStyle eyebrow({required Color color}) => TextStyle(
        fontFamily: fontFamily,
        fontSize: 11,
        fontWeight: FontWeight.w700,
        letterSpacing: 1.3,
        color: color,
      );

  /// Para tutarı. Tabular figürler sayesinde canlı sayaç animasyonunda ve
  /// liste hizalamasında rakamlar zıplamaz.
  static TextStyle money({required Color color, double size = 17}) => TextStyle(
        fontFamily: fontFamily,
        fontSize: size,
        fontWeight: FontWeight.w700,
        letterSpacing: size >= 28 ? -1.2 : -0.2,
        fontFeatures: const [FontFeature.tabularFigures()],
        color: color,
      );
}
