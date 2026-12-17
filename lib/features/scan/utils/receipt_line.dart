import 'ocr_text_utils.dart';

/// Fiş/fatura satırının yapısal rolü.
///
/// Marka tespitinin doğruluğu büyük ölçüde bu sınıflandırmaya bağlıdır:
/// `adres` satırındaki `SOK.` (sokak) kısaltması ile `başlık` satırındaki
/// `ŞOK` markası aynı metinsel biçime sahiptir; ayırt eden tek şey satırın
/// belgedeki görevidir.
enum ReceiptLineKind {
  /// Mağaza/firma ünvanı, slogan, belge başlığı (belgenin üst bloğu)
  header,

  /// Mahalle / cadde / sokak / no / ilçe / il / posta kodu
  address,

  /// Telefon, e-posta, web adresi, müşteri hizmetleri
  contact,

  /// Tarih, saat, fiş no, kasa, operatör, VKN, ETTN, şube kodu...
  metadata,

  /// Ürün/hizmet kalemi (satır sonunda tutar bulunan)
  item,

  /// Ara toplam, mal/hizmet toplam tutarı, matrah
  subtotal,

  /// Genel toplam / ödenecek tutar
  total,

  /// KDV satırları (TOPKDV, HESAPLANAN KDV, %20 ...)
  vat,

  /// Ödeme tipi, kart bilgisi, provizyon/onay numaraları
  payment,

  /// Teşekkür, iade/değişim koşulları, marka web adresi, GİB notları
  footer,

  /// `----------------` benzeri ayraçlar
  separator,

  /// Sınıflandırılamayan / anlamsız satır
  noise,
}

/// Ayrıştırılmış tek bir fiş satırı.
class ReceiptLine {
  const ReceiptLine({
    required this.index,
    required this.raw,
    required this.folded,
    required this.phrase,
    required this.tokens,
    required this.kind,
    required this.amounts,
  });

  /// Belgedeki sıfır tabanlı satır numarası.
  final int index;

  /// OCR'dan gelen (sanitize edilmiş) ham satır — kullanıcıya gösterilir.
  final String raw;

  /// [OcrTextUtils.asciiFold] uygulanmış hâli — regex eşleşmeleri burada yapılır.
  final String folded;

  /// Noktalamasız, boşlukları tekleştirilmiş hâli — alt dize aramaları için.
  final String phrase;

  /// [phrase]'in kelime listesi.
  final List<String> tokens;

  final ReceiptLineKind kind;

  /// Satırda bulunan geçerli tutarlar (tarih/saat/kart gürültüsü ayıklanmış).
  final List<double> amounts;

  bool get isMerchantZone =>
      kind == ReceiptLineKind.header ||
      kind == ReceiptLineKind.footer ||
      kind == ReceiptLineKind.contact ||
      kind == ReceiptLineKind.metadata;

  /// Harf içeren token sayısı (ürün satırı tespiti için).
  int get letterTokenCount =>
      tokens.where((t) => t.contains(RegExp(r'[a-z]'))).length;
}

/// OCR satırlarını belgedeki yapısal rollerine göre sınıflandırır.
///
/// İki geçişli çalışır:
///
/// 1. **İçerik geçişi** — her satır kendi içeriğine göre geçici bir tür alır
///    (adres, üst veri, iletişim, toplam, KDV, ödeme, alt bilgi, ayraç).
/// 2. **Bölge geçişi** — türü belirlenemeyen satırlar, belgedeki ilk "gövde"
///    satırından (kalem/ara toplam/toplam) önce gelip gelmediklerine göre
///    `header` ya da `item`/`noise` olur.
///
/// Bu ayrım markanın **yalnızca başlık bölgesinden** kanıtlanmasını sağlar.
abstract final class ReceiptLineClassifier {
  /// Tek başına adres kanıtı sayılan, başka anlama gelemeyen kelimeler.
  static const Set<String> _unambiguousAddressTokens = {
    'mahallesi',
    'caddesi',
    'sokagi',
    'sokak',
    'bulvari',
    'apartmani',
    'ilce',
    'postakodu',
    'adres',
    'sitesi',
    'plazasi',
  };

  /// Güçlü ama tek başına **yeterli olmayan** adres kelimeleri.
  ///
  /// `MAHALLE BAKKALI` gibi bir işletme adı adres sanılmamalıdır; bu yüzden
  /// ikinci bir kanıt (rakam, ikinci adres kelimesi veya kısaltma noktası)
  /// aranır.
  static const Set<String> _strongAddressTokens = {
    'mahalle',
    'cadde',
    'bulvar',
    'belde',
    'kapi',
  };

  /// Yalnızca **yanında ikinci bir kanıt** varsa adres sayılan kısaltmalar.
  ///
  /// Bu ayrım hayati önemdedir: `ŞOK` markasının OCR biçimi `SOK` ile `Sokak`
  /// kısaltması `SOK.` birebir aynı tokenı üretir. Kısaltma tek başına adres
  /// kanıtı sayılmaz; satırda rakam, ikinci bir adres kelimesi veya kısaltma
  /// noktası da aranır.
  static const Set<String> _weakAddressTokens = {
    'mah',
    'mh',
    'cad',
    'cd',
    'sok',
    'sk',
    'bulv',
    'apt',
    'blok',
    'blv',
    'site',
    'plaza',
    'kume',
    'koy',
    'daire',
  };

  /// Marka tespitinde **asla** kanıt sayılmayan kelimeler.
  ///
  /// Hem adres kısaltmaları hem de genel ticari kelimeler: `MerchantKnowledgeBase`
  /// bulanık eşleşmelerde bu kelimeleri eler.
  static const Set<String> nonBrandTokens = {
    // Adres
    ..._strongAddressTokens,
    ..._weakAddressTokens,
    'kat', 'il', 'sehir', 'semt', 'merkez', 'karsi', 'yani', 'ustu', 'alti',
    // Genel ticari / fiş dili
    'market', 'magaza', 'magazalar', 'alisveris', 'ticaret', 'tic', 'san',
    'sanayi', 'pazarlama', 'paz', 'ithalat', 'ihracat', 'ith', 'ihr', 'ltd',
    'sti', 'as', 'anonim', 'limited', 'sirketi', 'sirket', 'kollektif',
    'komandit', 'isletmesi', 'subesi', 'sube', 'kasa',
    'yeni', 'eski', 'buyuk', 'kucuk', 'super', 'mega', 'ekstra',
    'urun', 'hizmet', 'mal', 'adet', 'miktar', 'birim', 'fiyat', 'tutar',
    'toplam', 'ara', 'genel', 'net', 'odeme', 'nakit', 'kredi', 'kart',
    'karti', 'banka', 'tarih', 'saat', 'fis', 'fatura', 'belge', 'no',
    'kdv', 'vergi', 'indirim', 'iade', 'iptal', 'musteri', 'sayin', 'bilgi',
    'fisi', 'perakende', 'satis', 'satisi', 'yiyecek', 'icecek', 'gida',
    'temizlik', 'kozmetik', 'elektronik', 'tekstil', 'giyim', 'ayakkabi',
    'kirtasiye', 'eczane', 'eczanesi', 'petrol', 'akaryakit', 'otomotiv',
    'insaat', 'nakliyat', 'lojistik', 'turizm', 'seyahat', 'yayincilik',
    'basim', 'reklam', 'danismanlik', 'muhendislik', 'yazilim', 'bilisim',
    'iletisim', 'telekom', 'gsm', 'enerji', 'elektrik', 'dogalgaz', 'su',
    'depo', 'antrepo', 'ofis', 'buro', 'atolye', 'fabrika',
    'tel', 'telefon', 'faks', 'fax', 'web', 'mail', 'www', 'com', 'tr',
    'org', 'gov', 'gib', 'maliye', 'bakanligi', 'tesekkur',
    'gunler', 'bekleriz', 'iyi', 'siparis', 'irsaliye', 'makbuz',
    'tanesi', 'oran', 'oranli', 'pesin', 'taksit', 'provizyon',
    'onay', 'referans', 'terminal', 'operator', 'kasiyer', 'sira', 'sayfa',
    'ettn', 'uuid', 'vkn', 'tckn', 'mersis', 'sicil', 'kep', 'iban', 'hesap',
    'vade', 'vadesi', 'kesilen', 'teslim', 'alan', 'veren', 'yapan', 'bank',
    'yi', 'ye', 'da', 'de', 've', 'ile',
    // Sayı ve yazı ile tutar kelimeleri ("BİR BİN BEŞ YÜZ TÜRK LİRASI").
    // `BİN` ↔ `BİM` karışıklığı gerçek fişlerde en sık görülen yanlış
    // pozitiflerden biridir; bu kelimeler asla marka kanıtı sayılmaz.
    'bir', 'iki', 'uc', 'dort', 'bes', 'yedi', 'sekiz', 'dokuz',
    'on', 'yirmi', 'otuz', 'kirk', 'elli', 'altmis', 'yetmis', 'seksen',
    'doksan', 'yuz', 'bin', 'milyon', 'milyar', 'trilyon', 'turk', 'lirasi',
    'lira', 'kurus', 'toplamda', 'yalniz',
  };

  static final RegExp _separatorLine = RegExp(r'^[\s\-=_~.*#]{4,}$');
  static final RegExp _postalCode = RegExp(r'\b\d{5}\b');
  static final RegExp _cityPair = RegExp(r'^[a-zçğıöşü ]+/[a-zçğıöşü ]+$');
  static final RegExp _phone = RegExp(r'\+?\d[\d\s().-]{8,}\d');
  static final RegExp _email = RegExp(r'[\w.+-]+@[\w-]+\.[\w.]+');
  static final RegExp _url = RegExp(
    r'(?:www\.|https?://|[\w-]+\.(?:com|net|org|tr|co)\b)',
  );
  static final RegExp _maskedCard = RegExp(r'\d{0,8}\*{2,}\d{2,6}');
  static final RegExp _tableHeaderWords = RegExp(
    r'\b(?:urun|aciklama|adet|miktar|birim|fiyat|tutar|mal|hizmet|toplam)\b',
  );

  static const List<String> _bankOrCardKeywords = [
    'banka',
    'bank',
    'kredi karti',
    'kredi kart',
    'k karti',
    'k kart',
    'visa',
    'mastercard',
    'troy',
    'amex',
    'provizyon',
    'onay no',
    'taksit',
    'pesin',
    'halkbank',
    'akbank',
    'garanti',
    'yapi kredi',
    'ziraat',
    'vakifbank',
    'isbank',
    'is bankasi',
    'qnb',
    'denizbank',
    'finansbank',
    'kuveyt',
    'albaraka',
    'enpara',
    'papara',
    'puan',
  ];

  static const List<String> _paymentKeywords = [
    'kredi karti',
    'kredi kart',
    'k karti',
    'k kart',
    'kk ',
    'banka karti',
    'bankkart',
    'debit',
    'nakit',
    'nakit ',
    'cash',
    'tahsilat',
    'troy',
    'visa',
    'mastercard',
    'master card',
    'amex',
    'paycell',
    'yemek karti',
    'ticket',
    'sodexo',
    'multinet',
    'setcard',
    'pluxee',
    'hediye ceki',
    'mobil odeme',
    'qr kod',
    'pesin',
    'taksit',
    'provizyon',
    'onay no',
    'temassiz',
    'online odeme',
    'havale',
    ' eft ',
  ];

  static const List<String> _metadataLabels = [
    'tarih',
    'saat',
    'date',
    'time',
    'fis no',
    'fisno',
    'fis numarasi',
    'fatura no',
    'faturano',
    'fatura numarasi',
    'belge no',
    'belgeno',
    'belge turu',
    'ettn',
    'z no',
    'zno',
    'z raporu',
    'kasa',
    'kasa no',
    'opr',
    'operator',
    'kasiyer',
    'sube',
    'sube kodu',
    'magaza',
    'mgz',
    'musteri',
    'tckn',
    'vkn',
    'vergi no',
    'vergi kimlik',
    'vergi dairesi',
    'vdb',
    'mrs',
    'mersis',
    'sicil',
    'kep',
    'iban',
    'hesap no',
    'hesap adi',
    'sira no',
    'provizyon',
    'onay no',
    'ref no',
    'ref.',
    'referans',
    'terminal',
    'tur ',
    'turu',
    'sayfa',
    'senaryo',
    'uuid',
    'barkod',
    'yazar kasa',
    'odeme kaydedici',
    'odeme vadesi',
    'odeme bilgisi',
    'fatura kesilen',
    'fatura tarihi',
    'islem tarihi',
    'islem saati',
    'duzenleme tarihi',
    'duzenleme saati',
    'belge numarasi',
    'puan',
    'vergi dairesi',
    'mukellef',
    'iade no',
    'siparis no',
    'irsaliye no',
  ];

  /// Satırları sınıflandırır.
  static List<ReceiptLine> classifyAll(Iterable<String> rawLines) {
    final provisional = <_Provisional>[
      for (final raw in rawLines) _analyze(raw),
    ];

    // Gövde başlangıcı: ilk kalem/ara toplam/toplam/KDV/ödeme satırı.
    var bodyStart = provisional.length;
    for (var i = 0; i < provisional.length; i++) {
      final p = provisional[i];
      final k = p.kind;
      if (k == ReceiptLineKind.subtotal ||
          k == ReceiptLineKind.total ||
          k == ReceiptLineKind.vat ||
          k == ReceiptLineKind.payment) {
        bodyStart = i;
        break;
      }
      if (k == null && p.amounts.isNotEmpty && p.letterTokenCount >= 1) {
        bodyStart = i;
        break;
      }
    }

    // İlk toplam satırından sonrası ödeme/alt bilgi bölgesidir.
    var totalIndex = -1;
    for (var i = 0; i < provisional.length; i++) {
      if (provisional[i].kind == ReceiptLineKind.total) {
        totalIndex = i;
        break;
      }
    }

    return <ReceiptLine>[
      for (var i = 0; i < provisional.length; i++)
        ReceiptLine(
          index: i,
          raw: provisional[i].raw,
          folded: provisional[i].folded,
          phrase: provisional[i].phrase,
          tokens: provisional[i].tokens,
          kind:
              provisional[i].kind ??
              _resolveUnknown(provisional[i], i, bodyStart, totalIndex),
          amounts: provisional[i].amounts,
        ),
    ];
  }

  static ReceiptLineKind _resolveUnknown(
    _Provisional p,
    int index,
    int bodyStart,
    int totalIndex,
  ) {
    final hasLetters = p.letterTokenCount > 0;

    // Toplam satırından sonra banka/kart adı geçen satırlar ödeme bloğuna aittir.
    if (totalIndex >= 0 && index > totalIndex && hasLetters) {
      if (_bankOrCardKeywords.any(p.phrase.contains)) {
        return ReceiptLineKind.payment;
      }
      return ReceiptLineKind.footer;
    }

    // Gövdeden önce gelen kısa, serbest metin satırları başlık bölgesidir.
    if (index < bodyStart && index < 12 && hasLetters) {
      return ReceiptLineKind.header;
    }

    if (p.amounts.isNotEmpty && p.letterTokenCount >= 1) {
      return ReceiptLineKind.item;
    }
    if (!hasLetters && p.amounts.isNotEmpty) return ReceiptLineKind.payment;

    return ReceiptLineKind.noise;
  }

  // ------------------------------------------------------------------
  // İçerik geçişi
  // ------------------------------------------------------------------

  static final RegExp _letterInToken = RegExp(r'[a-z]');

  /// Yazı ile yazılmış tutar satırları ("BİR BİN BEŞ YÜZ TÜRK LİRASI").
  static final RegExp _amountInWords = RegExp(
    r'\b(?:turk\s+lirasi|lirasi|kurus)\b|'
    r'^(?:(?:bir|iki|uc|dort|bes|alti|yedi|sekiz|dokuz|on|yirmi|otuz|kirk|elli|'
    r'altmis|yetmis|seksen|doksan|yuz|bin|milyon|milyar)\s+){2,}',
  );

  /// Satırın ortasında geçmesi bile satırı kesin olarak üst verisi yapan kelimeler.
  static const Set<String> _strongMetadataWords = {
    'vdb',
    'vkn',
    'tckn',
    'ettn',
    'mersis',
    'iban',
    'kep',
    'uuid',
    'sicil',
    'mrs',
    'kod',
    'kodu',
    'belge',
    'belgeno',
    'senaryo',
    'barkod',
  };

  static final RegExp _leadingDate = RegExp(
    r'^\d{1,2}[./-]\d{1,2}[./-]\d{2,4}',
  );
  static final RegExp _vatLabel = RegExp(
    r'^(?:kdv|topkdv|toplam ?kdv|hesaplanan ?kdv|kdv ?tutari|kdv ?toplami|'
    r'kdv ?miktari|genel ?kdv|vergi|toplam ?vergi|dv|kdv ?si)\b',
  );
  static final RegExp _grossLabel = RegExp(
    r'^(?:odenecek )?(?:kdv|vergi|vergiler) dahil (?:toplam|tutar|tutari)\b',
  );
  static final RegExp _netLabel = RegExp(
    r'^(?:(?:kdv|vergi|vergiler) haric\b|kdv ?matrah(?:i)?\b)',
  );
  static final RegExp _nonMonetaryTotal = RegExp(
    r'^(?:toplam )?(?:tuketim|miktar|adet|puan|kwh|sayac|endeks)\b',
  );
  static final RegExp _paymentAdjustment = RegExp(
    r'^(?:para ?ustu|para ?iadesi|verilen nakit|alinan nakit|onceki bakiye|'
    r'(?:gecmis|onceki) donem (?:borcu|tutari|fatura tutari)|nakit iade|yuvarlama|kalan bakiye)\b',
  );
  static final RegExp _subtotalLabel = RegExp(
    r'\b(?:ara ?toplam|mal ?hizmet ?toplam|toplam ?urun|urun ?toplami|'
    r'mal ?toplami|hizmet ?toplami|kdv ?matrahi|matrah|iskonto|indirim|'
    r'toplam ?adet|toplam ?miktar|ara ?tutar)\b',
  );
  static final RegExp _totalLabel = RegExp(
    r'\b(?:odenecek|genel ?toplam|toplam ?tutar|net ?toplam|toplam|total|'
    r'odenecektutar|tahsil edilecek tutar|fatura tutari|donem borcu|'
    r'odenecek ?miktar|satis ?tutari|genel ?tutar|tutar|'
    r'kdv ?dahil ?tutar|odenmesi gereken)\b',
  );
  static final RegExp _footerLabel = RegExp(
    r'\b(?:iyi ?gunler|tesekkur|bekleriz|tercih ?ettiginiz|bize ?ulasin|'
    r'musteri ?hizmetleri|musteri ?memnuniyeti|iade|degisim|garanti|'
    r'saklayiniz|tekrar|alisveris|gib|maliye|ebelge|alo)\b',
  );

  static _Provisional _analyze(String raw) {
    final trimmed = raw.trim();
    final folded = OcrTextUtils.asciiFold(trimmed);
    final phrase = OcrTextUtils.phrase(trimmed);
    final tokens = phrase.isEmpty ? const <String>[] : phrase.split(' ');
    final amounts = OcrTextUtils.extractAmounts(trimmed);
    final label = _labelOf(folded);

    final letterTokens = tokens
        .where((t) => _letterInToken.hasMatch(t) && t != 'tl' && t != 'try')
        .length;

    return _Provisional(
      raw: trimmed,
      folded: folded,
      phrase: phrase,
      tokens: tokens,
      amounts: amounts,
      letterTokenCount: letterTokens,
      kind: _contentKind(folded, phrase, tokens, label, amounts, raw),
    );
  }

  /// Tutar, yüzde ve para birimi gürültüsü temizlenmiş "etiket" metni.
  static String _labelOf(String folded) {
    final stripped = folded
        .replaceAll(RegExp(r'%\s*\d{1,2}(?:[.,]\d{1,2})?'), ' ')
        .replaceAll(RegExp(r'\d+'), ' ')
        .replaceAll(RegExp(r'\b(?:tl|try)\b'), ' ')
        .replaceAll('₺', ' ')
        .replaceAll(RegExp(r'[*:#]+'), ' ');
    return OcrTextUtils.phrase(stripped);
  }

  static ReceiptLineKind? _contentKind(
    String folded,
    String phrase,
    List<String> tokens,
    String label,
    List<double> amounts,
    String raw,
  ) {
    if (_separatorLine.hasMatch(raw)) return ReceiptLineKind.separator;
    if (phrase.isEmpty) return ReceiptLineKind.noise;

    // Tablo başlığı: "ÜRÜN AÇIKLAMASI ADET FİYAT TOPLAM" -> toplam satırı DEĞİL.
    if (_tableHeaderWords.allMatches(label).length >= 3 && amounts.isEmpty) {
      return ReceiptLineKind.metadata;
    }

    // Üst veri etiketleri (tarihle başlayan satırlar dahil)
    if (_leadingDate.hasMatch(folded)) return ReceiptLineKind.metadata;
    for (final metaLabel in _metadataLabels) {
      if (label.startsWith(metaLabel)) return ReceiptLineKind.metadata;
    }
    // Satır ortasında geçen kesin üst veri belirteçleri ("BÜYÜK MÜKELLEFLER VDB 175...")
    final paddedLabel = ' $label ';
    if (_strongMetadataWords.any((w) => paddedLabel.contains(' $w '))) {
      return ReceiptLineKind.metadata;
    }

    // Yazı ile tutar ("BİR BİN BEŞ YÜZ TÜRK LİRASI") — asla başlık değildir.
    if (_amountInWords.hasMatch(label)) return ReceiptLineKind.metadata;

    // İletişim
    if (_email.hasMatch(raw) || _url.hasMatch(raw)) {
      return ReceiptLineKind.contact;
    }
    if (_phone.hasMatch(folded) && amounts.isEmpty && tokens.length <= 8) {
      return ReceiptLineKind.contact;
    }

    // Beş basamaklı tutar da posta kodu gibi görünür. Mali etiketler
    // belirginken bu satırları adres veya vergi olarak işaretleme.
    if (_nonMonetaryTotal.hasMatch(label)) return ReceiptLineKind.metadata;
    if (_paymentAdjustment.hasMatch(label)) return ReceiptLineKind.payment;
    if (_grossLabel.hasMatch(label)) return ReceiptLineKind.total;
    if (_netLabel.hasMatch(label)) return ReceiptLineKind.subtotal;
    if (amounts.isNotEmpty && _postalCode.hasMatch(folded)) {
      if (_vatLabel.hasMatch(label)) return ReceiptLineKind.vat;
      if (_subtotalLabel.hasMatch(label)) return ReceiptLineKind.subtotal;
      if (_totalLabel.hasMatch(label)) return ReceiptLineKind.total;
    }

    // Adres — gevşek "NO" kuralından ÖNCE çalışmalıdır:
    // "MANOLYA SOK. NO:4/1" adres satırıdır, fiş numarası kaynağı değildir.
    if (_isAddress(tokens, folded)) return ReceiptLineKind.address;

    if (amounts.isEmpty && (label.contains(' no ') || label.endsWith(' no'))) {
      return ReceiptLineKind.metadata;
    }

    // Ödeme
    if (_maskedCard.hasMatch(raw)) return ReceiptLineKind.payment;
    if (_paymentKeywords.any(phrase.contains)) return ReceiptLineKind.payment;

    // Vergi / ara toplam / toplam (sıra önemli: KDV ve ara toplam önce elenir)
    if (label.isNotEmpty) {
      if (_vatLabel.hasMatch(label)) return ReceiptLineKind.vat;
      if (_subtotalLabel.hasMatch(label)) return ReceiptLineKind.subtotal;
      if (_totalLabel.hasMatch(label)) {
        // Tahakkuk sıfırsa extractAmounts onu özellikle atlar. Ancak etiket
        // korunmalı ki önceki brüt toplam ödeme sanılmasın.
        if (amounts.isNotEmpty || OcrTextUtils.endsWithZeroAmount(folded)) {
          return ReceiptLineKind.total;
        }
        // "TOPLAM" tek başına bir satırda, tutar alttaki satırda olabilir.
        if (tokens.length <= 4) return ReceiptLineKind.total;
      }
    }

    if (_footerLabel.hasMatch(label)) return ReceiptLineKind.footer;

    return null;
  }

  /// Satırın adres satırı olup olmadığını belirler.
  ///
  /// Zayıf kısaltmalar (`sok`, `cad`, `mah`) **tek başına yeterli değildir**;
  /// aksi hâlde `ŞOK` markası adres sanılıp yok sayılırdı. Satırda rakam
  /// bulunması da tek başına yeterli **değildir**: `ŞOK ÇİKOLATA 18,75` bir
  /// ürün satırıdır ve adres olarak işaretlenirse kalem listesinden düşer.
  static bool _isAddress(List<String> tokens, String folded) {
    if (tokens.isEmpty) return false;

    if (tokens.any(_unambiguousAddressTokens.contains)) return true;
    if (_postalCode.hasMatch(folded)) return true;
    if (_cityPair.hasMatch(folded.trim())) return true;

    final weakHits = tokens
        .where(
          (t) =>
              _weakAddressTokens.contains(t) ||
              _strongAddressTokens.contains(t),
        )
        .toList();
    if (weakHits.isEmpty) return false;

    // İkinci kanıt 1: birden fazla adres kelimesi ("NAYA SK. CAD. 4")
    if (weakHits.length >= 2) return true;

    for (final word in weakHits) {
      final escaped = RegExp.escape(word);
      // İkinci kanıt 2: kısaltma noktası ("MAHMUTBEY CAD.")
      if (RegExp('\\b$escaped\\s*\\.').hasMatch(folded)) return true;
      // İkinci kanıt 3: numaralı sokak/cadde ("5. SOK", "12-C CAD")
      if (RegExp('\\b\\d{1,5}\\s*[./-]?\\s*$escaped\\b').hasMatch(folded)) {
        return true;
      }
    }

    // İkinci kanıt 4: kapı numarası ("... MAH NO:12")
    return RegExp(r'\bno\s*[:.]?\s*\d').hasMatch(folded);
  }
}

/// Sınıflandırmanın ilk geçişinde üretilen ara sonuç.
class _Provisional {
  const _Provisional({
    required this.raw,
    required this.folded,
    required this.phrase,
    required this.tokens,
    required this.amounts,
    required this.letterTokenCount,
    required this.kind,
  });

  final String raw;
  final String folded;
  final String phrase;
  final List<String> tokens;
  final List<double> amounts;
  final int letterTokenCount;
  final ReceiptLineKind? kind;
}
