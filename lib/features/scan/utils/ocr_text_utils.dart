/// OCR metinleri için ortak normalizasyon ve bulanık (fuzzy) eşleştirme araçları.
///
/// Termal yazıcıdan çıkan fişlerde ML Kit Latin modeli harfleri sıkça birbirine
/// karıştırır:
///
/// * `İ` ↔ `1` ↔ `l` ↔ `|` ↔ `!`
/// * `Ş` ↔ `S` ↔ `5` ↔ `$`
/// * `O` ↔ `Ö` ↔ `0` ↔ `Q`
/// * `G` ↔ `Ğ` ↔ `6`
/// * `B` ↔ `8`, `Z` ↔ `2`
///
/// Bu sınıf karşılaştırmaları "görsel benzerlik" uzayına indirger; böylece
/// `T0PLAM`, `TOPLAN`, `TORKDV` gibi bozulmalar tek bir sözlük anahtarına düşer.
///
/// Tasarım notu: Rakamlar **yalnızca kelime bazlı** anahtarlarda harfe dönüştürülür
/// ([wordKey]). Tutar/tarih işlemleri rakamları bozulmadan kullanmak zorundadır,
/// bu yüzden [phrase] rakamlara dokunmaz.
abstract final class OcrTextUtils {
  static final RegExp _combiningMarks = RegExp(r'[\u0300-\u036f]');
  static final RegExp _nonAlphanumeric = RegExp(r'[^a-z0-9]+');
  static final RegExp _multiSpace = RegExp(r' {2,}');

  /// Türkçe aksanlı harfleri ASCII karşılıklarına indirger ve küçük harfe çevirir.
  ///
  /// `İ` → `i` dönüşümü Dart'ın `toLowerCase()` metodunda birleşik aksan
  /// (U+0307) ürettiği için elle, küçük harfe çevirmeden **önce** yapılır.
  static String asciiFold(String input) {
    var s = input
        .replaceAll('İ', 'i')
        .replaceAll('I', 'i')
        .replaceAll('Ş', 's')
        .replaceAll('Ğ', 'g')
        .replaceAll('Ü', 'u')
        .replaceAll('Ö', 'o')
        .replaceAll('Ç', 'c')
        .replaceAll('Â', 'a')
        .replaceAll('Î', 'i')
        .replaceAll('Û', 'u');

    s = s.toLowerCase();

    s = s
        .replaceAll('ş', 's')
        .replaceAll('ı', 'i')
        .replaceAll('ğ', 'g')
        .replaceAll('ü', 'u')
        .replaceAll('ö', 'o')
        .replaceAll('ç', 'c')
        .replaceAll('â', 'a')
        .replaceAll('î', 'i')
        .replaceAll('û', 'u');

    // Birleşik aksan işaretleri (combining diacritics) temizlenir: "i̇" -> "i"
    return s.replaceAll(_combiningMarks, '');
  }

  /// Kalıp/alias karşılaştırmaları için düz metin anahtarı.
  ///
  /// Aksanlar indirgenir, harf-rakam dışı her karakter boşluğa döner ve
  /// boşluklar tekleştirilir. **Rakamlar korunur** (`A101`, `N11`, `5M`).
  static String phrase(String input) {
    final folded = asciiFold(input).replaceAll(_nonAlphanumeric, ' ').trim();
    return folded.replaceAll(_multiSpace, ' ');
  }

  /// Bir satırı karşılaştırılabilir kelime listesine böler.
  static List<String> tokens(String line) {
    final p = phrase(line);
    if (p.isEmpty) return const [];
    return p.split(' ').where((t) => t.isNotEmpty).toList(growable: false);
  }

  /// Satırın "sıkıştırılmış" (boşluk/noktalama içermeyen) hâli.
  ///
  /// `A - 101` -> `a101`, `ŞOK MARKET` -> `sokmarket`.
  static String compact(String line) => phrase(line).replaceAll(' ', '');

  /// Tek bir kelime için OCR-tolerant anahtar.
  ///
  /// Görsel olarak birbirine karışan harf ve rakamlar aynı sınıfa indirgenir:
  /// `B1M`, `BİM`, `BLM` -> `bim`.
  static String wordKey(String input) {
    final folded = asciiFold(input).replaceAll(_nonAlphanumeric, '');
    if (folded.isEmpty) return '';

    final buffer = StringBuffer();
    for (var i = 0; i < folded.length; i++) {
      final c = folded[i];
      switch (c) {
        case '1':
        case 'l':
        case '|':
        case '!':
          buffer.write('i');
        case '0':
          buffer.write('o');
        case '5':
          buffer.write('s');
        case '8':
          buffer.write('b');
        case '2':
          buffer.write('z');
        case '6':
          buffer.write('g');
        case 'q':
          buffer.write('o');
        default:
          buffer.write(c);
      }
    }
    return buffer.toString();
  }

  /// Sınırlı Levenshtein mesafesi.
  ///
  /// [maxDistance] aşıldığı anda erken çıkış yapılır; fiş metinlerinde binlerce
  /// kelime karşılaştırıldığı için bu, gereksiz hesap maliyetini keser.
  static int levenshtein(String a, String b, {int maxDistance = 0x7fffffff}) {
    if (a == b) return 0;
    if (a.isEmpty) return b.length;
    if (b.isEmpty) return a.length;
    if ((a.length - b.length).abs() > maxDistance) return maxDistance + 1;

    var previous = List<int>.generate(b.length + 1, (i) => i, growable: false);
    var current = List<int>.filled(b.length + 1, 0, growable: false);

    for (var i = 1; i <= a.length; i++) {
      current[0] = i;
      final ac = a.codeUnitAt(i - 1);
      var rowMin = i;

      for (var j = 1; j <= b.length; j++) {
        final cost = ac == b.codeUnitAt(j - 1) ? 0 : 1;

        var best = previous[j] + 1; // silme
        final insertion = current[j - 1] + 1; // ekleme
        if (insertion < best) best = insertion;
        final substitution = previous[j - 1] + cost; // değiştirme
        if (substitution < best) best = substitution;

        current[j] = best;
        if (best < rowMin) rowMin = best;
      }

      if (rowMin > maxDistance) return maxDistance + 1;

      final swap = previous;
      previous = current;
      current = swap;
    }

    return previous[b.length];
  }

  /// İki kelimenin OCR hataları göz önüne alındığında aynı sayılıp sayılmayacağı.
  ///
  /// Kısa kelimelerde (< 4 karakter) bulanıklık **kapatılır**: `sok` ↔ `sk`
  /// gibi eşleşmeler adres kısaltmalarında çok sık yanlış pozitif üretir.
  static bool looksLike(String a, String b) {
    final x = wordKey(a);
    final y = wordKey(b);
    if (x.isEmpty || y.isEmpty) return false;
    if (x == y) return true;

    final shortest = x.length < y.length ? x.length : y.length;
    if (shortest < 4) return false;

    final allowed = shortest >= 8 ? 2 : 1;
    return levenshtein(x, y, maxDistance: allowed) <= allowed;
  }

  /// Bir alias'ın OCR-tolerant, boşluk/noktalama toleranslı regex'ini üretir.
  ///
  /// **Önemli:** Üretilen kalıp [asciiFold] ile katlanmış metin üzerinde
  /// çalıştırılmalıdır; karakter sınıfları yalnızca ASCII içerir.
  ///
  /// `a101` için `(?<![a-z0-9])[a@4][\s._/-]*[1il|][\s._/-]*[0oq][\s._/-]*[1il|](?![0-9a-z])`
  /// gibi bir kalıp döner. Böylece `A101`, `A-101`, `A 101`, `A1O1` eşleşirken
  /// `BANKA 101`, `SAYFA 101`, `10100` **eşleşmez** (sol/sağ sınır koruması).
  static RegExp? buildTolerantRegex(String alias) {
    final key = phrase(alias).replaceAll(' ', '');
    if (key.isEmpty) return null;

    final buffer = StringBuffer(r'(?<![a-z0-9])');
    for (var i = 0; i < key.length; i++) {
      if (i > 0) buffer.write(r'[\s._/-]*');
      buffer.write(_confusionClass(key[i]));
    }
    buffer.write(r'(?![0-9a-z])');

    try {
      return RegExp(buffer.toString(), caseSensitive: false);
    } catch (_) {
      return null;
    }
  }

  static String _confusionClass(String char) {
    switch (char) {
      case 'a':
        return r'[a@4]';
      case 'b':
        return r'[b8]';
      case 'c':
        return r'[c(]';
      case 'e':
        return r'[e3]';
      case 'g':
        return r'[g6]';
      case 'i':
        return r'[i1l|!]';
      case 'm':
        return r'[m]';
      case 'n':
        return r'[n]';
      case 'o':
        return r'[o0q]';
      case 's':
        return r'[s5$]';
      case 't':
        return r'[t+]';
      case 'u':
      case 'v':
      case 'w':
        return r'[uvw]';
      case 'y':
        return r'[yv]';
      case 'z':
        return r'[z2]';
      case '0':
        return r'[0oq]';
      case '1':
        return r'[1il|]';
      case '2':
        return r'[2z]';
      case '3':
        return r'[3e]';
      case '4':
        return r'[4a]';
      case '5':
        return r'[5s$]';
      case '6':
        return r'[6g]';
      case '8':
        return r'[8b]';
      default:
        return RegExp.escape(char);
    }
  }

  // ---------------------------------------------------------------------
  // Tutar çıkarma
  // ---------------------------------------------------------------------

  static final RegExp _zeroMoney = RegExp(
    r'(?:^|[\s:*₺])0+(?:[,.]0{1,2})?\s*(?:tl|try|₺)?\s*$',
    caseSensitive: false,
  );

  /// Yalnızca toplam etiketinde veya etiket altındaki kısa tutar satırında kullanılır.
  static bool endsWithZeroAmount(String line) => _zeroMoney.hasMatch(line);

  static final RegExp _maskedCard = RegExp(r'\d{0,8}\*{2,}\d{2,6}');
  static final RegExp _longDigitRun = RegExp(r'\b\d{10,}\b');
  static final RegExp _amountPattern = RegExp(
    r'(?:\d{1,3}(?:\.\d{3})+(?:[,.]\d{1,2})?)' // 1.234,56 veya 1.234.56
    r'|(?:\d{1,3}(?:,\d{3})+(?:\.\d{1,2})?)' // 1,234 veya 1,234.56
    r'|(?:\d+(?:[.,]\d{1,2})?)', // 1234 / 1234,56 / 1234.56
  );
  static final RegExp _prefixCurrency = RegExp(
    r'(?:\b(?:tl|try)|₺)\s*$',
    caseSensitive: false,
  );
  static final RegExp _suffixCurrency = RegExp(
    r'^\s*(?:(?:tl|try)\b|₺)',
    caseSensitive: false,
  );
  static final RegExp _spaceGrouped = RegExp(
    r'(?<![\d.,])\d{1,3}(?:[ \u00a0\u202f]\d{3})+[.,]\d{2}(?!\d)',
  );
  static final RegExp _moneyLabel = RegExp(
    r'(?:^|\b(?:toplam|toplami|tutar|tutari|odenecek|matrah|kdv|topkdv|tl|try)|₺)[\s:*₺]*$',
  );

  static final RegExp _uuidLike = RegExp(
    r'\b[0-9a-fA-F]{8}[-_][0-9a-fA-F]{4}[-_][0-9a-fA-F]{4}[-_][0-9a-fA-F]{4}[-_][0-9a-fA-F]{12}\b',
  );
  static final RegExp _isoDate = RegExp(r'\b\d{4}[./-]\d{1,2}[./-]\d{1,2}\b');
  static final RegExp _dayMonthYear = RegExp(
    r'\b\d{1,2}[./-]\d{1,2}[./-]\d{2,4}\b',
  );
  static final RegExp _timeOfDay = RegExp(r'\b\d{1,2}:\d{2}(?::\d{2})?\b');
  static final RegExp _percent = RegExp(r'%\s*\d{1,2}(?:[.,]\d{1,2})?');

  /// Satırdaki tarih, saat, yüzde ve UUID benzeri dizileri temizler.
  ///
  /// Not: `1.50` gibi kısa sayılar **bilerek** tarih sayılmaz; aksi hâlde
  /// `TOPKDV *1.50` satırındaki KDV tutarı kaybolurdu.
  static String stripNoise(String line) {
    return line
        .replaceAll(_uuidLike, ' ')
        .replaceAll(_isoDate, ' ')
        .replaceAll(_dayMonthYear, ' ')
        .replaceAll(_timeOfDay, ' ')
        .replaceAll(_percent, ' ');
  }

  /// Metindeki tüm tutar adaylarını (tarih/saat/kart numarası gürültüsü hariç) bulur.
  ///
  /// Kabul edilen biçimler: `1.234,56`, `1234.56`, `1234,56`.
  ///
  /// **Çıplak tam sayılar tutar sayılmaz** — aksi hâlde VKN (`1750051846`),
  /// telefon ve kart numaraları kalem fiyatına dönüşürdü. Yalnızca `TL/TRY/₺`
  /// ile işaretlenmiş tam sayılar kabul edilir.
  static List<double> extractAmounts(String line) {
    var cleaned = stripNoise(line);
    cleaned = cleaned.replaceAll(_maskedCard, ' ');
    cleaned = cleaned.replaceAll(_longDigitRun, ' ');
    // '1 234,56' geçerli; ürün satırında '2 125,50' ise miktar ve fiyat.
    if (_spaceGrouped.hasMatch(cleaned)) {
      final source = cleaned;
      cleaned = source.replaceAllMapped(_spaceGrouped, (match) {
        final head = asciiFold(source.substring(0, match.start));
        final value = match.group(0)!;
        return _moneyLabel.hasMatch(head)
            ? value.replaceAll(RegExp(r'\s'), '')
            : value;
      });
    }

    final results = <double>[];
    for (final match in _amountPattern.allMatches(cleaned)) {
      final raw = match.group(0)!;
      // Ondalık ayracı olmayan çıplak tam sayılar atlanır (TL/₺ eşlik etmiyorsa).
      if (!raw.contains(',') && !raw.contains('.')) {
        if (!_suffixCurrency.hasMatch(cleaned.substring(match.end)) &&
            !_prefixCurrency.hasMatch(cleaned.substring(0, match.start))) {
          continue;
        }
      }
      final value = parseAmount(raw);
      if (value != null && value > 0) results.add(value);
    }
    return results;
  }

  /// Türk ondalık biçimini `double`'a çevirir.
  ///
  /// `1.234,56` -> `1234.56`, `1234.56` -> `1234.56`, `1.234` -> `1234.0`
  static double? parseAmount(String raw) {
    var clean = raw
        .replaceAll('₺', '')
        .replaceAll('TRY', '')
        .replaceAll('TL', '')
        .replaceAll('*', '')
        .replaceAll(RegExp(r'\s'), '')
        .trim();

    if (clean.isEmpty) return null;

    final hasComma = clean.contains(',');
    final hasDot = clean.contains('.');

    if (hasComma && hasDot) {
      // Son görülen ayracı ondalık kabul et: "1.234,56" -> , | "1,234.56" -> .
      if (clean.lastIndexOf(',') > clean.lastIndexOf('.')) {
        clean = clean.replaceAll('.', '').replaceAll(',', '.');
      } else {
        clean = clean.replaceAll(',', '');
      }
    } else if (hasComma) {
      final parts = clean.split(',');
      if (parts.first.length <= 3 &&
          parts.skip(1).every((part) => part.length == 3)) {
        clean = clean.replaceAll(',', ''); // "1,234" -> İngilizce binlik
      } else {
        clean = clean.replaceAll(',', '.');
      }
    } else if (hasDot) {
      final parts = clean.split('.');
      if (parts.length == 3 &&
          parts[1].length == 3 &&
          parts[2].length <= 2 &&
          parts.every((p) => p.isNotEmpty && int.tryParse(p) != null)) {
        // Virgül nokta okunmuş: "1.850.75" → 1850.75
        clean = '${parts[0]}${parts[1]}.${parts[2]}';
      } else if (parts.length > 2) {
        clean = clean.replaceAll('.', ''); // "1.234.567"
      } else if (parts.length == 2 &&
          parts[1].length == 3 &&
          parts[0].length <= 3) {
        clean = clean.replaceAll(
          '.',
          '',
        ); // "1.234" -> binlik (3 haneli ondalık olmaz)
      }
    }

    final value = double.tryParse(clean);
    if (value == null || !value.isFinite) return null;
    return value;
  }
}
