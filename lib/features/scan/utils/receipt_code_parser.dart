import 'dart:convert';

import 'receipt_parser.dart';

/// Invoice data encoded by the GİB QR standard. A product barcode or an
/// arbitrary JSON object must never be interpreted as an expense.
class ReceiptCodeData {
  const ReceiptCodeData({
    required this.invoiceNumber,
    required this.date,
    required this.taxNumber,
    required this.currency,
    required this.raw,
    this.amount,
    this.vat,
    this.subtotal,
    this.companyName,
    this.isArchive = false,
    this.isSale = true,
  });

  final String invoiceNumber;
  final DateTime date;
  final String taxNumber;
  final String currency;
  final String raw;
  final double? amount;
  final double? vat;
  final double? subtotal;
  final String? companyName;
  final bool isArchive;
  final bool isSale;

  bool get isTry => currency == 'TRY' || currency == 'TRL';
  bool get canUseAmount => isTry && isSale;

  /// Uses exact QR fields only for the same invoice. OCR still supplies items,
  /// payment method and the familiar shop name; all changes stay reviewable.
  ParsedReceipt merge(ParsedReceipt ocr) {
    final warnings = <String>[
      ...ocr.warnings.where(
        (warning) =>
            !(canUseAmount &&
                amount != null &&
                warning.startsWith('Toplam tutar')) &&
            !warning.startsWith('Fiş tarihi okunamadı'),
      ),
    ];
    final differentNumber =
        ocr.receiptNumber != null &&
        ocr.receiptNumber!.length == 16 &&
        ocr.receiptNumber != invoiceNumber;
    final differentIssuer = ocr.taxNumber != null && ocr.taxNumber != taxNumber;
    if (differentNumber || differentIssuer) {
      return _copy(
        ocr,
        warnings: [
          ...ocr.warnings,
          'QR ile okunan belge, fotoğraftaki belgeyle eşleşmiyor. OCR bilgileri korundu.',
        ],
      );
    }
    if (!isTry) {
      warnings.add(
        'QR para birimi $currency. TL tutarını kontrol edip elle girin.',
      );
    }
    if (!isSale) {
      warnings.add(
        'QR satış faturası değil. Harcama tutarını kontrol edip elle girin.',
      );
    }
    final conflict =
        canUseAmount &&
        amount != null &&
        ocr.totalAmount != null &&
        (amount! - ocr.totalAmount!).abs() >= 0.005;
    if (conflict) {
      warnings.add(
        'QR ve fotoğraftaki toplam farklı. Ödenecek tutarı kontrol edin.',
      );
    }
    warnings.add('Fatura QR bilgileri okundu; belge doğrulaması yapılmadı.');
    final base = companyName == null || ocr.companyName != null
        ? ocr
        : ReceiptParser.parse('$companyName\n${ocr.rawText}');
    return _copy(
      base,
      amount: canUseAmount ? amount : null,
      totalChoices: !canUseAmount || amount == 0
          ? const []
          : ParsedReceipt.distinctTotals([
              if (amount != null) (amount: amount!, source: 'Fatura QR'),
              ...ocr.readings('Fotoğraf'),
            ]),
      confidence: conflict || !canUseAmount || amount == 0
          ? 0
          : ocr.parseConfidence,
      clearAmount: !canUseAmount,
      date: date,
      number: invoiceNumber,
      taxNumber: taxNumber,
      vat: canUseAmount ? vat : null,
      subtotal: canUseAmount ? subtotal : null,
      rawCode: raw,
      type: isArchive
          ? ReceiptDocumentType.eArchiveInvoice
          : ReceiptDocumentType.eInvoice,
      warnings: warnings,
    );
  }

  static ParsedReceipt _copy(
    ParsedReceipt source, {
    double? amount,
    bool clearAmount = false,
    List<ReceiptTotal>? totalChoices,
    double? confidence,
    DateTime? date,
    String? number,
    String? taxNumber,
    double? vat,
    double? subtotal,
    String? rawCode,
    ReceiptDocumentType? type,
    required List<String> warnings,
  }) => ParsedReceipt(
    totalChoices: totalChoices ?? source.totalChoices,
    parseConfidence: confidence ?? source.parseConfidence,
    totalAmount: clearAmount ? null : amount ?? source.totalAmount,
    date: date ?? source.date,
    companyName: source.companyName,
    legalCompanyName: source.legalCompanyName,
    vatAmount: clearAmount ? null : vat ?? source.vatAmount,
    suggestedCategoryId: source.suggestedCategoryId,
    receiptNumber: number ?? source.receiptNumber,
    paymentMethod: source.paymentMethod,
    items: source.items,
    rawText: rawCode == null
        ? source.rawText
        : '${source.rawText}\n\n[QR]\n$rawCode'.trim(),
    merchantConfidence: source.merchantConfidence,
    merchantEvidence: source.merchantEvidence,
    merchantAlternatives: source.merchantAlternatives,
    merchantLogoAsset: source.merchantLogoAsset,
    documentType: type ?? source.documentType,
    branch: source.branch,
    taxNumber: taxNumber ?? source.taxNumber,
    taxOffice: source.taxOffice,
    cardBrand: source.cardBrand,
    cardLast4: source.cardLast4,
    subtotalAmount: clearAmount ? null : subtotal ?? source.subtotalAmount,
    warnings: warnings,
    lines: source.lines,
    sanitizedText: source.sanitizedText,
  );
}

abstract final class ReceiptCodeParser {
  static ReceiptCodeData? parse(String raw) {
    if (raw.length > 32768) return null;
    try {
      final data = jsonDecode(raw.trim());
      if (data is! Map<String, dynamic>) return null;
      final tax = data['vkntckn']?.toString() ?? '';
      final number = data['no']?.toString() ?? '';
      final dateText = data['tarih']?.toString() ?? '';
      final scenario = data['senaryo']?.toString().toUpperCase() ?? '';
      final currency = data['parabirimi']?.toString().toUpperCase() ?? '';
      if (!RegExp(r'^\d{10,11}$').hasMatch(tax) ||
          !RegExp(r'^[A-Za-z0-9]{3}\d{13}$').hasMatch(number) ||
          !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(dateText) ||
          !scenario.contains('FATURA') ||
          !RegExp(r'^[A-Z]{3}$').hasMatch(currency)) {
        return null;
      }
      final date = DateTime.tryParse(dateText);
      if (date == null ||
          date.year < 2000 ||
          date.toIso8601String().substring(0, 10) != dateText) {
        return null;
      }
      final vatFields = data.entries.where(
        (entry) => RegExp(r'^hesaplanankdv\s*\([^)]*\)$').hasMatch(entry.key),
      );
      final vatTotal = _amount(data['hesaplanankdv']);
      final vats = vatFields.map((entry) => _amount(entry.value)).toList();
      return ReceiptCodeData(
        invoiceNumber: number,
        date: date,
        taxNumber: tax,
        currency: currency,
        raw: raw,
        // Never replace a missing/invalid payable with the pre-discount total.
        amount: data.containsKey('odenecek')
            ? _amount(data['odenecek'])
            : _amount(data['vergidahil']),
        subtotal: _amount(data['malhizmettoplam']),
        vat:
            vatTotal ??
            (vats.isEmpty || vats.any((v) => v == null)
                ? null
                : vats.fold<double>(0, (sum, value) => sum + value!)),
        companyName: (data['unvan'] ?? data['saticiunvan'])?.toString(),
        isArchive: scenario == 'EARSIVFATURA',
        isSale: data['tip']?.toString().toUpperCase() == 'SATIS',
      );
    } on FormatException {
      return null;
    }
  }

  /// QR uses machine decimal notation, independently from Turkish OCR amounts.
  static double? _amount(Object? value) {
    if (value == null) return null;
    final text = value.toString().trim();
    if (!RegExp(r'^\d+(?:\.\d{1,2})?$').hasMatch(text)) return null;
    final amount = double.tryParse(text);
    return amount != null && amount.isFinite && amount >= 0 && amount < 1e12
        ? amount
        : null;
  }

  static Uri? invoiceLink(String raw) {
    if (raw.length > 8192) return null;
    final uri = Uri.tryParse(raw.trim());
    if (uri == null ||
        uri.scheme != 'https' ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        (uri.hasPort && uri.port != 443)) {
      return null;
    }
    final host = uri.host.toLowerCase();
    if (!host.contains('.') ||
        host.endsWith('.local') ||
        host.endsWith('.localhost') ||
        host.endsWith('.internal') ||
        RegExp(r'^[\d.]+$').hasMatch(host) ||
        host.contains(':')) {
      return null;
    }
    return uri;
  }
}
