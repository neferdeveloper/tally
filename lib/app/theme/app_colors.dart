import 'package:flutter/material.dart';

/// Gelir Gider tasarım dili — "Sıcak Kâğıt + Canlı Nabız".
///
/// Kurallar:
/// * Dekoratif gradient yok. Canlılık; hareket, yumuşak gölge, tint ve
///   yüksek kontrastlı tek bir vurgu renginden gelir.
/// * Gider tutarları nötr mürekkeple yazılır; kırmızı yalnızca gerçek
///   tehlike (negatif bakiye, silme, doğrulama hatası) için ayrılmıştır.
/// * Vurgu (terracotta) aksiyon ve seçim içindir; mavi (`action`) yalnızca
///   tarama/AI gibi seyrek, yüksek dikkat isteyen CTA'larda kullanılır.
abstract final class AppColors {
  // --- Dark Mode (sıcak siyah) ---
  static const Color darkBackground = Color(0xFF14110F);
  static const Color darkSurface = Color(0xFF1E1A17);
  static const Color darkSurfaceVariant = Color(0xFF2A2521);
  static const Color darkPrimary = Color(0xFFF7F3EF);

  /// İkincil metin: 12-13px gövdede koyu zeminde okunur kalması için
  /// yeterince açık tutulur (eski #A79889 ekran görüntüsünde soluk kalıyordu).
  static const Color darkSecondary = Color(0xFFC0B2A2);
  static const Color darkIncome = Color(0xFF6FD08C);
  static const Color darkExpense = Color(0xFFF7F3EF);
  static const Color darkDanger = Color(0xFFFF6B5E);
  static const Color darkAction = Color(0xFF7C9BFF);

  // --- Light Mode (sıcak kâğıt) ---
  static const Color lightBackground = Color(0xFFFAF8F6);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightSurfaceVariant = Color(0xFFF0EAE3);
  static const Color lightPrimary = Color(0xFF141210);
  static const Color lightSecondary = Color(0xFF655B51);
  static const Color lightIncome = Color(0xFF1E7349);
  static const Color lightExpense = Color(0xFF141210);
  static const Color lightDanger = Color(0xFFC4392A);
  static const Color lightAction = Color(0xFF244EFD);

  // --- Kullanıcı seçebilir vurgu rengi ---
  // `darkAccent`/`lightAccent` sabit değil; Ayarlar > Görünüm > Vurgu Rengi
  // ile değiştirildiğinde tüm uygulama aynı anda yeni rengi kullanır.
  static const List<AccentPreset> accentPresets = [
    AccentPreset(
      id: 'terracotta',
      name: 'Terracotta',
      light: Color(0xFFE8462B),
      dark: Color(0xFFFF6A4D),
    ),
    AccentPreset(
      id: 'ocean',
      name: 'Okyanus',
      light: Color(0xFF244EFD),
      dark: Color(0xFF7C9BFF),
    ),
    AccentPreset(
      id: 'teal',
      name: 'Deniz Yeşili',
      light: Color(0xFF0E8C8C),
      dark: Color(0xFF4FD1C5),
    ),
    AccentPreset(
      id: 'emerald',
      name: 'Zümrüt',
      light: Color(0xFF1E7349),
      dark: Color(0xFF6FD08C),
    ),
    AccentPreset(
      id: 'violet',
      name: 'Ametist',
      light: Color(0xFF6B3FD4),
      dark: Color(0xFFB79BFF),
    ),
    AccentPreset(
      id: 'amber',
      name: 'Amber',
      light: Color(0xFF9A6400),
      dark: Color(0xFFE8A23B),
    ),
    AccentPreset(
      id: 'rose',
      name: 'Gül',
      light: Color(0xFFC2185B),
      dark: Color(0xFFFF8FB1),
    ),
  ];

  /// Yeni kurulumda açılan vurgu rengi: okyanus mavisi.
  static const String defaultAccentId = 'ocean';

  static AccentPreset _accent = accentPresets.firstWhere(
    (preset) => preset.id == defaultAccentId,
    orElse: () => accentPresets.first,
  );

  /// Seçili vurgu rengi kimliği (Hive'da bu saklanır).
  static String get accentId => _accent.id;

  static AccentPreset get accentPreset => _accent;

  static void setAccent(String id) {
    _accent = accentPresets.firstWhere(
      (preset) => preset.id == id,
      orElse: () => accentPresets.first,
    );
  }

  static Color get lightAccent => _accent.light;
  static Color get darkAccent => _accent.dark;

  /// Tema bağımsız kısayollar; `isDark ? darkX : lightX` tekrarını azaltır.
  static Color accentOf(bool isDark) => isDark ? darkAccent : lightAccent;
  static Color incomeOf(bool isDark) => isDark ? darkIncome : lightIncome;
  static Color expenseOf(bool isDark) => isDark ? darkExpense : lightExpense;
  static Color actionOf(bool isDark) => isDark ? darkAction : lightAction;
  static Color dangerOf(bool isDark) => isDark ? darkDanger : lightDanger;
  static Color primaryOf(bool isDark) => isDark ? darkPrimary : lightPrimary;
  static Color secondaryOf(bool isDark) =>
      isDark ? darkSecondary : lightSecondary;
  static Color surfaceOf(bool isDark) => isDark ? darkSurface : lightSurface;
  static Color surfaceVariantOf(bool isDark) =>
      isDark ? darkSurfaceVariant : lightSurfaceVariant;

  /// Vurgu renginin zeminde okunur tonu (grafik ve metin için).
  static Color accentOn(bool isDark) => accentOf(isDark);

  /// Ayraç (hairline) renkleri.
  static const Color hairlineLight = Color(0xFFEDE6DE);
  static const Color hairlineDark = Color(0x14FFFFFF);

  static Color hairlineOf(bool isDark) => isDark ? hairlineDark : hairlineLight;

  // --- Yumuşak gölge (iki katmanlı, renkli değil) ---
  static const Color shadowLight = Color(0x0F3A2A1A);
  static const Color shadowLightStrong = Color(0x0A3A2A1A);
  static const Color shadowDark = Color(0x40000000);

  // --- Liquid Glass Parametre Sabitleri (navbar korunur) ---
  static const double glassBlurSigma = 16.0;
  static const double glassOpacityDark = 0.20;
  static const double glassOpacityLight = 0.25;
  static const double glassBorderRadius = 20.0;
  static const Color glassBorderColorDark = Color(0x40FFFFFF);
  static const Color glassBorderColorLight = Color(0x30000000);

  // --- Tarayıcı (kamera üstü koyu zemin) Semantik Renkleri ---
  // Kamera önizlemesi her zaman koyu bir zemin gerektirir; bu yüzden tarayıcı
  // ekranı tema bağımsız, sabit ve **düz** (gradientsiz) bir palet kullanır.
  // Tüm eşleşmeler siyah zemin üzerinde en az 4.5:1 kontrast sağlar.
  static const Color scannerBackdrop = Color(0xFF0D0B0A);
  static const Color scannerSurface = Color(0xFF1C1815);
  static const Color scannerSurfaceRaised = Color(0xFF2A2420);
  static const Color scannerOnSurface = Color(0xFFF7F3EF);
  static const Color scannerMuted = Color(0xFFB6A899);
  static const Color scannerHairline = Color(0x26FFFFFF);
  static const Color scannerScrim = Color(0x99000000);

  /// Vurgu (sıcak mercan): ~11:1 kontrast.
  static const Color scannerAccent = Color(0xFFFF8A6B);

  /// Belge hizalandı / işlem başarılı.
  static const Color scannerReady = Color(0xFF3FBF6A);

  /// Belge aranıyor / dikkat.
  static const Color scannerAttention = Color(0xFFE8A23B);

  /// Hata ve doğrulama uyarıları.
  static const Color scannerDanger = Color(0xFFFF6B5E);

  // --- Etkileşim sabitleri ---
  /// Apple HIG dokunma hedefi alt sınırı (iOS 44pt / Android 48dp).
  static const double minTouchTarget = 44.0;

  /// Bitişik dokunma hedefleri arasındaki en küçük boşluk.
  static const double minTouchSpacing = 8.0;

  /// Durum değişimlerinin animasyon süresi (150-300ms aralığında tutulur).
  static const Duration uiTransition = Duration(milliseconds: 200);

  // --- Köşe yarıçapları ---
  static const double radiusCard = 20;
  static const double radiusSheet = 24;
  static const double radiusInput = 14;
  static const double radiusChip = 999;

  /// Grafik serisi paleti. Sıcak kâğıt zemininde de koyu zeminde de okunur;
  /// ilk renk her zaman ana vurgudur.
  static const List<Color> chartLight = [
    Color(0xFFE8462B),
    Color(0xFF1E7349),
    Color(0xFFE8A23B),
    Color(0xFF244EFD),
    Color(0xFFA5563A),
    Color(0xFF2A7F8C),
  ];

  static const List<Color> chartDark = [
    Color(0xFFFF6A4D),
    Color(0xFF6FD08C),
    Color(0xFFE8A23B),
    Color(0xFF7C9BFF),
    Color(0xFFD98B6C),
    Color(0xFF59C3D1),
  ];

  static List<Color> chartColors(bool isDark) => isDark ? chartDark : chartLight;
}

/// Seçilebilir vurgu rengi.
class AccentPreset {
  const AccentPreset({
    required this.id,
    required this.name,
    required this.light,
    required this.dark,
  });

  final String id;
  final String name;
  final Color light;
  final Color dark;

  Color colorFor(bool isDark) => isDark ? dark : light;
}
