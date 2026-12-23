import 'dart:io';
import 'package:flutter/cupertino.dart';
import 'package:path_provider/path_provider.dart';

/// Logosu olmayan şirket / fatura / eczane kayıtları için ikinci (kategori) ikon.
class CategoryBadge {
  final IconData icon;
  final Color color;

  const CategoryBadge(this.icon, this.color);
}

abstract final class LogoResolver {
  /// Türkçe karakterleri normalize edip küçük harfe ve alt çizgiye çevirir
  static String normalize(String name) {
    var text = name.trim().toLowerCase();
    text = text
        .replaceAll('ı', 'i')
        .replaceAll('ğ', 'g')
        .replaceAll('ü', 'u')
        .replaceAll('ş', 's')
        .replaceAll('ö', 'o')
        .replaceAll('ç', 'c')
        .replaceAll('İ', 'i');

    text = text.replaceAll(RegExp(r'[\s\-.]+'), '_');
    text = text.replaceAll(RegExp(r'[^a-z0-9_]'), '');
    return text;
  }

  /// Cihaza gömülü yerel varlık (asset) logolarının haritası (100% Çevrimdışı)
  static const Map<String, String> localAssetMap = {};

  /// Marka logosu yokken başlığın yanına konacak ikinci ikon.
  /// Elektrik faturası, eczane, su, doğalgaz, okul, belediye vb.
  static const List<(List<String>, CategoryBadge)> keywordBadges = [
    (['elektrik', 'enerji', 'ayedas', 'baskent', 'toroslar', 'akdeniz', 'bedas', 'uedas', 'sedas', 'coruh', 'firat', 'vangedas', 'osmangazi', 'meram', 'dicle', 'aras', 'yesilirmak', 'camlibel', 'kcetas', 'gediz', 'aydem', 'clk', 'enerjisa'], CategoryBadge(CupertinoIcons.bolt_fill, Color(0xFFFFB020))),
    (['dogalgaz', 'dogal_gaz', 'igdas', 'baskentgaz', 'izmirgaz', 'bursagaz', 'esgaz', 'agdas', 'palgaz', 'akmercan', 'kargaz', 'armadas'], CategoryBadge(CupertinoIcons.flame_fill, Color(0xFFFF6B35))),
    (['iski', 'aski', 'izsu', 'buski', 'saski', 'deski', 'maski', 'su_faturasi', 'su_idare'], CategoryBadge(CupertinoIcons.drop_fill, Color(0xFF4A90D9))),
    (['eczane', 'ecza', 'pharmacy'], CategoryBadge(CupertinoIcons.plus_rectangle_fill, Color(0xFF2ED573))),
    (['hastane', 'klinik', 'doktor', 'dis_hekimi', 'saglik', 'laboratuvar'], CategoryBadge(CupertinoIcons.heart_fill, Color(0xFFFF4757))),
    (['okul', 'universite', 'egitim', 'kurs', 'dershane', 'kolej'], CategoryBadge(CupertinoIcons.book_fill, Color(0xFF3742FA))),
    (['belediye', 'vergi', 'sgk', 'bakanlik'], CategoryBadge(CupertinoIcons.building_2_fill, Color(0xFF7B68EE))),
    (['internet', 'fiber', 'wifi'], CategoryBadge(CupertinoIcons.wifi, Color(0xFF1E90FF))),
    (['telefon', 'gsm'], CategoryBadge(CupertinoIcons.phone_fill, Color(0xFF2ED573))),
    (['kira', 'aidat'], CategoryBadge(CupertinoIcons.house_fill, Color(0xFFFF6348))),
    (['market', 'bakkal'], CategoryBadge(CupertinoIcons.cart_fill, Color(0xFF50C878))),
    (['restoran', 'kafe', 'lokanta'], CategoryBadge(CupertinoIcons.placemark_fill, Color(0xFFFF6B35))),
    (['benzin', 'akaryakit', 'yakit'], CategoryBadge(CupertinoIcons.car_fill, Color(0xFF4A90D9))),
    (['sigorta'], CategoryBadge(CupertinoIcons.shield_fill, Color(0xFF7B68EE))),
  ];

  /// Şirket adından doğrudan yerel asset logosunu döndürür (100% Çevrimdışı, 0ms)
  static String? getLocalAssetLogo(String name) {
    final key = normalize(name);
    if (key.isEmpty) return null;

    if (localAssetMap.containsKey(key)) {
      return localAssetMap[key];
    }
    // Yalnız tam kelime eşleşir: "Market" ŞOK'a, "Bimeks" BİM'e dönmesin.
    // Birden çok aday varsa en uzun (en özgül) anahtar kazanır.
    final padded = '_${key}_';
    String? best;
    for (final brand in localAssetMap.keys) {
      if (padded.contains('_${brand}_') && brand.length > (best?.length ?? 0)) {
        best = brand;
      }
    }
    return best == null ? null : localAssetMap[best];
  }

  /// "Elektrik faturası", "X Eczanesi" gibi logosu olmayan kayıtlar için ikon.
  static CategoryBadge? badgeForName(String name) {
    final key = normalize(name);
    if (key.isEmpty) return null;
    for (final entry in keywordBadges) {
      for (final term in entry.$1) {
        if (key.contains(term)) return entry.$2;
      }
    }
    return null;
  }

  /// Şirket adından 1 veya 2 harflik baş harfleri çeker
  static String getInitials(String name) {
    final clean = name.trim();
    if (clean.isEmpty) return '?';
    final parts = clean.split(RegExp(r'\s+'));
    if (parts.length == 1) {
      return parts[0].substring(0, parts[0].length >= 2 ? 2 : 1).toUpperCase();
    }
    return (parts[0][0] + parts[1][0]).toUpperCase();
  }

  /// İki şirket adı aynı kayda mı ait. Çok kısa parçalar yanlış eşleşmesin.
  static bool namesMatch(String a, String b) {
    final ka = normalize(a);
    final kb = normalize(b);
    if (ka.isEmpty || kb.isEmpty) return false;
    if (ka == kb) return true;
    final shorter = ka.length <= kb.length ? ka : kb;
    final longer = ka.length <= kb.length ? kb : ka;
    if (shorter.length < 3) return false;
    if (longer.startsWith('${shorter}_') || longer.endsWith('_$shorter')) return true;
    if (longer.contains('_${shorter}_')) return true;
    return false;
  }

  /// Ayarlardan veya işlemden yüklenen kullanıcı logosu. Hazır asset'ten önce gelir.
  static bool isUserLogo(String? path) {
    if (path == null || path.isEmpty || path.startsWith('assets/')) return false;
    final name = path.split(RegExp(r'[\\/]')).last;
    return name.startsWith('custom_');
  }

  /// Kullanıcının galeriden seçtiği logoyu kalıcı klasöre PNG olarak kopyalar.
  /// Her kayıt yeni dosya adıdır; aynı yolu ezince eski gider resmi önbellekte kalmaz.
  static Future<String?> importCustomLogo(String sourcePath, String companyName) async {
    final key = normalize(companyName);
    if (key.isEmpty) return null;
    try {
      final source = File(sourcePath);
      if (!await source.exists()) return null;
      final docDir = await getApplicationDocumentsDirectory();
      final logosDir = Directory('${docDir.path}/logos');
      if (!await logosDir.exists()) {
        await logosDir.create(recursive: true);
      }
      final stamp = DateTime.now().millisecondsSinceEpoch;
      final dest = File('${logosDir.path}/custom_${key}_$stamp.png');
      await source.copy(dest.path);
      return dest.path;
    } catch (_) {
      return null;
    }
  }

  /// Sırasıyla: kullanıcının logosu, gömülü marka logosu, eskiden indirilmiş dosya.
  /// İnternete çıkmaz.
  static Future<String?> resolveStoredLogo(String companyName) async {
    final key = normalize(companyName);
    if (key.isEmpty) return null;

    try {
      final docDir = await getApplicationDocumentsDirectory();

      // Kullanıcının galeriden eklediği logo, hazır marka logosundan önce gelir.
      final customFile = File('${docDir.path}/logos/custom_$key.png');
      if (await customFile.exists()) return customFile.path;

      final asset = getLocalAssetLogo(companyName);
      if (asset != null) return asset;

      final cached = File('${docDir.path}/logos/$key.png');
      if (await cached.exists()) return cached.path;
    } catch (_) {
      // Depolama okunamazsa logosuz devam edilir.
    }
    return null;
  }
}
