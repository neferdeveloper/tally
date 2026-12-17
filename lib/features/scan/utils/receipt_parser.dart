import 'dart:math';

import 'merchant_knowledge_base.dart';
import 'ocr_receipt_layout.dart';
import 'ocr_text_utils.dart';
import 'receipt_intelligence.dart';
import 'receipt_line.dart';
import 'turkish_ocr_sanitizer.dart';
import '../../../core/utils/currency_formatter.dart';

/// Belgenin türü. Toplam/KDV alanlarının önceliği buna göre değişir.
enum ReceiptDocumentType {
  /// ÖKC (yazar kasa) perakende satış fişi
  receipt,

  /// e-Fatura
  eInvoice,

  /// e-Arşiv fatura / e-arşiv bilgi fişi
  eArchiveInvoice,

  /// Z raporu (gün sonu)
  zReport,

  /// Matbu / serbest fatura
  invoice,

  unknown,
}

/// Fişten okunan tek bir ürün/hizmet kalemi.
class ReceiptItem {
  final String name;
  final double price;
  final double? quantity;
  final String? unit;

  const ReceiptItem({
    required this.name,
    required this.price,
    this.quantity,
    this.unit,
  });
}

typedef ReceiptTotal = ({double amount, String source});

/// [ReceiptParser.parse] çıktısı.
class ParsedReceipt {
  final double? totalAmount;
  final List<ReceiptTotal> totalChoices;
  final DateTime? date;
  final String? companyName;

  /// Original issuer title, retained when the display name is shortened.
  final String? legalCompanyName;
  final double? vatAmount; // KDV
  final String? suggestedCategoryId; // Otomatik kategori tahmini
  final String? receiptNumber; // Fiş No / Belge No
  final String? paymentMethod; // Kredi Kartı / Nakit
  final List<ReceiptItem> items; // Tespit edilen ürünler / satırlar
  final String rawText;

  // --- Gelişmiş ayrıştırma çıktıları ---

  /// Marka tespitinin 0-1 arası güveni. 1.0 = resmî ünvan eşleşmesi.
  final double merchantConfidence;

  /// Eşleşmeyi üreten kanıt metni ("sok marketler ticaret" gibi).
  final String? merchantEvidence;

  /// Eşik üstünde puan alan diğer adaylar — arayüzde "şu da olabilir" seçeneği.
  final List<String> merchantAlternatives;

  /// Marka bilgi tabanındaki kanonik logo varlığı (varsa).
  final String? merchantLogoAsset;

  final ReceiptDocumentType documentType;

  /// Şube / mağaza kodu.
  final String? branch;

  /// Vergi kimlik numarası (10 hane) veya TCKN (11 hane).
  final String? taxNumber;

  /// Vergi dairesi.
  final String? taxOffice;

  /// Kart markası (Visa / Mastercard / Troy / American Express).
  final String? cardBrand;

  /// Kart numarasının son haneleri.
  final String? cardLast4;

  /// Ara toplam (varsa).
  final double? subtotalAmount;

  /// Ayrıştırma sırasında üretilen insan okunur uyarılar.
  final List<String> warnings;

  /// Tanı amaçlı sınıflandırılmış satırlar.
  final List<ReceiptLine> lines;

  /// Sanitize edilmiş OCR metni (kullanıcıya "okunan metin" olarak gösterilir).
  final String sanitizedText;

  /// Tutar çıkarımının 0-1 arası güveni. Etiket, konum ve aritmetik
  /// doğrulamanın birleşimidir.
  final double parseConfidence;

  const ParsedReceipt({
    this.totalAmount,
    this.totalChoices = const [],
    this.date,
    this.companyName,
    this.legalCompanyName,
    this.vatAmount,
    this.suggestedCategoryId,
    this.receiptNumber,
    this.paymentMethod,
    this.items = const [],
    required this.rawText,
    this.merchantConfidence = 0,
    this.merchantEvidence,
    this.merchantAlternatives = const [],
    this.merchantLogoAsset,
    this.documentType = ReceiptDocumentType.unknown,
    this.branch,
    this.taxNumber,
    this.taxOffice,
    this.cardBrand,
    this.cardLast4,
    this.subtotalAmount,
    this.warnings = const [],
    this.lines = const [],
    this.sanitizedText = '',
    this.parseConfidence = 0.5,
  });

  /// Kullanıcıya gösterilecek kısa belge tipi etiketi.
  String get documentTypeLabel => switch (documentType) {
    ReceiptDocumentType.receipt => 'Yazar Kasa Fişi',
    ReceiptDocumentType.eInvoice => 'e-Fatura',
    ReceiptDocumentType.eArchiveInvoice => 'e-Arşiv Fatura',
    ReceiptDocumentType.zReport => 'Z Raporu',
    ReceiptDocumentType.invoice => 'Fatura',
    ReceiptDocumentType.unknown => 'Belge',
  };

  /// Ödeme kartı özeti: "Mastercard •••• 920"
  String? get cardSummary {
    if (cardLast4 == null) return null;
    final brand = cardBrand ?? 'Kart';
    return '$brand •••• $cardLast4';
  }

  ParsedReceipt withWarnings(List<String> value) => copyWith(warnings: value);

  List<ReceiptTotal> readings(String source) => totalChoices.isNotEmpty
      ? totalChoices
      : [
          if (totalAmount != null && totalAmount! > 0)
            (amount: totalAmount!, source: source),
        ];

  static List<ReceiptTotal> distinctTotals(Iterable<ReceiptTotal> readings) {
    final seen = <int>{};
    return readings.where((r) => seen.add((r.amount * 100).round())).toList();
  }

  /// Null geçilen alanlar mevcut değeri korur.
  ParsedReceipt copyWith({
    double? totalAmount,
    List<ReceiptTotal>? totalChoices,
    DateTime? date,
    String? companyName,
    String? legalCompanyName,
    double? vatAmount,
    String? suggestedCategoryId,
    String? receiptNumber,
    String? paymentMethod,
    List<ReceiptItem>? items,
    String? rawText,
    double? merchantConfidence,
    String? merchantEvidence,
    List<String>? merchantAlternatives,
    String? merchantLogoAsset,
    ReceiptDocumentType? documentType,
    String? branch,
    String? taxNumber,
    String? taxOffice,
    String? cardBrand,
    String? cardLast4,
    double? subtotalAmount,
    List<String>? warnings,
    List<ReceiptLine>? lines,
    String? sanitizedText,
    double? parseConfidence,
  }) {
    return ParsedReceipt(
      totalAmount: totalAmount ?? this.totalAmount,
      totalChoices: totalChoices ?? this.totalChoices,
      date: date ?? this.date,
      companyName: companyName ?? this.companyName,
      legalCompanyName: legalCompanyName ?? this.legalCompanyName,
      vatAmount: vatAmount ?? this.vatAmount,
      suggestedCategoryId: suggestedCategoryId ?? this.suggestedCategoryId,
      receiptNumber: receiptNumber ?? this.receiptNumber,
      paymentMethod: paymentMethod ?? this.paymentMethod,
      items: items ?? this.items,
      rawText: rawText ?? this.rawText,
      merchantConfidence: merchantConfidence ?? this.merchantConfidence,
      merchantEvidence: merchantEvidence ?? this.merchantEvidence,
      merchantAlternatives: merchantAlternatives ?? this.merchantAlternatives,
      merchantLogoAsset: merchantLogoAsset ?? this.merchantLogoAsset,
      documentType: documentType ?? this.documentType,
      branch: branch ?? this.branch,
      taxNumber: taxNumber ?? this.taxNumber,
      taxOffice: taxOffice ?? this.taxOffice,
      cardBrand: cardBrand ?? this.cardBrand,
      cardLast4: cardLast4 ?? this.cardLast4,
      subtotalAmount: subtotalAmount ?? this.subtotalAmount,
      warnings: warnings ?? this.warnings,
      lines: lines ?? this.lines,
      sanitizedText: sanitizedText ?? this.sanitizedText,
      parseConfidence: parseConfidence ?? this.parseConfidence,
    );
  }
}

/// OCR metnini yapılandırılmış fiş kaydına dönüştüren ayrıştırıcı.
///
/// Akış:
///
/// 1. [TurkishOcrSanitizer] ile metni Türkçe fiş diline geri kazandır.
/// 2. [ReceiptLineClassifier] ile her satırın belgedeki rolünü belirle.
/// 3. [MerchantKnowledgeBase] ile markayı **bölge ağırlıklı puan** ile bul.
/// 4. Tarih / toplam / KDV / ödeme / fiş no / kalemleri etiket önceliğine göre çek.
/// 5. Marka bulunamazsa sektör anahtar kelimeleriyle kategori öner.
abstract final class ReceiptParser {
  /// [text] OCR metni; [layout] verilirse sütun eşleştirmesi kutulardan gelir.
  ///
  /// Layout varsa ad/tutar çiftleri geometriyle kurulmuş olur ve sezgisel
  /// sütun yapıştırma ([_prepareLines]) atlanır. Layout yoksa davranış
  /// değişmez.
  static ParsedReceipt parse(String text, {OcrReceiptLayout? layout}) {
    final sanitized = TurkishOcrSanitizer.sanitize(text);
    final rawLines = layout != null
        ? sanitized
              .split('\n')
              .map((line) => line.trim())
              .where((line) => line.isNotEmpty)
              .toList()
        : _prepareLines(sanitized);

    final lines = ReceiptLineClassifier.classifyAll(
      rawLines.expand(_splitFinancialRows),
    );
    final warnings = <String>[];

    // ---------------------------------------------------------------
    // 1) Marka tespiti (bölge ağırlıklı puanlama)
    // ---------------------------------------------------------------
    final matches = MerchantKnowledgeBase.detect(lines);
    // Thermal printers frequently wrap a legal title onto several lines.
    // Join only adjacent header lines; never join the buyer or item sections.
    final header = lines.take(8).toList();
    for (var i = 0; i + 1 < header.length; i++) {
      if (header[i].kind != ReceiptLineKind.header ||
          header[i + 1].kind != ReceiptLineKind.header) {
        continue;
      }
      final joined = '${header[i].raw} ${header[i + 1].raw}';
      final candidates = MerchantKnowledgeBase.detect(
        ReceiptLineClassifier.classifyAll([joined]),
      ).where((match) => match.source == MerchantEvidenceSource.legalName);
      matches.addAll(candidates);
    }
    matches.sort((a, b) => b.score.compareTo(a.score));
    MerchantMatch? best;
    final alternatives = <String>[];
    for (final match in matches) {
      if (match.score < MerchantKnowledgeBase.acceptThreshold) break;
      if (best == null) {
        best = match;
      } else if (match.profile.name != best.profile.name &&
          !alternatives.contains(match.profile.name) &&
          alternatives.length < 3) {
        alternatives.add(match.profile.name);
      }
    }

    var company = best?.profile.name;
    var confidence = best?.confidence ?? 0.0;
    var category = best?.profile.categoryId;
    final logoAsset = best?.profile.logoAsset;
    final evidence = best?.evidence;

    // Marka bulunamazsa belgenin başındaki resmî ünvan ("X TİCARET A.Ş.")
    // kurum adı olur. Marka eşleşmesi varsa kanonik ad korunur; logo ona bağlı.
    final issuer = _extractLegalIssuer(lines);
    if (issuer != null && company == null) {
      company = issuer;
      confidence = 0.85;
    }

    if (company == null) {
      company = _extractHeaderName(lines);
      confidence = company == null ? 0.0 : 0.2;
      warnings.add(
        company == null
            ? 'Fişte okunabilir bir firma adı bulunamadı.'
            : 'Marka veritabanında eşleşme yok; fiş başlığı kullanıldı.',
      );
    }

    // ---------------------------------------------------------------
    // 2) Belge tipi, tarih, tutarlar
    // ---------------------------------------------------------------
    final documentType = _detectDocumentType(lines);
    final date = _extractDate(lines);
    final totals = _extractTotals(lines);
    final labeledTotal = totals.firstOrNull?.amount;
    final conflictingTotals = totals.length > 1;
    var vat = _extractVat(lines);
    var subtotal = _extractSubtotal(lines);
    final paymentMethod = _extractPaymentMethod(lines);
    final receiptNumber = _extractReceiptNumber(lines);
    final items = _extractItems(lines);
    final (cardBrand, cardLast4) = _extractCardInfo(lines);
    final (taxNumber, taxOffice) = _extractTaxInfo(lines);
    final branch = _extractBranch(lines);

    // Aritmetik çapraz doğrulama: etiket + konum + kalem/KDV tutarlılığı.
    final analysis = ReceiptIntelligence.analyze(
      lines: lines,
      total: labeledTotal,
      keepLabeledTotal: true,
      vat: vat,
      subtotal: subtotal,
      items: items,
      documentType: documentType,
      hasDate: date != null,
    );
    final total = analysis.total;
    vat = analysis.vat;
    subtotal = analysis.subtotal;
    var amountConfidence = analysis.confidence;
    if (labeledTotal == 0) {
      warnings.add('Ödenecek tutar sıfır görünüyor. Belgeyi kontrol edin.');
    }
    if (total != null) {
      final inconsistentVat = vat != null && vat > total;
      final inconsistentSubtotal =
          subtotal != null &&
          vat != null &&
          (subtotal + vat - total).abs() > 0.05;
      if (inconsistentVat) {
        warnings.add(
          'KDV toplamdan yüksek olduğu için aktarılmadı. Tutarı kontrol edin.',
        );
        vat = null;
      } else if (conflictingTotals) {
        warnings.add(
          'Belgede farklı toplamlar var. Ödenecek tutarı kontrol edin.',
        );
      } else if (labeledTotal == null) {
        warnings.add(
          'Toplam satırı okunamadı. Hesaplanan tutarı kontrol edin.',
        );
      } else if (inconsistentSubtotal || amountConfidence < 0.45) {
        warnings.add('Kaydetmeden önce ödenecek tutarı kontrol edin.');
      }
      if (inconsistentVat ||
          conflictingTotals ||
          labeledTotal == null ||
          inconsistentSubtotal) {
        amountConfidence = min(amountConfidence, 0.44);
      }
    }

    category ??= _suggestCategory(lines, company);
    final legalCompany = issuer ?? company;
    if (company != null) company = MerchantKnowledgeBase.displayName(company);

    if (date == null) {
      warnings.add('Fiş tarihi okunamadı, bugünün tarihi kullanıldı.');
    }
    if (total == null && labeledTotal != 0) {
      warnings.add('Toplam tutar okunamadı.');
    }
    if (total != null && items.isNotEmpty) {
      final sum = items.fold<double>(0, (acc, item) => acc + item.price);
      final pricesBeforeVat =
          subtotal != null &&
          vat != null &&
          (sum - subtotal).abs() <= 0.05 &&
          (subtotal + vat - total).abs() <= 0.05;
      if (sum > 0 && !pricesBeforeVat && (sum - total).abs() > 0.05) {
        warnings.add(
          'Kalem toplamı ile fiş toplamı tutmuyor (${CurrencyFormatter.format(sum)}).',
        );
      }
    }

    return ParsedReceipt(
      totalAmount: total,
      totalChoices: conflictingTotals && labeledTotal != 0
          ? totals.where((e) => e.amount > 0).toList()
          : const [],
      date: date,
      companyName: company,
      legalCompanyName: legalCompany,
      vatAmount: vat,
      suggestedCategoryId: category,
      receiptNumber: receiptNumber,
      paymentMethod: paymentMethod,
      items: items,
      rawText: text,
      merchantConfidence: confidence,
      merchantEvidence: evidence,
      merchantAlternatives: alternatives,
      merchantLogoAsset: logoAsset,
      documentType: documentType,
      branch: branch,
      taxNumber: taxNumber,
      taxOffice: taxOffice,
      cardBrand: cardBrand,
      cardLast4: cardLast4,
      subtotalAmount: subtotal,
      warnings: warnings,
      lines: lines,
      sanitizedText: sanitized,
      parseConfidence: amountConfidence,
    );
  }

  static final RegExp _amountToken = RegExp(
    r'^(?:tl|try|₺)?\*?\d+(?:[.,]\d{3})*(?:[.,]\d{1,2})?(?:tl|try|₺)?$',
    caseSensitive: false,
  );

  // OCR iki sütunlu bir özeti bazen tek satıra dönüştürür. Yalnızca
  // mali etiketle başlayan ve arada gerçek bir fiyat olan grupları ayır.
  static final RegExp _financialLabel = RegExp(
    r'\b(?:tahsil edilecek(?: tutar)?|odenecektutar|fatura tutari|odenecek(?: kdv dahil)?(?: toplam| tutar)?|ara toplam|'
    r'genel toplam|net toplam|toplam ?kdv|topkdv|hesaplanan kdv|'
    r'kdv dahil tutar|kdv|toplam|nakit|para ?ustu|kredi karti)\b',
  );

  static Iterable<String> _splitFinancialRows(String raw) sync* {
    final folded = OcrTextUtils.asciiFold(raw);
    if (folded.length != raw.length ||
        _financialLabel.matchAsPrefix(folded) == null) {
      yield raw;
      return;
    }
    var start = 0;
    for (final label in _financialLabel.allMatches(folded)) {
      if (label.start == 0) continue;
      final previous = raw.substring(start, label.start).trim();
      if (OcrTextUtils.extractAmounts(previous).isEmpty &&
          !OcrTextUtils.endsWithZeroAmount(previous)) {
        continue;
      }
      yield previous;
      start = label.start;
    }
    yield raw.substring(start).trim();
  }

  /// OCR'ın sütunları ayrı satırlara parçalamasını toparlar.
  ///
  /// İki sık görülen bozulma:
  /// * satır satır: `SÜT 1L` + `24,50`
  /// * sütun sütun: tüm adlar, ardından tüm fiyatlar
  ///
  /// Her iki durumda da etiket ile tutar aynı satıra yazılır.
  static List<String> _prepareLines(String sanitized) {
    final source = sanitized
        .split('\n')
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();
    if (source.isEmpty) return const [];

    final zipped = _zipAmountColumns(source);
    final merged = <String>[];
    for (var i = 0; i < zipped.length; i++) {
      final current = zipped[i];
      final next = i + 1 < zipped.length ? zipped[i + 1] : null;
      if (next != null && _shouldGlue(current, next)) {
        merged.add('$current $next');
        i++;
        continue;
      }
      merged.add(current);
    }
    return merged;
  }

  static List<String> _zipAmountColumns(List<String> source) {
    final pendingNames = <String>[];
    final pendingAmounts = <String>[];
    final output = <String>[];

    void flush() {
      if (pendingNames.isNotEmpty &&
          pendingNames.length == pendingAmounts.length) {
        for (var i = 0; i < pendingNames.length; i++) {
          output.add('${pendingNames[i]} ${pendingAmounts[i]}');
        }
      } else {
        output.addAll(pendingNames);
        output.addAll(pendingAmounts);
      }
      pendingNames.clear();
      pendingAmounts.clear();
    }

    for (final line in source) {
      if (_isBareAmountLine(line)) {
        pendingAmounts.add(line);
        continue;
      }
      if (pendingAmounts.isNotEmpty) {
        flush();
      }
      if (_isNameOnlyLine(line)) {
        pendingNames.add(line);
      } else {
        flush();
        output.add(line);
      }
    }
    flush();
    return output;
  }

  static bool _isNameOnlyLine(String line) {
    if (OcrTextUtils.extractAmounts(line).isNotEmpty) return false;
    if (_isBareAmountLine(line)) return false;
    final phrase = OcrTextUtils.phrase(line);
    if (RegExp(
      r'\b(?:mah|mh|cad|cd|sok|sk|no|tel|vkn|tckn|ettn|tarih|saat|sube|fis)\b',
    ).hasMatch(phrase)) {
      return false;
    }
    if (RegExp(
      r'\b(?:ticaret|magaza|anonim|limited|toplam|odenecek|tutar|kdv|matrah)\b',
    ).hasMatch(OcrTextUtils.asciiFold(line))) {
      return false;
    }
    final letters = OcrTextUtils.tokens(
      line,
    ).where((t) => t.contains(RegExp(r'[a-z]'))).length;
    return letters >= 1 && line.length <= 42;
  }

  static bool _shouldGlue(String current, String next) {
    final nextIsAmount = _isBareAmountLine(next);
    if (!nextIsAmount) return false;

    final currentAmounts = OcrTextUtils.extractAmounts(current);
    if (currentAmounts.isNotEmpty) return false;

    final folded = OcrTextUtils.asciiFold(current);
    final phrase = OcrTextUtils.phrase(current);

    if (RegExp(
      r'\b(?:toplam|odenecek|tutar|topkdv|kdv|matrah|indirim|iskonto)\b',
    ).hasMatch(folded)) {
      return true;
    }

    // Adres ve üst veri satırlarını kalem sanıp fiyata yapıştırma.
    if (RegExp(
      r'\b(?:mah|mh|cad|cd|sok|sk|no|tel|vkn|tckn|ettn|tarih|saat|sube|fis)\b',
    ).hasMatch(phrase)) {
      return false;
    }
    if (RegExp(r'\b(?:ticaret|magaza|anonim|limited)\b').hasMatch(folded)) {
      return false;
    }

    final letters = OcrTextUtils.tokens(
      current,
    ).where((t) => t.contains(RegExp(r'[a-z]'))).length;
    return letters >= 1 && current.length <= 42;
  }

  static bool _isBareAmountLine(String line) {
    final compact = line.replaceAll(RegExp(r'\s'), '');
    if (!_amountToken.hasMatch(compact)) return false;
    return OcrTextUtils.extractAmounts(line).isNotEmpty;
  }

  /// Satırın tutar/yüzde/para birimi gürültüsünden arındırılmış etiketi.
  static String _labelOf(ReceiptLine line) {
    final stripped = line.folded
        .replaceAll(_percentRun, ' ')
        .replaceAll(_digitRun, ' ')
        .replaceAll(_currencyWord, ' ')
        .replaceAll('₺', ' ')
        .replaceAll(_punctuationRun, ' ');
    return OcrTextUtils.phrase(stripped);
  }

  static final RegExp _percentRun = RegExp(r'%\s*\d{1,2}(?:[.,]\d{1,2})?');
  static final RegExp _digitRun = RegExp(r'\d+');
  static final RegExp _currencyWord = RegExp(r'\b(?:tl|try)\b');
  static final RegExp _punctuationRun = RegExp(r'[*:#]+');

  // ------------------------------------------------------------------
  // Firma adı (marka veritabanı eşleşmediğinde başlık sezgisi)
  // ------------------------------------------------------------------

  static final RegExp _documentTitleNoise = RegExp(
    r'\b(?:bilgi fisi|e arsiv|e fatura|efatura|fatura|fis|fisi|perakende satis|'
    r'z raporu|gun sonu|tahsilat makbuzu|serbest meslek|irsaliye|satis fisi|'
    r'kasa fisi|odeme kaydedici|etiket|barkod|degerli|kagit)\b',
  );
  static final RegExp _personNoise = RegExp(
    r'\b(?:sayin|musteri|fatura kesilen|teslim eden|teslim alan|satici|alici)\b',
  );
  static final RegExp _mostlyDigits = RegExp(r'^[\d\s\W]+$');

  static final RegExp _legalSuffix = RegExp(
    r'\b(a\s*\.?\s*s\.?|a\s+s|anonim\s+sirketi|ltd\s*\.?\s*sti\.?|limited\s+sirketi)\b',
  );
  static final RegExp _legalNoise = RegExp(
    r'\b(?:e arsiv|fatura|fis|bilgi fisi|perakende satis|nihai tuketici)\b',
  );

  /// Belgenin ilk bölümündeki resmî ünvan satırını kurum adı olarak seçer.
  ///
  /// Uzun elektrik faturalarında logo belgenin ortasında kalır ve marka
  /// eşleşmesi o satıra bağlanır; buruşuk fişte ise "BİM" tek başına
  /// okunmayabilir ama "BİM BİRLEŞİK MAĞAZALAR A.Ş." durur.
  static String? _extractLegalIssuer(List<ReceiptLine> lines) {
    final head = lines.take(14);
    for (final line in head) {
      if (line.kind == ReceiptLineKind.address ||
          line.kind == ReceiptLineKind.item ||
          line.kind == ReceiptLineKind.payment ||
          line.kind == ReceiptLineKind.vat ||
          line.kind == ReceiptLineKind.total) {
        continue;
      }
      if (!_legalSuffix.hasMatch(line.folded)) continue;
      if (_legalNoise.hasMatch(line.phrase)) continue;
      if (line.amounts.isNotEmpty) continue;
      final cleaned = line.raw.replaceAll(RegExp(r'\s+'), ' ').trim();
      if (cleaned.length < 8 || cleaned.length > 90) continue;
      return cleaned;
    }
    return null;
  }

  /// Marka veritabanı eşleşmediğinde fişin başlık bölgesinden firma adını seçer.
  ///
  /// Yalnızca `header` olarak sınıflandırılmış satırlar adaydır; bu sayede
  /// ürün satırları, adresler, tarih/saat ve ödeme bloğu asla firma adı
  /// olarak dönmez.
  static String? _extractHeaderName(List<ReceiptLine> lines) {
    for (final line in lines) {
      if (line.kind != ReceiptLineKind.header) continue;
      final candidate = line.raw.trim();
      if (candidate.length < 2 || candidate.length > 60) continue;
      if (line.amounts.isNotEmpty) continue;
      if (line.letterTokenCount < 1) continue;
      if (_mostlyDigits.hasMatch(candidate)) continue;
      if (_documentTitleNoise.hasMatch(line.phrase)) continue;
      if (_personNoise.hasMatch(line.phrase)) continue;
      return candidate;
    }
    return null;
  }

  // ------------------------------------------------------------------
  // Belge tipi
  // ------------------------------------------------------------------

  static ReceiptDocumentType _detectDocumentType(List<ReceiptLine> lines) {
    final all = lines.map((l) => l.phrase).join(' ');
    if (all.contains('z raporu') ||
        all.contains('gun sonu') ||
        all.contains('zno')) {
      return ReceiptDocumentType.zReport;
    }
    if (all.contains('e arsiv') || all.contains('earsiv')) {
      return ReceiptDocumentType.eArchiveInvoice;
    }
    if (all.contains('e fatura') || all.contains('efatura')) {
      return ReceiptDocumentType.eInvoice;
    }
    if (all.contains('fatura')) return ReceiptDocumentType.invoice;
    if (all.contains('fis') || all.contains('perakende satis')) {
      return ReceiptDocumentType.receipt;
    }
    // Fatura ibaresi taşımayan ama toplam/KDV bloğu olan belgeler yazar kasa fişidir.
    final hasMoneyBlock = lines.any(
      (l) => l.kind == ReceiptLineKind.total || l.kind == ReceiptLineKind.vat,
    );
    if (hasMoneyBlock) return ReceiptDocumentType.receipt;

    return ReceiptDocumentType.unknown;
  }

  // ------------------------------------------------------------------
  // Tarih
  // ------------------------------------------------------------------

  static final RegExp _dayFirstDate = RegExp(
    r'\b(\d{1,2})[./-](\d{1,2})[./-](\d{2,4})\b',
  );
  static final RegExp _yearFirstDate = RegExp(
    r'\b(\d{4})[./-](\d{1,2})[./-](\d{1,2})\b',
  );
  static final RegExp _monthNameDate = RegExp(
    r'\b(\d{1,2})\s+(ocak|subat|mart|nisan|mayis|haziran|temmuz|agustos|eylul|ekim|kasim|aralik)\s+(\d{4})\b',
  );
  static final RegExp _dateLabel = RegExp(
    r'\b(?:tarihi?|date|fatura tarihi?|islem tarihi?|duzenleme tarihi?|satis tarihi?|belge tarihi?)\b',
  );
  static final RegExp _issueDateLabel = RegExp(
    r'\b(?:fatura|duzenleme|belge|satis|islem) tarihi?\b',
  );
  static final RegExp _otherDateLabel = RegExp(
    r'\b(?:son odeme|odeme vadesi|vade(?:si)?|son kullanma|son gecerlilik|'
    r'teslim tarihi?|ilk okuma|son okuma|odeme son gunu|due date)\b',
  );
  static final RegExp _uuidNoise = RegExp(r'\b[0-9a-f]{8}[-_][0-9a-f]{4}');

  static const Map<String, int> _monthNames = {
    'ocak': 1,
    'subat': 2,
    'mart': 3,
    'nisan': 4,
    'mayis': 5,
    'haziran': 6,
    'temmuz': 7,
    'agustos': 8,
    'eylul': 9,
    'ekim': 10,
    'kasim': 11,
    'aralik': 12,
  };

  /// Tarihi üç geçişte arar: etiketli satır > üst veri/başlık > herhangi bir satır.
  static DateTime? _extractDate(List<ReceiptLine> lines) {
    DateTime? labeledWithTime;
    DateTime? labeled;
    DateTime? metaWithTime;
    DateTime? meta;
    DateTime? any;

    for (final line in lines) {
      if (line.folded.isEmpty) continue;
      if (_uuidNoise.hasMatch(line.folded)) continue;

      // Son ödeme, vade veya sayaç okuma günü işlem tarihi değildir.
      final issue = _issueDateLabel.firstMatch(line.folded);
      final dateSource = line.folded.substring(issue?.start ?? 0);
      final unrelated = _otherDateLabel.firstMatch(dateSource);
      final dateText = unrelated == null
          ? dateSource
          : dateSource.substring(0, unrelated.start);
      final parsed = _parseDateInLine(dateText);
      if (parsed == null) continue;
      final previous = line.index > 0 ? lines[line.index - 1] : null;
      final splitDate =
          previous != null &&
          RegExp(r'^\s*\d').hasMatch(dateText) &&
          _parseDateInLine(previous.folded) == null;
      if (splitDate && _otherDateLabel.hasMatch(previous.phrase)) continue;

      final hasTime = parsed.hour != 0 || parsed.minute != 0;
      if (_dateLabel.hasMatch(dateText) ||
          (splitDate && _dateLabel.hasMatch(previous.phrase))) {
        if (hasTime) {
          labeledWithTime ??= parsed;
        } else {
          labeled ??= parsed;
        }
      }
      if (line.kind == ReceiptLineKind.metadata ||
          line.kind == ReceiptLineKind.header) {
        if (hasTime) {
          metaWithTime ??= parsed;
        } else {
          meta ??= parsed;
        }
      }
      if (line.kind != ReceiptLineKind.item) any ??= parsed;
    }

    final chosen = labeledWithTime ?? labeled ?? metaWithTime ?? meta ?? any;
    if (chosen == null || chosen.hour != 0 || chosen.minute != 0) return chosen;

    // "TARİH" satırında saat yoksa, aynı bloktaki "SAAT: 19:26" satırını kullan.
    // Kart slipindeki saat fiş saatini ezmez; o yüzden yalnızca etiketli satır.
    for (final line in lines) {
      if (!line.phrase.contains('saat') ||
          _otherDateLabel.hasMatch(line.phrase)) {
        continue;
      }
      final clock = _clock.firstMatch(line.folded);
      if (clock == null) continue;
      final hour = int.parse(clock.group(1)!);
      final minute = int.parse(clock.group(2)!);
      if (hour > 23 || minute > 59) continue;
      return DateTime(chosen.year, chosen.month, chosen.day, hour, minute);
    }
    return chosen;
  }

  static DateTime? _parseDateInLine(String folded) {
    final named = _monthNameDate.firstMatch(folded);
    if (named != null) {
      final month = _monthNames[named.group(2)];
      final day = int.tryParse(named.group(1)!);
      final year = int.tryParse(named.group(3)!);
      if (month != null && day != null && year != null) {
        final result = _buildDate(year, month, day);
        if (result != null) return _withTime(folded, named.end, result);
      }
    }

    DateTime? best;
    var bestIndex = 1 << 30;
    var bestEnd = 0;

    for (final match in _yearFirstDate.allMatches(folded)) {
      final result = _buildDate(
        int.parse(match.group(1)!),
        int.parse(match.group(2)!),
        int.parse(match.group(3)!),
      );
      if (result != null && match.start < bestIndex) {
        best = result;
        bestIndex = match.start;
        bestEnd = match.end;
      }
    }

    for (final match in _dayFirstDate.allMatches(folded)) {
      final result = _buildDate(
        int.parse(match.group(3)!),
        int.parse(match.group(2)!),
        int.parse(match.group(1)!),
      );
      if (result != null && match.start < bestIndex) {
        best = result;
        bestIndex = match.start;
        bestEnd = match.end;
      }
    }

    if (best == null) return null;
    return _withTime(folded, bestEnd, best);
  }

  static final RegExp _clock = RegExp(r'(\d{1,2})[:.](\d{2})(?::(\d{2}))?');

  /// Tarihin hemen yanındaki `17:40` / `09.07.26 07:26` saatini tutar.
  static DateTime _withTime(String folded, int dateEnd, DateTime date) {
    final window = folded.substring(dateEnd, min(folded.length, dateEnd + 16));
    final clock = _clock.firstMatch(window);
    if (clock == null) return date;
    final hour = int.parse(clock.group(1)!);
    final minute = int.parse(clock.group(2)!);
    if (hour > 23 || minute > 59) return date;
    final second = int.tryParse(clock.group(3) ?? '');
    if (second != null && second > 59) return date;
    return DateTime(date.year, date.month, date.day, hour, minute, second ?? 0);
  }

  static DateTime? _buildDate(int year, int month, int day) {
    var fullYear = year;
    if (fullYear < 100) fullYear += 2000;
    if (fullYear < 1990 || fullYear > 2100) return null;
    if (month < 1 || month > 12) return null;
    if (day < 1 || day > 31) return null;
    // Ayın gerçek gün sayısını aşan değerler geçersizdir (31 Şubat vb.)
    if (day > DateTime(fullYear, month + 1, 0).day) return null;
    return DateTime(fullYear, month, day);
  }

  // ------------------------------------------------------------------
  // Tutarlar
  // ------------------------------------------------------------------

  /// Toplam tutar etiketlerinin öncelik sırası (en belirleyici olan önce).
  static const List<List<String>> _totalPriority = [
    [
      'tahsil edilecek',
      'odenecektutar',
      'odenmesi gereken',
      'odenecek tutar',
      'odenecek miktar',
      'net odenecek',
      'odenecek toplam',
      'odenecek',
    ],
    [
      'fatura tutari',
      'donem borcu',
      'kdv dahil',
      'vergiler dahil',
      'vergi dahil',
      'genel toplam',
      'geneltoplam',
      'net toplam',
      'toplam tutar',
      'toplam tutari',
      'grand total',
      'genel tutar',
      'satis tutari',
      'odenecek net',
    ],
    ['toplam', 'total', 'tutar', 'net'],
  ];

  // Aynı öncelikte farklı tutar varsa ilkini göster, fakat onay iste.
  // Tahmin, vergi ve ödeme satırlarından değil yalnızca aritmetikten gelir.
  static List<ReceiptTotal> _extractTotals(List<ReceiptLine> lines) {
    for (final group in _totalPriority) {
      final candidates = <ReceiptTotal>[];
      for (final line in lines) {
        if (line.kind != ReceiptLineKind.total) continue;
        if (!group.any(_labelOf(line).contains)) continue;
        final amount = _amountOfLineOrNext(line, lines, includeZero: true);
        if (amount == null) continue;
        candidates.add((amount: amount, source: 'Satır ${line.index + 1}'));
      }
      if (candidates.isNotEmpty) {
        return ParsedReceipt.distinctTotals(candidates);
      }
    }
    return const [];
  }

  /// Etiketten sonra yalnız tutar içeren bir satır kabul et. Örneğin
  /// 'ÖDENECEK TUTAR' altında 'TOPLAM KDV 16,00' toplam değildir.
  static double? _amountOfLineOrNext(
    ReceiptLine line,
    List<ReceiptLine> lines, {
    bool includeZero = false,
  }) {
    if (line.amounts.isNotEmpty) return line.amounts.last;
    if (includeZero && OcrTextUtils.endsWithZeroAmount(line.raw)) return 0;
    for (var i = line.index + 1; i < lines.length && i <= line.index + 2; i++) {
      final next = lines[i];
      if (next.kind == ReceiptLineKind.separator) continue;
      if (_isBareAmountLine(next.raw) && next.amounts.isNotEmpty) {
        return next.amounts.first;
      }
      if (includeZero &&
          OcrTextUtils.endsWithZeroAmount(next.raw) &&
          _amountToken.hasMatch(next.raw.replaceAll(RegExp(r'\s'), ''))) {
        return 0;
      }
      break;
    }
    return null;
  }

  static double? _extractSubtotal(List<ReceiptLine> lines) {
    double? result;
    for (final line in lines.where((l) => l.kind == ReceiptLineKind.subtotal)) {
      if (RegExp(
        r'\b(?:indirim|iskonto|adet|miktar)\b',
      ).hasMatch(line.phrase)) {
        continue;
      }
      final amount = _amountOfLineOrNext(line, lines);
      if (amount != null) result = amount;
    }
    return result;
  }

  static final RegExp _aggregateVatLabel = RegExp(
    r'^(?:topkdv|toplam ?kdv|toplamkdv|hesaplanan ?kdv|kdv ?tutari|kdv ?toplami|'
    r'genel ?kdv|toplam ?vergi|vergi|kdv)\b',
  );
  static final RegExp _rateInRaw = RegExp(r'%\s*\d');

  /// KDV tutarını bulur.
  ///
  /// Toplulaştırılmış satır (`TOPKDV`, `TOPLAM KDV`, `HESAPLANAN KDV`,
  /// `VERGİ (%15)`) varsa o kazanır; yoksa oran bazlı satırlar toplanır.
  static double? _extractVat(List<ReceiptLine> lines) {
    double? aggregate;
    var rateSum = 0.0;
    var rateCount = 0;

    for (final line in lines.where((l) => l.kind == ReceiptLineKind.vat)) {
      final label = _labelOf(line);
      if (label.contains('matrah')) continue;

      final amount = _amountOfLineOrNext(line, lines);
      if (amount == null) continue;

      final isRateLine =
          _rateInRaw.hasMatch(line.raw) &&
          !label.startsWith('topkdv') &&
          !label.startsWith('toplam');
      if (_aggregateVatLabel.hasMatch(label) && !isRateLine) {
        aggregate = amount;
      } else {
        rateSum += amount;
        rateCount++;
      }
    }

    if (aggregate != null) return aggregate;
    if (rateCount > 0) return double.parse(rateSum.toStringAsFixed(2));
    return null;
  }

  // ------------------------------------------------------------------
  // Ödeme yöntemi ve kart bilgisi
  // ------------------------------------------------------------------

  static String? _extractPaymentMethod(List<ReceiptLine> lines) {
    final candidates =
        lines
            .where(
              (l) =>
                  l.kind == ReceiptLineKind.payment ||
                  l.kind == ReceiptLineKind.footer ||
                  l.kind == ReceiptLineKind.noise,
            )
            .toList()
          ..sort((a, b) => a.index.compareTo(b.index));

    for (final line in candidates) {
      final p = line.phrase;
      if (p.contains('kredi karti') ||
          p.contains('kredi kart') ||
          p.contains('k karti') ||
          p.contains('k kart') ||
          p.contains('credit card')) {
        return 'Kredi Kartı';
      }
      if (p.contains('yemek karti') ||
          p.contains('multinet') ||
          p.contains('sodexo') ||
          p.contains('ticket') ||
          p.contains('setcard') ||
          p.contains('pluxee')) {
        return 'Yemek Kartı';
      }
      if (p.contains('banka karti') ||
          p.contains('bankkart') ||
          p.contains('debit') ||
          p.contains('hesap karti')) {
        return 'Banka Kartı';
      }
      if (p.contains('hediye ceki') || p.contains('hediye kuponu')) {
        return 'Hediye Çeki';
      }
      if (p.contains('nakit') || p.contains('cash') || p.contains('tahsilat')) {
        return 'Nakit';
      }
      if (p.contains('paycell') ||
          p.contains('mobil odeme') ||
          p.contains('qr kod')) {
        return 'Mobil Ödeme';
      }
      if (p.contains('havale') || p.contains(' eft')) return 'Havale/EFT';
    }
    return null;
  }

  static final RegExp _maskedCardPattern = RegExp(r'(\d{2,8})\*{2,}(\d{2,4})');

  static (String?, String?) _extractCardInfo(List<ReceiptLine> lines) {
    for (final line in lines) {
      final match = _maskedCardPattern.firstMatch(line.raw);
      if (match != null) {
        return (_brandFromPrefix(match.group(1)!), match.group(2));
      }
    }

    final all = lines.map((l) => l.phrase).join(' ');
    if (all.contains('troy')) return ('Troy', null);
    if (all.contains('visa')) return ('Visa', null);
    if (all.contains('mastercard') || all.contains('master card')) {
      return ('Mastercard', null);
    }
    if (all.contains('amex') || all.contains('american express')) {
      return ('American Express', null);
    }
    return (null, null);
  }

  /// Kart BIN'inin ilk hanesinden kart markasını türetir.
  static String? _brandFromPrefix(String binNumber) {
    if (binNumber.isEmpty) return null;
    switch (binNumber[0]) {
      case '4':
        return 'Visa';
      case '5':
      case '2':
        return 'Mastercard';
      case '9':
        return 'Troy';
      case '3':
        return 'American Express';
      case '6':
        return 'Discover';
      default:
        return null;
    }
  }

  // ------------------------------------------------------------------
  // Fiş / fatura numarası
  // ------------------------------------------------------------------

  static final RegExp _receiptNoFis = RegExp(
    r'\bfis\s*(?:no|numarasi|num|nu)\b\s*[:.]?\s*([a-z0-9][a-z0-9\-/]{0,23})',
  );
  static final RegExp _receiptNoZ = RegExp(
    r'\bz\s*(?:no|raporu)\b\s*[:.]?\s*([a-z0-9][a-z0-9\-/]{0,11})',
  );
  static final RegExp _receiptNoInvoice = RegExp(
    r'\bfatura\s*(?:no|numarasi|num)\b\s*[:.]?\s*([a-z0-9][a-z0-9\-/]{0,23})',
  );
  static final RegExp _receiptNoDocument = RegExp(
    r'\bbelge\s*(?:no|numarasi)\b\s*[:.]?\s*([a-z0-9][a-z0-9\-/]{0,23})',
  );
  static final RegExp _receiptNoSuffix = RegExp(
    r'\b([a-z0-9]{5,24})\s*(?:fatura|fis)\s*(?:no|numarasi)\b',
  );
  static final RegExp _receiptNoGeneric = RegExp(
    r'\bno\s*[:.]?\s*([a-z0-9][a-z0-9\-/]{0,23})',
  );

  /// Generic `NO :` taramasında elenen satırlar (onay/referans/hesap no vb.).
  static const List<String> _receiptNoExclusions = [
    'onay',
    'ref',
    'provizyon',
    'hesap',
    'sira',
    'telefon',
    'faks',
    'kart',
    'musteri',
    'vkn',
    'tckn',
    'siparis',
    'kasa',
    'terminal',
    'irsaliye',
    'sicil',
    'mrs',
    'iade',
  ];

  static String? _extractReceiptNumber(List<ReceiptLine> lines) {
    final priorities = <RegExp>[
      _receiptNoFis,
      _receiptNoZ,
      _receiptNoInvoice,
      _receiptNoDocument,
    ];
    for (final pattern in priorities) {
      final found = _scanForNumber(lines, pattern);
      if (found != null) return found;
    }

    final suffix = _scanForNumber(lines, _receiptNoSuffix);
    if (suffix != null) return suffix;

    for (final line in lines) {
      if (line.kind == ReceiptLineKind.address) continue;
      if (_receiptNoExclusions.any(line.phrase.contains)) continue;
      final match = _receiptNoGeneric.firstMatch(line.folded);
      if (match == null) continue;
      final value = _restoreCase(line, match, 1);
      if (value != null && value.isNotEmpty) return value;
    }

    return null;
  }

  static String? _scanForNumber(List<ReceiptLine> lines, RegExp pattern) {
    for (final line in lines) {
      if (line.kind == ReceiptLineKind.address) continue;
      final match = pattern.firstMatch(line.folded);
      if (match == null) continue;
      final value = _restoreCase(line, match, 1);
      if (value != null && value.isNotEmpty) return value;
    }
    return null;
  }

  /// Folded metindeki eşleşmeyi ham satırdaki özgün harf düzeniyle geri verir.
  static String? _restoreCase(ReceiptLine line, RegExpMatch match, int group) {
    final foldedValue = match.group(group);
    if (foldedValue == null) return null;

    if (line.raw.length == line.folded.length) {
      final full = match.group(0) ?? '';
      final offset = full.indexOf(foldedValue);
      final start = match.start + (offset < 0 ? 0 : offset);
      if (start >= 0 && start + foldedValue.length <= line.raw.length) {
        return line.raw.substring(start, start + foldedValue.length).trim();
      }
    }
    return foldedValue.toUpperCase();
  }

  // ------------------------------------------------------------------
  // Ürün kalemleri
  // ------------------------------------------------------------------

  static final RegExp _amountWithDecimal = RegExp(
    r'\d+(?:[.,]\d{1,2})(?:\s*(?:tl|try|₺))?',
    caseSensitive: false,
  );
  static final RegExp _amountWithCurrency = RegExp(
    r'\d+\s*(?:tl|try|₺)',
    caseSensitive: false,
  );
  static final RegExp _percentToken = RegExp(r'%\s*\d{1,2}(?:[.,]\d{1,2})?\.?');
  static final RegExp _kdvWord = RegExp(r'\bkdv\b', caseSensitive: false);
  static final RegExp _currencySymbols = RegExp(r'[*#₺]');
  static final RegExp _leadingNumber = RegExp(r'^\s*\d{1,3}\s*[.)]\s+');
  static final RegExp _trailingQuantity = RegExp(
    r'\s+\d{1,4}(?:[.,]\d{1,3})?\s*(?:adet|ad|porsiyon|paket|pk|x)?\s*$',
    caseSensitive: false,
  );
  static final RegExp _trailingPunctuation = RegExp(r'[\s.:,\-*/_]+$');
  static final RegExp _innerMultiSpace = RegExp(r'\s{2,}');

  static List<ReceiptItem> _extractItems(List<ReceiptLine> lines) {
    final items = <ReceiptItem>[];
    for (final line in lines) {
      if (line.kind != ReceiptLineKind.item) continue;
      if (line.amounts.isEmpty) continue;

      final price = line.amounts.last;
      var name = _cleanItemName(line.raw);

      // "2 AD X" / "3 x" gibi adet önekini ayır; adet tutarla çarpılmaz,
      // yalnızca kalem bilgisi olarak saklanır.
      double? quantity;
      final qty = _quantityPattern.firstMatch(name);
      if (qty != null) {
        quantity = double.tryParse(qty.group(1)!);
        name = name
            .replaceRange(qty.start, qty.end, ' ')
            .replaceAll(_innerMultiSpace, ' ')
            .trim();
      }

      if (name.length < 2 || name.length > 48) continue;

      items.add(ReceiptItem(name: name, price: price, quantity: quantity));
    }
    return items;
  }

  static final RegExp _quantityPattern = RegExp(
    r'(?:^|\s)(\d{1,3})\s*(?:adet|ad|porsiyon|paket|pk)?\s*[xX*](?=\s|$)',
    caseSensitive: false,
  );

  /// Satırdan fiyat, para birimi, KDV ve adet bilgisini temizleyip ürün adını çıkarır.
  ///
  /// Ürün adındaki gömülü rakamlar korunur (`GÜLŞAHASETON125`, `SÜT 1L`,
  /// `PEYNİR 500GR`); yalnızca **ondalık ayracı veya para birimi olan** sayılar
  /// fiyat kabul edilip silinir.
  static String _cleanItemName(String raw) {
    var name = raw
        .replaceAll(_amountWithDecimal, ' ')
        .replaceAll(_amountWithCurrency, ' ')
        .replaceAll(_percentToken, ' ')
        .replaceAll(_kdvWord, ' ')
        .replaceAll(_currencySymbols, ' ');

    name = name.replaceAll(_leadingNumber, '');
    name = name.replaceAll(_innerMultiSpace, ' ').trim();
    name = name.replaceAll(_trailingQuantity, '').trim();
    name = name.replaceAll(_trailingPunctuation, '').trim();
    return name;
  }

  // ------------------------------------------------------------------
  // Vergi / şube üst verisi
  // ------------------------------------------------------------------

  static final RegExp _vknPattern = RegExp(
    r'(?:vkn|vergi\s*no|vergi\s*kimlik\s*(?:no|numarasi)?)\s*[:.]?\s*(\d{10,11})',
  );
  static final RegExp _tcknPattern = RegExp(
    r'(?:tckn|tc\s*kimlik\s*no)\s*[:.]?\s*(\d{11})',
  );
  static final RegExp _vdbPattern = RegExp(
    r'([a-z]{3,}(?:\s+[a-z]{3,})*)\s+(?:vdb|vd)\b',
  );
  static final RegExp _taxOfficeLabel = RegExp(
    r'vergi\s*dairesi\s*[:.]?\s*([^:/\n]{3,40})',
  );
  static final RegExp _standaloneVkn = RegExp(r'(?<![\d.])(\d{10})(?![\d.])');
  static final RegExp _branchPattern = RegExp(
    r'(?:sube|magaza|mgz|store)\s*(?:adi|kod|kodu|no|numarasi)?\s*[:.]?\s*([^:/\n]{1,30})',
  );

  /// Vergi kimlik numarası ve vergi dairesini çıkarır.
  ///
  /// Eşleşmeler [OcrTextUtils.asciiFold] uygulanmış metinde yapılır (Türkçe
  /// harf duyarlılığını kaldırmak için) ve sonuç ham satırdan geri okunur.
  static (String?, String?) _extractTaxInfo(List<ReceiptLine> lines) {
    String? taxNumber;
    String? taxOffice;

    for (final line in lines) {
      final vkn = _vknPattern.firstMatch(line.folded);
      if (vkn != null) taxNumber ??= vkn.group(1);

      final tckn = _tcknPattern.firstMatch(line.folded);
      // Müşteri TCKN'si satıcının vergi numarası değildir.
      if (taxNumber == null &&
          tckn != null &&
          !line.phrase.contains('musteri')) {
        taxNumber = tckn.group(1);
      }

      final officeMatch = _vdbPattern.firstMatch(line.folded);
      if (officeMatch != null) {
        taxOffice ??= _restoreCase(line, officeMatch, 1);
        taxNumber ??= _standaloneVkn.firstMatch(line.folded)?.group(1);
      }

      final labelMatch = _taxOfficeLabel.firstMatch(line.folded);
      if (labelMatch != null) taxOffice ??= _restoreCase(line, labelMatch, 1);
    }

    return (taxNumber, taxOffice);
  }

  static String? _extractBranch(List<ReceiptLine> lines) {
    for (final line in lines) {
      if (line.kind != ReceiptLineKind.metadata &&
          line.kind != ReceiptLineKind.header) {
        continue;
      }
      final match = _branchPattern.firstMatch(line.folded);
      if (match == null) continue;
      final value = _restoreCase(line, match, 1);
      if (value == null || value.trim().isEmpty) continue;
      return value.trim();
    }
    return null;
  }

  // ------------------------------------------------------------------
  // Kategori tahmini (marka bulunamadığında)
  // ------------------------------------------------------------------

  /// Sektör anahtar kelimeleri → kategori kimliği.
  ///
  /// Sıra önemlidir: `eczane` içeren bir başlık `market` kuralından önce
  /// `saglik` olarak sınıflanmalıdır.
  static const List<(String, List<String>)> _sectorRules = [
    (
      'saglik',
      [
        'eczane',
        'eczanesi',
        'hastane',
        'medikal',
        'saglik',
        'klinik',
        'dis hekimi',
        'dishekim',
        'laboratuvar',
        'optik',
        'gozluk',
        'ilac',
        'diyaliz',
        'tip merkezi',
        'muayene',
      ],
    ),
    (
      'ulasim',
      [
        'benzin',
        'akaryakit',
        'petrol',
        'otogaz',
        'lpg',
        'otomotiv',
        'lastik',
        'taksi',
        'dolmus',
        'otobus',
        'havayolu',
        'ucus',
        'oto yedek',
        'otopark',
        'hgs',
        'ogs',
        'arac',
        'servis istasyonu',
      ],
    ),
    (
      'teknoloji',
      [
        'gsm',
        'telefon',
        'iletisim',
        'telekom',
        'bilgisayar',
        'elektronik',
        'teknoloji',
        'beyaz esya',
        'dijital',
        'yazilim',
        'bilisim',
        'fotograf',
        'kamera',
        'mobil telefon',
        'telefonculuk',
        'elektrik malzeme',
      ],
    ),
    (
      'faturalar',
      [
        'elektrik',
        'dogalgaz',
        'enerji',
        'aski',
        'bedas',
        'ayedas',
        'izsu',
        'buski',
        'su idaresi',
        'kanalizasyon',
        'internet',
        'abonelik',
        'aidat',
        'belediye',
        'site yonetimi',
      ],
    ),
    (
      'yemek',
      [
        'restoran',
        'restaurant',
        'lokanta',
        'kafe',
        'cafe',
        'kahve',
        'yemek',
        'pide',
        'kebap',
        'pizza',
        'burger',
        'doner',
        'pastane',
        'bufe',
        'kantin',
        'cigkofte',
        'kumpir',
        'tatli',
        'dondurma',
        'ocakbasi',
        'izgara',
        'mutfak',
      ],
    ),
    (
      'market',
      [
        'market',
        'bakkal',
        'supermarket',
        'gida',
        'sarkuteri',
        'kasap',
        'manav',
        'gros',
        'toptan',
        'besin',
        'firin',
        'unlu mamuller',
      ],
    ),
    (
      'giyim',
      [
        'giyim',
        'tekstil',
        'konfeksiyon',
        'butik',
        'ayakkabi',
        'canta',
        'triko',
        'hazir giyim',
        'deri',
        'gelinlik',
        'terzi',
        'canta dukkan',
      ],
    ),
    (
      'egitim',
      [
        'egitim',
        'okul',
        'kirtasiye',
        'kitap',
        'kurs',
        'yayin',
        'dershane',
        'universite',
        'kolej',
        'anaokulu',
        'akademi',
        'etut',
      ],
    ),
    (
      'eglence',
      [
        'sinema',
        'tiyatro',
        'oyun',
        'konsol',
        'steam',
        'bilet',
        'konser',
        'eğlence',
        'eglence',
      ],
    ),
    (
      'diger_gider',
      [
        'kuafor',
        'berber',
        'guzellik',
        'temizlik',
        'nalbur',
        'hirdavat',
        'cicekci',
        'petshop',
        'kuru temizleme',
        'otel',
        'turizm',
        'spor salonu',
        'fitness',
        'mobilya',
        'ev tekstili',
        'zucaciye',
        'bijuteri',
        'kuyumcu',
      ],
    ),
  ];

  /// Marka bulunamadığında başlık/alt bilgi/iletişim bölgesindeki sektör
  /// kelimelerinden kategori önerir.
  ///
  /// Ürün satırları ve adres bloğu **bilerek** taranmaz; aksi hâlde `SÜT GIDA`
  /// gibi bir ürün adı tüm fişi `market` kategorisine çeker.
  static String? _suggestCategory(List<ReceiptLine> lines, String? company) {
    final scope = <String>[
      if (company != null) OcrTextUtils.phrase(company),
      for (final line in lines)
        if (line.kind == ReceiptLineKind.header ||
            line.kind == ReceiptLineKind.footer ||
            line.kind == ReceiptLineKind.contact)
          line.phrase,
    ].join(' ');

    if (scope.trim().isEmpty) return null;

    for (final rule in _sectorRules) {
      if (rule.$2.any(scope.contains)) return rule.$1;
    }
    return null;
  }
}
