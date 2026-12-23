import '../utils/logo_resolver.dart';

class CompanyPreset {
  final String name;
  final String? logoAsset;

  /// Gider eklerken önerilen kategori. Banka/cüzdan için null: maaş gelir,
  /// kart harcaması veya havale olabilir; tek bir gider kategorisine kilitlenmez.
  final String? defaultCategoryId;
  final List<String> searchTerms;

  /// Banka ve ödeme kuruluşu. Kategori, işlem türüne göre ayrıca seçilir.
  final bool isFinancial;

  const CompanyPreset({
    required this.name,
    this.logoAsset,
    this.defaultCategoryId,
    this.searchTerms = const [],
    this.isFinancial = false,
  });

  /// Seçilen işlem türüne uyan kategori. Finans kuruluşu kategoriyi ezmez.
  String? categoryFor(bool isIncome) {
    if (isFinancial || defaultCategoryId == null) return null;
    return isIncome ? null : defaultCategoryId;
  }
}

abstract final class CompanyPresets {
  static const List<CompanyPreset> all = [
    // Marketler
    CompanyPreset(
      name: 'ŞOK Market',
      logoAsset: null,
      defaultCategoryId: 'market',
      searchTerms: ['sok', 'şok', 'sok market', 'şok market'],
    ),
    CompanyPreset(
      name: 'BİM',
      logoAsset: null,
      defaultCategoryId: 'market',
      searchTerms: ['bim', 'bim market'],
    ),
    CompanyPreset(
      name: 'A101',
      logoAsset: null,
      defaultCategoryId: 'market',
      searchTerms: ['a101', 'a 101', 'a-101'],
    ),
    CompanyPreset(
      name: 'Migros',
      logoAsset: null,
      defaultCategoryId: 'market',
      searchTerms: ['migros', 'migros jet', 'mjet', 'sanal market'],
    ),
    CompanyPreset(
      name: 'CarrefourSA',
      logoAsset: null,
      defaultCategoryId: 'market',
      searchTerms: ['carrefour', 'carrefoursa'],
    ),

    // E-Ticaret & Teslimat
    CompanyPreset(
      name: 'Getir',
      logoAsset: null,
      defaultCategoryId: 'market',
      searchTerms: ['getir', 'getir yemek', 'getir buyuk', 'getirçarşı'],
    ),
    CompanyPreset(
      name: 'Trendyol',
      logoAsset: null,
      defaultCategoryId: 'giyim',
      searchTerms: ['trendyol', 'trendyol yemek', 'trendyol hizli market'],
    ),
    CompanyPreset(
      name: 'Yemeksepeti',
      logoAsset: null,
      defaultCategoryId: 'yemek',
      searchTerms: ['yemeksepeti', 'yemek sepeti', 'banabi'],
    ),
    CompanyPreset(
      name: 'Hepsiburada',
      logoAsset: null,
      defaultCategoryId: 'teknoloji',
      searchTerms: ['hepsiburada', 'hepsi burada'],
    ),
    CompanyPreset(
      name: 'Amazon',
      logoAsset: null,
      defaultCategoryId: 'teknoloji',
      searchTerms: ['amazon', 'prime'],
    ),
    CompanyPreset(
      name: 'N11',
      logoAsset: null,
      defaultCategoryId: 'giyim',
      searchTerms: ['n11'],
    ),

    // Yeme - İçme & Kafe
    CompanyPreset(
      name: 'Starbucks',
      logoAsset: null,
      defaultCategoryId: 'yemek',
      searchTerms: ['starbucks', 'kahve', 'starbaks'],
    ),
    CompanyPreset(
      name: 'McDonald\'s',
      logoAsset: null,
      defaultCategoryId: 'yemek',
      searchTerms: ['mcdonalds', 'mc donalds', 'mekdonilds'],
    ),
    CompanyPreset(
      name: 'Burger King',
      logoAsset: null,
      defaultCategoryId: 'yemek',
      searchTerms: ['burger king', 'burgerking', 'burger'],
    ),
    CompanyPreset(
      name: 'Kahve Dünyası',
      logoAsset: null,
      defaultCategoryId: 'yemek',
      searchTerms: ['kahve dunyasi', 'kahve dünyası'],
    ),

    // Dijital & Eğlence
    CompanyPreset(
      name: 'Netflix',
      logoAsset: null,
      defaultCategoryId: 'eglence',
      searchTerms: ['netflix', 'netfliks'],
    ),
    CompanyPreset(
      name: 'Spotify',
      logoAsset: null,
      defaultCategoryId: 'eglence',
      searchTerms: ['spotify', 'spotifay', 'müzik'],
    ),
    CompanyPreset(
      name: 'YouTube',
      logoAsset: null,
      defaultCategoryId: 'eglence',
      searchTerms: ['youtube', 'yutub', 'youtube premium'],
    ),
    CompanyPreset(
      name: 'Apple',
      logoAsset: null,
      defaultCategoryId: 'teknoloji',
      searchTerms: ['apple', 'app store', 'icloud', 'itunes'],
    ),
    CompanyPreset(
      name: 'Google',
      logoAsset: null,
      defaultCategoryId: 'teknoloji',
      searchTerms: ['google', 'google play', 'gsuite', 'drive'],
    ),

    // Ulaşım & Akaryakıt
    CompanyPreset(
      name: 'Shell',
      logoAsset: null,
      defaultCategoryId: 'ulasim',
      searchTerms: ['shell', 'akaryakit', 'benzin'],
    ),
    CompanyPreset(
      name: 'Opet',
      logoAsset: null,
      defaultCategoryId: 'ulasim',
      searchTerms: ['opet', 'benzin'],
    ),
    CompanyPreset(
      name: 'Petrol Ofisi',
      logoAsset: null,
      defaultCategoryId: 'ulasim',
      searchTerms: ['petrol ofisi', 'po'],
    ),
    CompanyPreset(
      name: 'Uber',
      logoAsset: null,
      defaultCategoryId: 'ulasim',
      searchTerms: ['uber', 'taksi'],
    ),
    CompanyPreset(
      name: 'Martı',
      logoAsset: null,
      defaultCategoryId: 'ulasim',
      searchTerms: ['marti', 'martı', 'scooter', 'tag'],
    ),
    CompanyPreset(
      name: 'Pegasus',
      logoAsset: null,
      defaultCategoryId: 'ulasim',
      searchTerms: ['pegasus', 'ucak', 'flypgs'],
    ),
    CompanyPreset(
      name: 'Türk Hava Yolları',
      logoAsset: null,
      defaultCategoryId: 'ulasim',
      searchTerms: ['thy', 'turk hava yollari', 'türk hava yolları'],
    ),

    // Telekomünikasyon
    CompanyPreset(
      name: 'Turkcell',
      logoAsset: null,
      defaultCategoryId: 'faturalar',
      searchTerms: ['turkcell', 'turksel'],
    ),
    CompanyPreset(
      name: 'Vodafone',
      logoAsset: null,
      defaultCategoryId: 'faturalar',
      searchTerms: ['vodafone', 'vodafon'],
    ),
    CompanyPreset(
      name: 'Türk Telekom',
      logoAsset: null,
      defaultCategoryId: 'faturalar',
      searchTerms: ['turk telekom', 'türk telekom', 'ttnet'],
    ),
    CompanyPreset(
      name: 'TurkNet',
      logoAsset: null,
      defaultCategoryId: 'faturalar',
      searchTerms: ['turknet', 'türknet'],
    ),

    // Bankalar & Finans — kategori kilitlemez (maaş, kart, havale hepsi olabilir)
    CompanyPreset(
      name: 'Garanti BBVA',
      logoAsset: null,
      searchTerms: ['garanti', 'garanti bbva', 'bbva'],
      isFinancial: true,
    ),
    CompanyPreset(
      name: 'Ziraat Bankası',
      logoAsset: null,
      searchTerms: ['ziraat', 'ziraat bankasi', 'ziraat bankası'],
      isFinancial: true,
    ),
    CompanyPreset(
      name: 'İş Bankası',
      logoAsset: null,
      searchTerms: ['is bankasi', 'iş bankası', 'isbank', 'maximum'],
      isFinancial: true,
    ),
    CompanyPreset(
      name: 'Yapı Kredi',
      logoAsset: null,
      searchTerms: ['yapi kredi', 'yapı kredi', 'ykb', 'world'],
      isFinancial: true,
    ),
    CompanyPreset(
      name: 'Akbank',
      logoAsset: null,
      searchTerms: ['akbank', 'axess'],
      isFinancial: true,
    ),
    CompanyPreset(
      name: 'QNB',
      logoAsset: null,
      searchTerms: ['qnb', 'qnb finansbank', 'finansbank', 'cardfinans'],
      isFinancial: true,
    ),
    CompanyPreset(
      name: 'VakıfBank',
      logoAsset: null,
      searchTerms: ['vakifbank', 'vakıfbank'],
      isFinancial: true,
    ),
    CompanyPreset(
      name: 'Halkbank',
      logoAsset: null,
      searchTerms: ['halkbank', 'halk bankasi'],
      isFinancial: true,
    ),
    CompanyPreset(
      name: 'Papara',
      logoAsset: null,
      searchTerms: ['papara'],
      isFinancial: true,
    ),
    CompanyPreset(
      name: 'Enpara',
      logoAsset: null,
      searchTerms: ['enpara', 'enpara.com'],
      isFinancial: true,
    ),

    // Yeni dijital servisler ve yemek siparişi
    CompanyPreset(
      name: 'Disney+',
      logoAsset: null,
      defaultCategoryId: 'eglence',
      searchTerms: ['disney', 'disney plus'],
    ),
    CompanyPreset(
      name: 'HBO Max',
      logoAsset: null,
      defaultCategoryId: 'eglence',
      searchTerms: ['hbo', 'hbo max', 'blutv'],
    ),
    CompanyPreset(
      name: 'GAİN',
      logoAsset: null,
      defaultCategoryId: 'eglence',
      searchTerms: ['gain'],
    ),
    CompanyPreset(
      name: 'TOD',
      logoAsset: null,
      defaultCategoryId: 'eglence',
      searchTerms: ['tod tv', 'bein connect'],
    ),
    CompanyPreset(
      name: 'Exxen',
      logoAsset: null,
      defaultCategoryId: 'eglence',
      searchTerms: ['exxen'],
    ),
    CompanyPreset(
      name: 'ChatGPT',
      logoAsset: null,
      defaultCategoryId: 'teknoloji',
      searchTerms: ['chatgpt', 'openai'],
    ),
    CompanyPreset(
      name: 'Claude',
      logoAsset: null,
      defaultCategoryId: 'teknoloji',
      searchTerms: ['claude', 'anthropic'],
    ),
    CompanyPreset(
      name: 'Steam',
      logoAsset: null,
      defaultCategoryId: 'eglence',
      searchTerms: ['steam'],
    ),
    CompanyPreset(
      name: 'PlayStation',
      logoAsset: null,
      defaultCategoryId: 'eglence',
      searchTerms: ['playstation', 'ps plus'],
    ),
    CompanyPreset(
      name: 'Trendyol Go',
      logoAsset: null,
      defaultCategoryId: 'yemek',
      searchTerms: ['trendyol go', 'tgo yemek'],
    ),
    CompanyPreset(
      name: 'Tıkla Gelsin',
      logoAsset: null,
      defaultCategoryId: 'yemek',
      searchTerms: ['tikla gelsin', 'tıkla gelsin'],
    ),
    CompanyPreset(
      name: 'Domino\'s',
      logoAsset: null,
      defaultCategoryId: 'yemek',
      searchTerms: ['dominos', 'domino s'],
    ),
  ];

  /// Popüler hızlı seçim şirketleri (Örn: ŞOK, BİM, A101, Migros vb.)
  static List<CompanyPreset> get popular => [
    all[0], // ŞOK Market
    all[1], // BİM
    all[2], // A101
    all[3], // Migros
    all[5], // Getir
    all[6], // Trendyol
    all[11], // Starbucks
    all[31], // Garanti BBVA
  ];

  /// Kullanıcı yazdıkça eşleşen şirketleri arar
  static List<CompanyPreset> search(String query) {
    final clean = LogoResolver.normalize(query);
    if (clean.isEmpty) return [];

    final matches = <CompanyPreset>[];
    for (final preset in all) {
      final normName = LogoResolver.normalize(preset.name);
      if (normName.contains(clean) || clean.contains(normName)) {
        matches.add(preset);
        continue;
      }
      bool matchedTerm = false;
      for (final term in preset.searchTerms) {
        final normTerm = LogoResolver.normalize(term);
        if (normTerm.contains(clean) || clean.contains(normTerm)) {
          matches.add(preset);
          matchedTerm = true;
          break;
        }
      }
      if (matchedTerm) continue;
    }
    return matches;
  }

  /// Tam isim eşleşmesi (normalize).
  static CompanyPreset? byName(String name) {
    final clean = LogoResolver.normalize(name);
    if (clean.isEmpty) return null;
    for (final preset in all) {
      if (LogoResolver.normalize(preset.name) == clean) return preset;
    }
    return null;
  }
}
