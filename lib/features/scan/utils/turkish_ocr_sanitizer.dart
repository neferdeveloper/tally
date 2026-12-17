import 'ocr_text_utils.dart';

/// ML Kit Latin OCR çıktısını Türkçe fiş/fatura diline geri kazandırır.
///
/// Yaklaşım üç katmanlıdır:
///
/// 1. **Yapısal temizlik** — kontrol karakterleri, `\r`, sekme ve 3+ boşluk
///    koşuları normalize edilir (kolon hizası korunur).
/// 2. **Sözlük tabanlı restorasyon** — fiş diline ait kelimeler OCR-tolerant
///    anahtarlarıyla ([OcrTextUtils.wordKey]) eşleştirilip doğru Türkçe
///    biçimlerine döndürülür: `T0PLAM` -> `TOPLAM`, `lPTAL` -> `İPTAL`,
///    `GUNLER` -> `GÜNLER`. Bu yöntem kör karakter değişiminden güvenlidir;
///    yalnızca **tam kelime** eşleşmeleri değişir, ürün adları bozulmaz.
/// 3. **Kalıp düzeltmeleri** — harf harf dizilmiş başlıklar (`T O P L A M`),
///    aralıklı tutarlar (`1.850 , 75`) ve `İ`/`!`/`|` karışıklıkları.
abstract final class TurkishOcrSanitizer {
  /// Fiş/fatura diline ait, yanlış okunması tüm ayrıştırmayı bozan kelimeler.
  ///
  /// Arama anahtarı [OcrTextUtils.wordKey] ile üretilir; değer doğru Türkçe
  /// biçimdir ve satırın büyük/küçük harf düzenine uydurularak geri yazılır.
  static const List<String> _vocabulary = [
    // Toplamlar ve vergi
    'TOPLAM', 'TUTAR', 'TUTARI', 'ÖDENECEK', 'KDV', 'TOPKDV', 'MATRAH',
    'VERGİ', 'İNDİRİM', 'İSKONTO', 'KAMPANYA', 'PUAN',
    // İşlem durumu
    'İPTAL', 'İADE', 'SATIŞ', 'PERAKENDE', 'TAHSİLAT', 'ÖDEME', 'VADE', 'PEŞİN',
    // Ödeme araçları
    'NAKİT', 'KREDİ', 'KARTI', 'BANKA', 'TROY', 'VISA', 'MASTERCARD',
    'PAYCELL', 'MULTINET', 'SODEXO', 'TICKET', 'SETCARD', 'PLUXEE',
    // Belge türleri
    'FİŞ', 'FATURA', 'BELGE', 'ETTN', 'ARŞİV', 'İRSALİYE', 'MAKBUZ', 'SIRA',
    // Üst veri
    'TARİH', 'SAAT', 'KASA', 'OPERATÖR', 'ŞUBE', 'MAĞAZA', 'MÜŞTERİ', 'ADRES',
    'TELEFON', 'ADET', 'MİKTAR', 'BİRİM', 'FİYAT', 'ÜRÜN', 'AÇIKLAMA',
    'PROVİZYON', 'ONAY', 'REFERANS', 'TERMİNAL', 'SİCİL', 'MERSİS', 'IBAN',
    'HESAP', 'SAYFA',
    // Adres bileşenleri
    'MAHALLE', 'MAHALLESİ', 'SOKAK', 'SOKAĞI', 'CADDE', 'CADDESİ', 'BULVAR',
    'BULVARI', 'APARTMANI', 'BLOK', 'KAT', 'DAİRE', 'İLÇE', 'BELDE', 'SİTE',
    'PLAZA', 'KÜME', 'POSTA', 'KODU',
    // Alt bilgi / nezaket
    'TEŞEKKÜRLER', 'GÜNLER', 'BEKLERİZ', 'ALIŞVERİŞ', 'MEMNUNİYETİ',
    'TÜKETİCİ', 'HATTI', 'MALİYE', 'BAKANLIĞI', 'GİB',
  ];

  /// Yalnızca bu etiketler için **bulanık** (Levenshtein ≤ 1) restorasyon yapılır.
  ///
  /// Liste bilerek dardır: ürün adlarının (`PALETTESAÇBOYASI`, `NOODLE`)
  /// yanlışlıkla bir etikete dönüştürülmesi, yanlış bir "ŞOK" tespitinden
  /// daha pahalı bir hatadır.
  static const List<String> _fuzzyVocabulary = [
    'TOPLAM', 'TOPKDV', 'TOPLAMKDV', 'HESAPLANANKDV', 'KDVTUTARI', 'MATRAH',
    'VERGİ', 'İNDİRİM', 'İSKONTO', 'ÖDENECEK', 'ÖDENECEKTUTAR', 'TAHSİLAT',
    'FATURA', 'FATURANO', 'FİŞNO', 'BELGENO', 'İRSALİYE', 'MAKBUZ',
    'PERAKENDE', 'KAMPANYA', 'TARİH', 'SAAT', 'KASA', 'OPERATÖR', 'ŞUBE',
    'MAĞAZA', 'MÜŞTERİ', 'PROVİZYON', 'MİKTAR', 'AÇIKLAMA', 'ÜRÜN',
  ];

  static final Map<String, String> _vocabByKey = {
    for (final word in _vocabulary) OcrTextUtils.wordKey(word): word,
  };

  static final Map<String, String> _fuzzyVocabByKey = {
    for (final word in _fuzzyVocabulary) OcrTextUtils.wordKey(word): word,
  };

  static final RegExp _controlChars = RegExp(r'[\u0000-\u0008\u000B\u000C\u000E-\u001F\u007F]');
  static final RegExp _wordRun = RegExp(r'[A-Za-zÇĞİÖŞÜçğıöşü0-9]{3,}');
  static final RegExp _letter = RegExp(r'[A-Za-zÇĞİÖŞÜçğıöşü]');
  static final RegExp _digit = RegExp(r'[0-9]');
  static final RegExp _hasLowercase = RegExp(r'[a-zçğıöşü]');
  static final RegExp _manySpaces = RegExp(r' {3,}');
  static final RegExp _spaceRun = RegExp(r'\s+');
  static final RegExp _spacedLetters = RegExp(
    r'(?<![A-Za-zÇĞİÖŞÜçğıöşü])([A-Za-zÇĞİÖŞÜçğıöşü])((?:\s[A-Za-zÇĞİÖŞÜçğıöşü]){2,})(?![A-Za-zÇĞİÖŞÜçğıöşü])',
  );

  /// OCR çıktısındaki hatalı Türkçe karakter okumalarını ve yapısal bozuklukları düzeltir.
  static String sanitize(String text) {
    if (text.isEmpty) return text;

    final cleaned = text
        .replaceAll('\r\n', '\n')
        .replaceAll('\r', '\n')
        .replaceAll(_controlChars, '');

    final output = <String>[];
    for (final rawLine in cleaned.split('\n')) {
      var line = rawLine.replaceAll('\t', ' ');
      // Kolon hizasını koru ama 3+ boşluk koşulunu 2'ye indir.
      line = line.replaceAll(_manySpaces, '  ');
      line = _collapseSpacedLetters(line);
      line = _repairNumericGlyphs(line);
      line = _fixKnownPatterns(line);
      line = _restoreVocabulary(line);
      output.add(line);
    }

    return _normalizeAmountSpacing(output.join('\n'));
  }

  /// Harf harf dizilmiş başlıkları birleştirir: `T O P L A M` -> `TOPLAM`.
  ///
  /// Yalnızca 3 ve üzeri tek harfli koşular birleştirilir; `2X LATTE 280,00`
  /// gibi ürün satırları bozulmaz (rakam içeren tokenlar tek harf sayılmaz).
  static String _collapseSpacedLetters(String line) {
    return line.replaceAllMapped(_spacedLetters, (m) => m.group(0)!.replaceAll(_spaceRun, ''));
  }

  /// Sözlüğün yakalayamadığı, sahada gözlemlenmiş özgün bozulma kalıpları.
  static String _fixKnownPatterns(String line) {
    var c = line;

    // Büyük harfler arasına sıkışmış '!' veya '|' aslında 'İ'dir: "B!LG!" -> "BİLGİ".
    // Yalnızca tamamı büyük harfli satırlarda uygulanır; "İndirim!" bozulmaz.
    if (!_hasLowercase.hasMatch(c)) {
      c = c.replaceAllMapped(RegExp(r'([A-ZÇĞÖŞÜ])[!|]'), (m) => '${m.group(1)}İ');
    } else {
      c = c.replaceAllMapped(
        RegExp(r'([A-ZÇĞÖŞÜ])[!|]([A-ZÇĞÖŞÜ])'),
        (m) => '${m.group(1)}İ${m.group(2)}',
      );
    }

    // Satır başındaki "|" İ olarak okunur.
    c = c.replaceAll(RegExp(r'^\|'), 'İ');
    c = c.replaceAll(RegExp(r"\|'"), "İ'");

    // Termal yazıcı lekeleri: TOPKDV / KDV varyantları
    c = c.replaceAll(RegExp(r'\bTORKDV\b', caseSensitive: false), 'TOPKDV');
    c = c.replaceAll(RegExp(r'\bTOPKOV\b', caseSensitive: false), 'TOPKDV');
    c = c.replaceAll(RegExp(r'\bTOPKDN\b', caseSensitive: false), 'TOPKDV');
    c = c.replaceAll(RegExp(r'\bTOPKDI\b', caseSensitive: false), 'TOPKDV');
    c = c.replaceAll(RegExp(r'\bK[0OQ]DV\b', caseSensitive: false), 'KDV');

    // FATURA / FİŞ / TUTAR varyantları
    c = c.replaceAll(RegExp(r'\bFPTURA\b', caseSensitive: false), 'FATURA');
    c = c.replaceAll(RegExp(r'\bFATLRA\b', caseSensitive: false), 'FATURA');
    c = c.replaceAll(RegExp(r'\bTUTRR\b', caseSensitive: false), 'TUTAR');
    c = c.replaceAll(RegExp(r'\bT0PLAM\b', caseSensitive: false), 'TOPLAM');

    // "BİLGİ FİŞİ" kalıbını tek biçime indir
    c = c.replaceAll(
      RegExp(r'\bB[İIiı]LG[İIiı]\s*F[İIiı][ŞSşs][İIiı]?\b', caseSensitive: false),
      'BİLGİ FİŞİ',
    );

    // Kırık toplam etiketi: "TOP LAM", "TOP-LAM"
    c = c.replaceAll(RegExp(r'\bTOP[\s\-]*LAM\b', caseSensitive: false), 'TOPLAM');
    c = c.replaceAll(RegExp(r'\bGENEL[\s\-]*TOPLAM\b', caseSensitive: false), 'GENEL TOPLAM');

    return c;
  }

  /// Rakam bağlamındaki O/Q/l/I harflerini 0/1 yapar; tarih ve tutar okumasını kurtarır.
  ///
  /// `24,5O` → `24,50`, `23.0l.2024` → `23.01.2024`, `1.85O,75` → `1.850,75`.
  /// Ürün adlarına dokunulmaz: yalnızca rakamla komşu veya tarih kalıbındaki harfler değişir.
  static String _repairNumericGlyphs(String line) {
    var c = line;

    c = c.replaceAllMapped(
      RegExp(r'\b(\d{1,2})([./-])([0-9OIl]{1,2})([./-])(\d{2,4})\b'),
      (m) {
        final month = m
            .group(3)!
            .replaceAll('O', '0')
            .replaceAll('I', '1')
            .replaceAll('l', '1');
        return '${m.group(1)}${m.group(2)}$month${m.group(4)}${m.group(5)}';
      },
    );

    c = c.replaceAllMapped(RegExp(r'(\d)[OoQ](\d)'), (m) => '${m.group(1)}0${m.group(2)}');
    c = c.replaceAllMapped(RegExp(r'(\d)[OoQ]([.,]\d)'), (m) => '${m.group(1)}0${m.group(2)}');
    c = c.replaceAllMapped(RegExp(r'([.,]\d*)[OoQ]\b'), (m) => '${m.group(1)}0');
    c = c.replaceAllMapped(RegExp(r'(\d)[lI](?=\d)'), (m) => '${m.group(1)}1');

    return c;
  }

  /// Sözlük tabanlı Türkçe kelime restorasyonu.
  ///
  /// Önce birebir OCR anahtarı eşleşmesi denenir; bulunamazsa yalnızca dar
  /// [_fuzzyVocabulary] kümesi içinde Levenshtein ≤ 1 (uzun kelimelerde ≤ 2)
  /// aranır. Rakam içeren tokenlarda bulanık arama **kapalıdır**.
  static String _restoreVocabulary(String line) {
    if (line.isEmpty) return line;

    return line.replaceAllMapped(_wordRun, (match) {
      final token = match.group(0)!;
      final key = OcrTextUtils.wordKey(token);
      if (key.isEmpty) return token;

      // 1) Birebir anahtar eşleşmesi
      final exact = _vocabByKey[key];
      if (exact != null) {
        if (exact == token) return token;
        return _matchCaseStyle(token, exact);
      }

      // 2) Bulanık eşleşme (yalnızca kritik etiketler)
      if (key.length < 6 || _digit.hasMatch(token)) return token;
      final allowed = key.length >= 9 ? 2 : 1;

      String? best;
      var bestDistance = allowed + 1;
      for (final entry in _fuzzyVocabByKey.entries) {
        if ((entry.key.length - key.length).abs() > allowed) continue;
        final d = OcrTextUtils.levenshtein(key, entry.key, maxDistance: allowed);
        if (d < bestDistance) {
          bestDistance = d;
          best = entry.value;
          if (d == 0) break;
        }
      }

      if (best == null || bestDistance > allowed) return token;
      if (best == token) return token;
      return _matchCaseStyle(token, best);
    });
  }

  /// [correct] kelimesini [sample]'ın büyük/küçük harf düzenine uydurur.
  static String _matchCaseStyle(String sample, String correct) {
    var upper = 0;
    var lower = 0;
    var firstIsUpper = false;

    for (var i = 0; i < sample.length; i++) {
      final c = sample[i];
      if (!_letter.hasMatch(c)) continue;
      final isUpper = c.toUpperCase() == c && c.toLowerCase() != c;
      if (isUpper) {
        upper++;
        if (upper == 1 && lower == 0) firstIsUpper = true;
      } else {
        lower++;
      }
    }

    if (upper >= lower && upper > 0) return correct.toUpperCase();
    if (firstIsUpper) {
      return correct[0].toUpperCase() + correct.substring(1).toLowerCase();
    }
    return correct.toLowerCase();
  }

  /// Tutarların etrafındaki boşluk gürültüsünü temizler.
  ///
  /// `TOPLAM : * 1.850 , 75` -> `TOPLAM : *1.850,75`
  ///
  /// Kart maskeleri (`451454******1339`) bozulmaz: yıldız yalnızca bir sınır
  /// karakterinden (boşluk / iki nokta / satır başı) sonra geliyorsa temizlenir.
  static String _normalizeAmountSpacing(String text) {
    var c = text;

    // Rakamlar arasına girmiş ayracı bitişik yaz: "1.850 , 75" -> "1.850,75"
    c = c.replaceAllMapped(RegExp(r'(\d)\s+([.,])\s*(\d)'), (m) => '${m.group(1)}${m.group(2)}${m.group(3)}');
    c = c.replaceAllMapped(RegExp(r'(\d)([.,])\s+(\d)'), (m) => '${m.group(1)}${m.group(2)}${m.group(3)}');

    // Ayracın önündeki yıldızı sayıya bitişik yaz: "* 34,50" -> "*34,50"
    c = c.replaceAllMapped(RegExp(r'(?:^|(?<=[\s:]))\*\s+(?=\d)'), (_) => '*');

    return c;
  }
}

