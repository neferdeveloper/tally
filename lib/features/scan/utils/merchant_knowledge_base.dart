import 'ocr_text_utils.dart';
import 'receipt_line.dart';

/// Marka eşleşmesinin kanıt türü. Puanlama bu türe göre yapılır.
enum MerchantEvidenceSource {
  /// Resmî ünvan parçası: `ŞOK MARKETLER TİCARET A.Ş.`
  legalName,

  /// Alan adı / e-posta: `www.sokmarket.com.tr`
  domain,

  /// Marka sloganı: `HARCA HARCA BİTMEZ` (A101)
  slogan,

  /// Normalize edilmiş birebir takma ad: `migros jet`
  alias,

  /// OCR-tolerant kısa biçim: `A-101`, `A 101`, `B1M`
  compactToken,

  /// Bulanık tek kelime eşleşmesi: `MIGR0S` -> `migros`
  fuzzyWord,
}

/// Bilinen bir satıcı/marka profili.
///
/// Alanların tamamı [OcrTextUtils.asciiFold] uygulanmış (Türkçe karaktersiz,
/// küçük harfli) biçimde yazılmalıdır; eşleştirme bu uzayda yapılır.
class MerchantProfile {
  const MerchantProfile({
    required this.name,
    required this.categoryId,
    this.logoAsset,
    this.aliases = const [],
    this.legalNames = const [],
    this.slogans = const [],
    this.domains = const [],
    this.compactTokens = const [],
    this.fuzzyWords = const [],
    this.companions = const [],
    this.ambiguous = false,
  });

  /// Kullanıcıya gösterilecek kanonik ad.
  final String name;

  /// Uygulama kategori kimliği (`market`, `yemek`, `teknoloji`, ...).
  final String categoryId;

  /// Cihaza gömülü logo varlığı; yoksa `null`.
  final String? logoAsset;

  /// Normalize edilmiş kelime dizisi eşleşmeleri (en uzundan en kısaya denenir).
  final List<String> aliases;

  /// Resmî ünvan parçaları — en güçlü kanıt.
  final List<String> legalNames;

  /// Marka sloganları.
  final List<String> slogans;

  /// Alan adları (`www.` olmadan da eşleşir).
  final List<String> domains;

  /// OCR-tolerant regex ile eşleşen kısa/biçimi bozulabilen adlar (`a101`).
  final List<String> compactTokens;

  /// Tek kelimede bulanık eşleşme yapılacak marka kelimeleri.
  final List<String> fuzzyWords;

  /// [ambiguous] profillerde kısa tokenın kabulü için satırda bulunması
  /// gereken eşlikçi kelimeler.
  final List<String> companions;

  /// Kısa adın adres/genel kelimelerle çakışıp çakışmadığı.
  ///
  /// `true` ise [compactTokens] eşleşmesi adres satırında **asla** kabul
  /// edilmez ve genel kelimelerle çakıştığında [companions] aranır.
  /// ŞOK ↔ `SOK.` (Sokak) vakası tam olarak bu bayrakla çözülür.
  final bool ambiguous;
}

/// Tek bir marka eşleşmesi ve kanıtı.
class MerchantMatch {
  const MerchantMatch({
    required this.profile,
    required this.score,
    required this.evidence,
    required this.lineIndex,
    required this.source,
  });

  final MerchantProfile profile;

  /// 0-100 arası ham puan.
  final double score;

  /// Eşleşmeyi üreten metin parçası (arayüzde "neden bu marka?" şeffaflığı için).
  final String evidence;

  final int lineIndex;
  final MerchantEvidenceSource source;

  /// 0-1 arası güven.
  double get confidence => (score / 100).clamp(0.0, 1.0);

  @override
  String toString() =>
      'MerchantMatch(${profile.name}, ${score.toStringAsFixed(1)}, $source, line $lineIndex)';
}

/// Çevrimdışı marka bilgi tabanı.
///
/// Tasarım ilkeleri:
///
/// 1. **Kanıt yalnızca doğru bölgeden gelir.** Adres, kalem, toplam ve ödeme
///    satırlarından gelen eşleşmeler neredeyse sıfır ağırlık alır.
/// 2. **Kısa ve çok anlamlı adlar korunaklıdır.** `SOK`, `BIM`, `SK` gibi
///    tokenlar [MerchantProfile.ambiguous] ile işaretlenir; adres satırında
///    veya genel bir kelimeyle çakıştığında ancak bir eşlikçi kelime
///    (`market`, `marketler`, `birlesik`) varsa kabul edilir.
/// 3. **Sıralama puana göredir, geliş sırasına göre değil.** Eski
///    implementasyonda `ŞOK` kontrolü `Migros`'tan önce geldiği için adres
///    satırındaki `SOK.` tüm fişi yanlış markaya bağlıyordu.
abstract final class MerchantKnowledgeBase {
  /// Kabul eşiği. Altındaki en iyi aday "bilinmeyen marka" sayılır ve
  /// başlık sezgisine (header heuristics) düşülür.
  static const double acceptThreshold = 30;

  static const Map<MerchantEvidenceSource, double> _baseScores = {
    MerchantEvidenceSource.legalName: 100,
    MerchantEvidenceSource.domain: 92,
    MerchantEvidenceSource.slogan: 88,
    MerchantEvidenceSource.alias: 78,
    MerchantEvidenceSource.compactToken: 60,
    MerchantEvidenceSource.fuzzyWord: 40,
  };

  static const Map<ReceiptLineKind, double> _regionWeights = {
    ReceiptLineKind.header: 1.00,
    ReceiptLineKind.footer: 0.65,
    ReceiptLineKind.contact: 0.65,
    ReceiptLineKind.metadata: 0.50,
    ReceiptLineKind.separator: 0.20,
    ReceiptLineKind.noise: 0.25,
    ReceiptLineKind.address: 0.06,
    ReceiptLineKind.item: 0.04,
    ReceiptLineKind.subtotal: 0.00,
    ReceiptLineKind.total: 0.00,
    ReceiptLineKind.vat: 0.00,
    ReceiptLineKind.payment: 0.00,
  };

  // ------------------------------------------------------------------
  // Market / perakende
  // ------------------------------------------------------------------

  static const List<MerchantProfile> _grocery = [
    MerchantProfile(
      name: 'ŞOK Market',
      categoryId: 'market',
      logoAsset: null,
      aliases: ['sok marketler', 'sok market', 'sok magaza'],
      legalNames: [
        'sok marketler ticaret',
        'sok marketler t a s',
        'sok marketler a s',
      ],
      slogans: ['yeter de artar'],
      domains: ['sokmarket.com.tr', 'sok.com.tr'],
      compactTokens: ['sok'],
      fuzzyWords: ['sok'],
      companions: ['market', 'marketler', 'magaza', 'magazalar', 'ticaret'],
      ambiguous: true,
    ),
    MerchantProfile(
      name: 'BİM',
      categoryId: 'market',
      logoAsset: null,
      aliases: ['bim birlesik magazalar', 'bim market'],
      legalNames: [
        'bim birlesik magazalar',
        'birlesik magazalar',
        'bim stores',
      ],
      domains: ['bim.com.tr'],
      compactTokens: ['bim'],
      fuzzyWords: ['bim'],
      companions: ['birlesik', 'magazalar', 'market', 'magaza'],
      ambiguous: true,
    ),
    MerchantProfile(
      name: 'A101',
      categoryId: 'market',
      logoAsset: null,
      aliases: ['a101 yeni magazacilik'],
      legalNames: ['a101 yeni magazacilik', 'yeni magazacilik a s'],
      slogans: ['harca harca bitmez'],
      domains: ['a101.com.tr'],
      compactTokens: ['a101'],
      fuzzyWords: ['a101'],
    ),
    MerchantProfile(
      name: 'Migros',
      categoryId: 'market',
      logoAsset: null,
      aliases: ['migros jet', 'migros', 'mjet', '5m migros', 'macro center'],
      legalNames: ['migros ticaret a s', 'migros ticaret'],
      slogans: ['iyi yasam', 'iyi gelecek'],
      domains: ['migros.com.tr', 'migrosjet.com.tr', 'sanalmarket.com.tr'],
      fuzzyWords: ['migros', 'migrosjet'],
    ),
    MerchantProfile(
      name: 'CarrefourSA',
      categoryId: 'market',
      logoAsset: null,
      aliases: ['carrefoursa', 'carrefour sa', 'carrefour'],
      legalNames: ['carrefoursa karrefour sabanci', 'haciomer sabanci'],
      domains: ['carrefoursa.com'],
      fuzzyWords: ['carrefoursa', 'carrefour'],
    ),
    MerchantProfile(
      name: 'Metro Market',
      categoryId: 'market',
      aliases: ['metro market', 'metro toptanci', 'metro cash'],
      legalNames: ['metro grossmarket', 'metro toptanci market'],
      domains: ['metro-market.com.tr'],
      fuzzyWords: ['metro'],
    ),
    MerchantProfile(
      name: 'Çağrı Market',
      categoryId: 'market',
      aliases: ['cagri market', 'cagri hipermarket'],
      fuzzyWords: ['cagri'],
    ),
    MerchantProfile(
      name: 'YUNUS Market',
      categoryId: 'market',
      aliases: ['yunus market', 'yunus alisveris'],
    ),
    MerchantProfile(
      name: 'BİMAR Market',
      categoryId: 'market',
      aliases: ['bimar market'],
    ),
    MerchantProfile(
      name: 'Hakmar',
      categoryId: 'market',
      aliases: ['hakmar', 'hak mar'],
      fuzzyWords: ['hakmar'],
    ),
    MerchantProfile(
      name: 'Onur Market',
      categoryId: 'market',
      aliases: ['onur market', 'onur alisveris'],
    ),
    MerchantProfile(
      name: 'KİM Market',
      categoryId: 'market',
      aliases: ['kim market'],
    ),
    MerchantProfile(
      name: 'Gross Market',
      categoryId: 'market',
      aliases: ['gross market', 'gros market'],
    ),
    MerchantProfile(
      name: 'Tarım Kredi Market',
      categoryId: 'market',
      aliases: ['tarim kredi market', 'tarim kredi kooperatifi'],
      legalNames: ['tarim kredi satis magazasi'],
      fuzzyWords: ['tarimkredi'],
    ),
    MerchantProfile(
      name: 'Peynirci Baba',
      categoryId: 'market',
      aliases: ['peynirci baba'],
    ),
  ];

  // ------------------------------------------------------------------
  // E-ticaret, teslimat ve yemek
  // ------------------------------------------------------------------

  static const List<MerchantProfile> _commerce = [
    MerchantProfile(
      name: 'Getir',
      categoryId: 'market',
      logoAsset: null,
      aliases: [
        'getir yemek',
        'getir buyuk',
        'getir carsi',
        'getir su',
        'getir',
      ],
      legalNames: ['getir perakende lojistik', 'getir elektronik'],
      domains: ['getir.com'],
      fuzzyWords: ['getir'],
    ),
    MerchantProfile(
      name: 'Trendyol',
      categoryId: 'giyim',
      logoAsset: null,
      aliases: [
        'trendyol yemek',
        'trendyol hizli market',
        'trendyol go',
        'trendyol',
      ],
      legalNames: ['dsm grup danismanlik', 'trendyol elektronik ticaret'],
      domains: ['trendyol.com'],
      fuzzyWords: ['trendyol'],
    ),
    MerchantProfile(
      name: 'Yemeksepeti',
      categoryId: 'yemek',
      logoAsset: null,
      aliases: ['yemeksepeti', 'yemek sepeti', 'banabi'],
      domains: ['yemeksepeti.com'],
      fuzzyWords: ['yemeksepeti'],
    ),
    MerchantProfile(
      name: 'Hepsiburada',
      categoryId: 'teknoloji',
      logoAsset: null,
      aliases: ['hepsiburada', 'hepsi burada', 'hepsipay'],
      legalNames: ['d market elektronik'],
      domains: ['hepsiburada.com'],
      fuzzyWords: ['hepsiburada'],
    ),
    MerchantProfile(
      name: 'Amazon',
      categoryId: 'teknoloji',
      logoAsset: null,
      aliases: ['amazon', 'amazon prime', 'amazon turkey'],
      domains: ['amazon.com.tr', 'amazon.com'],
      fuzzyWords: ['amazon'],
    ),
    MerchantProfile(
      name: 'N11',
      categoryId: 'giyim',
      logoAsset: null,
      aliases: ['n11'],
      legalNames: ['n11 elektronik ticaret'],
      domains: ['n11.com'],
      compactTokens: ['n11'],
    ),
    MerchantProfile(
      name: 'Pazarama',
      categoryId: 'giyim',
      aliases: ['pazarama'],
      domains: ['pazarama.com'],
    ),
    MerchantProfile(
      name: 'Çiçeksepeti',
      categoryId: 'diger_gider',
      aliases: ['ciceksepeti', 'cicek sepeti'],
      domains: ['ciceksepeti.com'],
    ),
    MerchantProfile(
      name: 'Migros Yemek',
      categoryId: 'yemek',
      aliases: ['migros yemek'],
    ),
    MerchantProfile(
      name: 'Starbucks',
      categoryId: 'kafe',
      logoAsset: null,
      aliases: ['starbucks coffee', 'starbucks'],
      legalNames: ['starbucks kahve'],
      domains: ['starbucks.com.tr'],
      fuzzyWords: ['starbucks'],
    ),
    MerchantProfile(
      name: "McDonald's",
      categoryId: 'yemek',
      logoAsset: null,
      aliases: ['mcdonalds', 'mc donalds', 'mcdonald'],
      domains: ['mcdonalds.com.tr'],
      fuzzyWords: ['mcdonalds'],
    ),
    MerchantProfile(
      name: 'Burger King',
      categoryId: 'yemek',
      logoAsset: null,
      aliases: ['burger king', 'burgerking'],
      domains: ['burgerking.com.tr'],
      fuzzyWords: ['burgerking'],
    ),
    MerchantProfile(
      name: 'Kahve Dünyası',
      categoryId: 'kafe',
      logoAsset: null,
      aliases: ['kahve dunyasi', 'kahvedunyasi'],
      domains: ['kahvedunyasi.com'],
      fuzzyWords: ['kahvedunyasi'],
    ),
    MerchantProfile(
      name: 'Espresso Lab',
      categoryId: 'kafe',
      aliases: ['espresso lab', 'espressolab'],
      fuzzyWords: ['espressolab'],
    ),
    MerchantProfile(
      name: 'Gloria Jean\'s',
      categoryId: 'kafe',
      aliases: ['gloria jeans', 'gloria jean'],
    ),
    MerchantProfile(
      name: 'KFC',
      categoryId: 'yemek',
      aliases: ['kfc'],
      compactTokens: ['kfc'],
      fuzzyWords: ['kfc'],
    ),
    MerchantProfile(
      name: 'Popeyes',
      categoryId: 'yemek',
      aliases: ['popeyes'],
      fuzzyWords: ['popeyes'],
    ),
    MerchantProfile(
      name: 'Pizza Pizza',
      categoryId: 'yemek',
      aliases: ['pizza pizza', 'pizzapizza'],
    ),
    MerchantProfile(
      name: "Domino's Pizza",
      categoryId: 'yemek',
      aliases: ['dominos pizza', 'dominos'],
      fuzzyWords: ['dominos'],
    ),
    MerchantProfile(
      name: 'Little Caesars',
      categoryId: 'yemek',
      aliases: ['little caesars', 'caesars'],
    ),
    MerchantProfile(
      name: 'Simit Sarayı',
      categoryId: 'yemek',
      aliases: ['simit sarayi'],
      fuzzyWords: ['simitsarayi'],
    ),
  ];

  // ------------------------------------------------------------------
  // Teknoloji, giyim, yapı market
  // ------------------------------------------------------------------

  static const List<MerchantProfile> _retail = [
    MerchantProfile(
      name: 'Vatan Bilgisayar',
      categoryId: 'teknoloji',
      aliases: ['vatan bilgisayar', 'vatan'],
      domains: ['vatanbilgisayar.com'],
      fuzzyWords: ['vatanbilgisayar'],
    ),
    MerchantProfile(
      name: 'MediaMarkt',
      categoryId: 'teknoloji',
      aliases: ['mediamarkt', 'media markt'],
      domains: ['mediamarkt.com.tr'],
      fuzzyWords: ['mediamarkt'],
    ),
    MerchantProfile(
      name: 'Teknosa',
      categoryId: 'teknoloji',
      aliases: ['teknosa'],
      legalNames: ['teknosa ic ve dis ticaret'],
      domains: ['teknosa.com'],
      fuzzyWords: ['teknosa'],
    ),
    MerchantProfile(
      name: 'Vestel',
      categoryId: 'teknoloji',
      aliases: ['vestel'],
      domains: ['vestel.com.tr'],
      fuzzyWords: ['vestel'],
    ),
    MerchantProfile(
      name: 'Arçelik',
      categoryId: 'teknoloji',
      aliases: ['arcelik'],
      domains: ['arcelik.com.tr'],
      fuzzyWords: ['arcelik'],
    ),
    MerchantProfile(
      name: 'Beko',
      categoryId: 'teknoloji',
      aliases: ['beko'],
      fuzzyWords: ['beko'],
    ),
    MerchantProfile(
      name: 'Bimeks',
      categoryId: 'teknoloji',
      aliases: ['bimeks'],
    ),
    MerchantProfile(
      name: 'Apple',
      categoryId: 'teknoloji',
      logoAsset: null,
      aliases: ['apple store', 'apple'],
      legalNames: ['apple teknoloji'],
      domains: ['apple.com'],
      fuzzyWords: ['apple'],
    ),
    MerchantProfile(
      name: 'Samsung',
      categoryId: 'teknoloji',
      aliases: ['samsung'],
      domains: ['samsung.com'],
      fuzzyWords: ['samsung'],
    ),
    MerchantProfile(
      name: 'Xiaomi',
      categoryId: 'teknoloji',
      aliases: ['xiaomi', 'mi store'],
      fuzzyWords: ['xiaomi'],
    ),
    MerchantProfile(
      name: 'D&R',
      categoryId: 'egitim',
      aliases: ['d r', 'dr magazin'],
      domains: ['dr.com.tr'],
    ),
    MerchantProfile(
      name: 'İdefix',
      categoryId: 'egitim',
      aliases: ['idefix'],
      domains: ['idefix.com'],
    ),
    MerchantProfile(
      name: 'LC Waikiki',
      categoryId: 'giyim',
      aliases: ['lc waikiki', 'lcw', 'waikiki'],
      legalNames: ['lc waikiki magazacilik'],
      domains: ['lcwaikiki.com'],
      compactTokens: ['lcw'],
      fuzzyWords: ['waikiki'],
    ),
    MerchantProfile(
      name: 'DeFacto',
      categoryId: 'giyim',
      aliases: ['defacto', 'de facto'],
      legalNames: ['defacto perakende ticaret'],
      domains: ['defacto.com'],
      fuzzyWords: ['defacto'],
    ),
    MerchantProfile(
      name: 'Koton',
      categoryId: 'giyim',
      aliases: ['koton'],
      domains: ['koton.com'],
      fuzzyWords: ['koton'],
    ),
    MerchantProfile(
      name: 'Zara',
      categoryId: 'giyim',
      aliases: ['zara'],
      fuzzyWords: ['zara'],
    ),
    MerchantProfile(
      name: 'H&M',
      categoryId: 'giyim',
      aliases: ['h m', 'hm'],
      compactTokens: ['hm'],
    ),
    MerchantProfile(
      name: 'Mavi',
      categoryId: 'giyim',
      aliases: ['mavi jeans', 'mavi'],
      fuzzyWords: ['mavi'],
    ),
    MerchantProfile(
      name: 'Boyner',
      categoryId: 'giyim',
      aliases: ['boyner'],
      domains: ['boyner.com.tr'],
      fuzzyWords: ['boyner'],
    ),
    MerchantProfile(name: 'YKM', categoryId: 'giyim', aliases: ['ykm']),
    MerchantProfile(
      name: 'Flo',
      categoryId: 'giyim',
      aliases: ['flo'],
      fuzzyWords: ['flo'],
    ),
    MerchantProfile(
      name: 'Decathlon',
      categoryId: 'giyim',
      aliases: ['decathlon'],
      domains: ['decathlon.com.tr'],
      fuzzyWords: ['decathlon'],
    ),
    MerchantProfile(
      name: 'Nike',
      categoryId: 'giyim',
      aliases: ['nike'],
      fuzzyWords: ['nike'],
    ),
    MerchantProfile(
      name: 'Adidas',
      categoryId: 'giyim',
      aliases: ['adidas'],
      fuzzyWords: ['adidas'],
    ),
    MerchantProfile(
      name: 'Koçtaş',
      categoryId: 'diger_gider',
      aliases: ['koctas', 'koc tas'],
      domains: ['koctas.com.tr'],
      fuzzyWords: ['koctas'],
    ),
    MerchantProfile(
      name: 'Bauhaus',
      categoryId: 'diger_gider',
      aliases: ['bauhaus'],
      fuzzyWords: ['bauhaus'],
    ),
    MerchantProfile(
      name: 'IKEA',
      categoryId: 'diger_gider',
      aliases: ['ikea'],
      domains: ['ikea.com.tr'],
      fuzzyWords: ['ikea'],
    ),
    MerchantProfile(
      name: 'English Home',
      categoryId: 'diger_gider',
      aliases: ['english home'],
      fuzzyWords: ['englishhome'],
    ),
    MerchantProfile(
      name: 'Madame Coco',
      categoryId: 'diger_gider',
      aliases: ['madame coco'],
    ),
    MerchantProfile(
      name: 'Gratis',
      categoryId: 'saglik',
      aliases: ['gratis'],
      domains: ['gratis.com'],
      fuzzyWords: ['gratis'],
    ),
    MerchantProfile(
      name: 'Watsons',
      categoryId: 'saglik',
      aliases: ['watsons'],
      fuzzyWords: ['watsons'],
    ),
    MerchantProfile(
      name: 'Rossmann',
      categoryId: 'saglik',
      aliases: ['rossmann'],
      fuzzyWords: ['rossmann'],
    ),
  ];

  /// Fatura kesen kurumlar (elektrik, market zinciri fatura başlıkları).
  static const List<MerchantProfile> _utility = [
    MerchantProfile(
      name: 'Aksa Elektrik',
      categoryId: 'faturalar',
      aliases: ['aksa elektrik', 'aksa coruh elektrik'],
      legalNames: [
        'aksa coruh elektrik perakende satis',
        'aksa elektrik perakende satis',
        'aksa coruh elektrik',
      ],
      domains: ['aksacoruh.com', 'aksaelektrik.com'],
      fuzzyWords: ['aksaelektrik', 'aksacoruh'],
    ),
  ];

  // ------------------------------------------------------------------
  // Ulaşım ve akaryakıt
  // ------------------------------------------------------------------

  static const List<MerchantProfile> _transport = [
    MerchantProfile(
      name: 'Shell',
      categoryId: 'ulasim',
      logoAsset: null,
      aliases: ['shell petrol', 'shell', 'turcas petrol'],
      legalNames: ['shell ve turcas petrol'],
      domains: ['shell.com.tr'],
      fuzzyWords: ['shell'],
    ),
    MerchantProfile(
      name: 'Opet',
      categoryId: 'ulasim',
      logoAsset: null,
      aliases: ['opet'],
      legalNames: ['opet petrolculuk'],
      domains: ['opet.com.tr'],
      fuzzyWords: ['opet'],
    ),
    MerchantProfile(
      name: 'Petrol Ofisi',
      categoryId: 'ulasim',
      logoAsset: null,
      aliases: ['petrol ofisi', 'petrolofisi'],
      domains: ['petrolofisi.com.tr'],
      fuzzyWords: ['petrolofisi'],
    ),
    MerchantProfile(
      name: 'BP',
      categoryId: 'ulasim',
      aliases: ['bp petrol'],
      compactTokens: ['bp'],
      ambiguous: true,
      companions: ['petrol', 'akaryakit', 'istasyonu', 'bp'],
    ),
    MerchantProfile(
      name: 'Total',
      categoryId: 'ulasim',
      aliases: ['total istasyonlari', 'total petrol'],
    ),
    MerchantProfile(
      name: 'Aytemiz',
      categoryId: 'ulasim',
      aliases: ['aytemiz'],
      fuzzyWords: ['aytemiz'],
    ),
    MerchantProfile(
      name: 'Marti',
      categoryId: 'ulasim',
      logoAsset: null,
      aliases: ['marti', 'marti tag'],
      domains: ['marti.tech'],
      fuzzyWords: ['marti'],
    ),
    MerchantProfile(
      name: 'Uber',
      categoryId: 'ulasim',
      logoAsset: null,
      aliases: ['uber'],
      domains: ['uber.com'],
      fuzzyWords: ['uber'],
    ),
    MerchantProfile(
      name: 'BiTaksi',
      categoryId: 'ulasim',
      aliases: ['bitaksi', 'bi taksi'],
      fuzzyWords: ['bitaksi'],
    ),
    MerchantProfile(
      name: 'Türk Hava Yolları',
      categoryId: 'ulasim',
      logoAsset: null,
      aliases: ['turk hava yollari', 'anadolu jet', 'ajet'],
      domains: ['thy.com', 'turkishairlines.com'],
      compactTokens: ['thy'],
      fuzzyWords: ['thy'],
    ),
    MerchantProfile(
      name: 'Pegasus',
      categoryId: 'ulasim',
      logoAsset: null,
      aliases: ['pegasus havayollari', 'pegasus'],
      domains: ['flypgs.com'],
      fuzzyWords: ['pegasus'],
    ),
    MerchantProfile(
      name: 'SunExpress',
      categoryId: 'ulasim',
      aliases: ['sunexpress'],
      fuzzyWords: ['sunexpress'],
    ),
    MerchantProfile(
      name: 'İDO',
      categoryId: 'ulasim',
      aliases: ['ido deniz otobusleri'],
      compactTokens: ['ido'],
      ambiguous: true,
      companions: ['deniz', 'otobusleri', 'ido', 'hat'],
    ),
    MerchantProfile(
      name: 'BUDO',
      categoryId: 'ulasim',
      aliases: ['budo'],
      fuzzyWords: ['budo'],
    ),
    MerchantProfile(
      name: 'Otoyol / HGS',
      categoryId: 'ulasim',
      aliases: ['otoyol gecis', 'karayollari', 'hgs yukleme'],
      compactTokens: ['hgs', 'kgs'],
      ambiguous: true,
      companions: ['gecis', 'otoyol', 'kgs', 'hgs', 'karayollari', 'yukleme'],
    ),
  ];

  // ------------------------------------------------------------------
  // Telekom, abonelik ve eğlence
  // ------------------------------------------------------------------

  static const List<MerchantProfile> _digital = [
    MerchantProfile(
      name: 'Turkcell',
      categoryId: 'faturalar',
      logoAsset: null,
      aliases: ['turkcell', 'turkcell odeme', 'gnctrkcll', 'bip'],
      legalNames: ['turkcell iletisim hizmetleri'],
      domains: ['turkcell.com.tr'],
      fuzzyWords: ['turkcell'],
    ),
    MerchantProfile(
      name: 'Vodafone',
      categoryId: 'faturalar',
      logoAsset: null,
      aliases: ['vodafone'],
      legalNames: ['vodafone telekomunikasyon'],
      domains: ['vodafone.com.tr'],
      fuzzyWords: ['vodafone'],
    ),
    MerchantProfile(
      name: 'Türk Telekom',
      categoryId: 'faturalar',
      logoAsset: null,
      aliases: ['turk telekom', 'turktelekom', 'ttnet'],
      legalNames: ['turk telekomunikasyon a s'],
      domains: ['turktelekom.com.tr', 'ttnet.com.tr'],
      fuzzyWords: ['turktelekom', 'ttnet'],
    ),
    MerchantProfile(
      name: 'TurkNet',
      categoryId: 'faturalar',
      logoAsset: null,
      aliases: ['turknet'],
      domains: ['turknet.net.tr'],
      fuzzyWords: ['turknet'],
    ),
    MerchantProfile(
      name: 'Netflix',
      categoryId: 'eglence',
      logoAsset: null,
      aliases: ['netflix'],
      domains: ['netflix.com'],
      fuzzyWords: ['netflix'],
    ),
    MerchantProfile(
      name: 'Spotify',
      categoryId: 'eglence',
      logoAsset: null,
      aliases: ['spotify'],
      domains: ['spotify.com'],
      fuzzyWords: ['spotify'],
    ),
    MerchantProfile(
      name: 'YouTube',
      categoryId: 'eglence',
      logoAsset: null,
      aliases: ['youtube premium', 'youtube'],
      domains: ['youtube.com'],
      fuzzyWords: ['youtube'],
    ),
    MerchantProfile(
      name: 'Google',
      categoryId: 'eglence',
      logoAsset: null,
      aliases: ['google play', 'google one', 'google'],
      domains: ['google.com'],
      fuzzyWords: ['google'],
    ),
    MerchantProfile(
      name: 'BluTV',
      categoryId: 'eglence',
      aliases: ['blutv'],
      fuzzyWords: ['blutv'],
    ),
    MerchantProfile(
      name: 'Exxen',
      categoryId: 'eglence',
      aliases: ['exxen'],
      fuzzyWords: ['exxen'],
    ),
    MerchantProfile(
      name: 'Disney+',
      categoryId: 'eglence',
      aliases: ['disney plus', 'disney'],
      fuzzyWords: ['disney'],
    ),
    MerchantProfile(
      name: 'Steam',
      categoryId: 'eglence',
      aliases: ['steam', 'valve'],
      fuzzyWords: ['steam'],
    ),
    MerchantProfile(
      name: 'PlayStation',
      categoryId: 'eglence',
      aliases: ['playstation', 'sony interactive', 'psn'],
      fuzzyWords: ['playstation'],
    ),
    MerchantProfile(
      name: 'Xbox',
      categoryId: 'eglence',
      aliases: ['xbox', 'microsoft store'],
    ),
    MerchantProfile(
      name: 'Cinemaximum',
      categoryId: 'eglence',
      aliases: [
        'cinemaximum',
        'paribu cineverse',
        'cineverse',
        'biletinial',
        'biletix',
      ],
      fuzzyWords: ['cinemaximum', 'biletix'],
    ),
  ];

  /// Tüm profillerin birleşik listesi.
  static const List<MerchantProfile> all = [
    ..._grocery,
    ..._commerce,
    ..._retail,
    ..._utility,
    ..._transport,
    ..._digital,
  ];

  static final Map<String, RegExp?> _regexCache = {};

  /// Resolves an issuer name to its familiar brand, without using buyer,
  /// address or product text as evidence.
  static String displayName(String name) {
    final clean = name.replaceAll(RegExp(r'\s+'), ' ').trim();
    final matches = detect(ReceiptLineClassifier.classifyAll([clean]));
    if (matches.isNotEmpty && matches.first.score >= acceptThreshold) {
      return matches.first.profile.name;
    }
    final short = clean.replaceFirst(_companySuffix, '').trim();
    return short.length >= 2 ? short : clean;
  }

  static final RegExp _companySuffix = RegExp(
    r'\s+(?:(?:SANAY[İI]\s+VE\s+T[İI]CARET|SAN\.?\s+VE\s+T[İI]C\.?)\s+)?'
    r'(?:ANON[İI]M\s+(?:Ş[İI]RKET[İI]|S[İI]RKET[İI])|'
    r'L[İI]M[İI]TED\s+(?:Ş[İI]RKET[İI]|S[İI]RKET[İI])|'
    r'LTD\.?\s*(?:ŞT[İI]|ST[İI])\.?|A\s*\.?\s*[ŞS]\.?)\s*$',
    caseSensitive: false,
  );

  static RegExp? _regexFor(String token) {
    if (_regexCache.containsKey(token)) return _regexCache[token];
    final regex = OcrTextUtils.buildTolerantRegex(token);
    _regexCache[token] = regex;
    return regex;
  }

  /// Kısa/çok anlamlı tokenın kanıt sayılıp sayılmayacağına karar verir.
  ///
  /// `ŞOK` ↔ `SOK.` (Sokak) vakasının çözümü buradadır:
  /// * adres satırında **asla** kabul edilmez,
  /// * genel kelime listesindeyse eşlikçi kelime (`market`, `marketler`, ...)
  ///   ya da tek kelimelik bir başlık satırı zorunludur.
  static bool _acceptShortToken(
    MerchantProfile profile,
    ReceiptLine line,
    String matched,
  ) {
    if (line.kind == ReceiptLineKind.address) return false;

    if (!profile.ambiguous) return true;

    final key = OcrTextUtils.wordKey(matched);
    if (!ReceiptLineClassifier.nonBrandTokens.contains(key)) return true;

    if (line.tokens.any(profile.companions.contains)) return true;
    if (line.kind == ReceiptLineKind.header && line.tokens.length == 1) {
      return true;
    }

    return false;
  }

  /// Sınıflandırılmış satırlar üzerinde markaları puanlar.
  ///
  /// Puan = `kanıtTabanPuanı × bölgeAğırlığı × konumBonusu`.
  /// Sonuç, puanı en yüksek olandan başlayarak sıralanır; çağıran taraf
  /// [acceptThreshold] ile ilk adayın güvenilir olup olmadığına karar verir.
  static List<MerchantMatch> detect(List<ReceiptLine> lines) {
    final best = <String, MerchantMatch>{};

    for (final line in lines) {
      if (line.phrase.isEmpty) continue;

      final regionWeight = _regionWeights[line.kind] ?? 0.25;
      // Alan adı/e-posta kanıtı bölgeden bağımsızdır: marka adresi fişin
      // altında ya da adres bloğunda yer alır.
      final domainWeight = line.kind == ReceiptLineKind.item ? 0.0 : 0.85;
      final positionBonus = line.index <= 3
          ? 1.10
          : (line.index <= 8 ? 1.05 : 1.0);

      final paddedPhrase = ' ${line.phrase} ';
      final folded = line.folded;

      for (final profile in all) {
        MerchantEvidenceSource? source;
        var evidence = '';
        var weight = regionWeight;

        for (final legal in profile.legalNames) {
          if (paddedPhrase.contains(' $legal ')) {
            source = MerchantEvidenceSource.legalName;
            evidence = legal;
            break;
          }
        }

        if (source == null) {
          for (final domain in profile.domains) {
            final needle = domain.replaceFirst('www.', '');
            if (folded.contains(needle)) {
              source = MerchantEvidenceSource.domain;
              evidence = domain;
              weight = domainWeight;
              break;
            }
          }
        }

        if (source == null) {
          for (final slogan in profile.slogans) {
            if (paddedPhrase.contains(' $slogan ')) {
              source = MerchantEvidenceSource.slogan;
              evidence = slogan;
              break;
            }
          }
        }

        if (source == null) {
          for (final alias in profile.aliases) {
            if (paddedPhrase.contains(' $alias ')) {
              source = MerchantEvidenceSource.alias;
              evidence = alias;
              break;
            }
          }
        }

        if (source == null) {
          for (final token in profile.compactTokens) {
            final regex = _regexFor(token);
            if (regex == null) continue;
            final match = regex.firstMatch(folded);
            if (match == null) continue;
            if (!_acceptShortToken(profile, line, match.group(0)!)) continue;
            source = MerchantEvidenceSource.compactToken;
            evidence = match.group(0)!;
            break;
          }
        }

        if (source == null &&
            profile.fuzzyWords.isNotEmpty &&
            line.isMerchantZone) {
          outer:
          for (final token in line.tokens) {
            if (token.length < 5) continue;
            if (ReceiptLineClassifier.nonBrandTokens.contains(
              OcrTextUtils.wordKey(token),
            )) {
              continue;
            }
            for (final word in profile.fuzzyWords) {
              if (OcrTextUtils.looksLike(token, word)) {
                source = MerchantEvidenceSource.fuzzyWord;
                evidence = token;
                break outer;
              }
            }
          }
        }

        if (source == null) continue;

        final score = _baseScores[source]! * weight * positionBonus;
        final existing = best[profile.name];
        if (existing == null || existing.score < score) {
          best[profile.name] = MerchantMatch(
            profile: profile,
            score: score,
            evidence: evidence,
            lineIndex: line.index,
            source: source,
          );
        }
      }
    }

    final ranked = best.values.toList()
      ..sort((a, b) {
        final byScore = b.score.compareTo(a.score);
        if (byScore != 0) return byScore;
        return a.lineIndex.compareTo(b.lineIndex);
      });
    return ranked;
  }
}
