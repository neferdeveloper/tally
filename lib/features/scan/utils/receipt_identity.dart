import '../../../data/models/transaction.dart';
import 'receipt_code_parser.dart';

/// Barkodlardan çıkarılan belge kimliği.
///
/// Türkiye'de ÖKC fişinin altındaki barkod **belge kimliğini** taşır; tutar
/// veya kalem bilgisi taşımaz. Bu yüzden barkod burada yalnızca:
/// * fiş numarası boş kaldığında kimlik alanını doldurmak,
/// * aynı fişin iki kez kaydedilmesini yakalamak,
/// * Yinelenen fişleri ayırt etmek
/// için kullanılır. Tutar asla barkoddan okunmaz.
class ReceiptIdentity {
  const ReceiptIdentity({
    this.receiptNumber,
    this.invoiceNumber,
    this.taxNumber,
    this.invoiceLink,
    this.productBarcode,
    this.codes = const [],
    this.fromBarcode = false,
  });

  final String? receiptNumber;
  final String? invoiceNumber;
  final String? taxNumber;
  final Uri? invoiceLink;

  /// Ürün barkodu (868/869 EAN) tespit edildiyse; kimlik olarak kullanılmaz.
  final String? productBarcode;

  final List<String> codes;
  final bool fromBarcode;

  /// Kullanılabilir bir kimlik çıktı mı? (Ham kod listesi buraya dahil değil.)
  bool get isEmpty =>
      receiptNumber == null && invoiceNumber == null && invoiceLink == null;
}

abstract final class ReceiptIdentityResolver {
  /// 8-22 haneli sayısal kodlar fiş numarası adayıdır; EAN-13 (868/869) ürün
  /// barkodudur ve elenir.
  static ReceiptIdentity resolve(List<String> codes) {
    String? invoiceNumber;
    String? taxNumber;
    Uri? link;
    String? productBarcode;
    final numeric = <String>[];

    for (final raw in codes) {
      final code = raw.trim();
      if (code.isEmpty) continue;

      final official = ReceiptCodeParser.parse(code);
      if (official != null) {
        invoiceNumber ??= official.invoiceNumber;
        taxNumber ??= official.taxNumber;
        continue;
      }

      final invoiceLink = ReceiptCodeParser.invoiceLink(code);
      if (invoiceLink != null) {
        link ??= invoiceLink;
        continue;
      }

      final digits = code.replaceAll(RegExp(r'\D'), '');
      if (!RegExp(r'^\d+$').hasMatch(code)) continue;

      if (isProductEan(digits)) {
        productBarcode ??= digits;
        continue;
      }
      if (digits.length >= 8 && digits.length <= 22) {
        numeric.add(digits);
      }
    }

    numeric.sort((a, b) => b.length.compareTo(a.length));
    final receiptNumber = numeric.isNotEmpty ? numeric.first : invoiceNumber;

    return ReceiptIdentity(
      receiptNumber: receiptNumber,
      invoiceNumber: invoiceNumber,
      taxNumber: taxNumber,
      invoiceLink: link,
      productBarcode: productBarcode,
      codes: List.unmodifiable(codes),
      fromBarcode: receiptNumber != null || invoiceNumber != null,
    );
  }

  /// 868/869 ile başlayan ve sağlama toplamı tutan EAN-13 ürün barkodudur.
  static bool isProductEan(String digits) {
    if (digits.length != 13) return false;
    if (!digits.startsWith('868') && !digits.startsWith('869')) return false;
    return isValidEan13(digits);
  }

  static bool isValidEan13(String digits) {
    if (digits.length != 13) return false;
    var sum = 0;
    for (var i = 0; i < 12; i++) {
      final value = int.tryParse(digits[i]);
      if (value == null) return false;
      sum += i.isEven ? value : value * 3;
    }
    final check = (10 - (sum % 10)) % 10;
    return check == int.tryParse(digits[12]);
  }
}

/// Aynı fişin ikinci kez kaydedilmesini yakalayan eşleştirici.
class DuplicateReceipt {
  const DuplicateReceipt({required this.transaction, required this.reason});

  final Transaction transaction;

  /// `receipt_number` = belge numarası eşleşti; `content` = satıcı + tutar +
  /// gün aynı.
  final String reason;
}

/// Belge numarasını bir kez ara. Formdaki düzeltmeler sırasında yalnızca
/// firma, gün ve kuruş üzerinden oluşturulan dizine bakılır.
class ReceiptDuplicateFinder {
  final _byContent = <(String, int, int), Transaction>{};
  DuplicateReceipt? _byNumber;

  ReceiptDuplicateFinder(
    Iterable<Transaction> existing,
    String? receiptNumber,
  ) {
    final number = receiptNumber?.trim() ?? '';
    final pattern = number.length >= 6 && number.length <= 64
        ? RegExp(r'\b' + RegExp.escape(number) + r'\b', caseSensitive: false)
        : null;
    for (final tx in existing) {
      if (!tx.isExpense) continue;
      if (_byNumber == null &&
          pattern != null &&
          pattern.hasMatch(tx.rawOcrText ?? '')) {
        _byNumber = DuplicateReceipt(transaction: tx, reason: 'receipt_number');
      }
      final name = _normalizeName(tx.companyName);
      if (name != null) _byContent[_key(name, tx.amount, tx.date)] = tx;
    }
  }

  static DuplicateReceipt? find({
    required List<Transaction> existing,
    required double? total,
    required DateTime? date,
    required String? companyName,
    required String rawText,
    required String? receiptNumber,
  }) => ReceiptDuplicateFinder(
    existing,
    receiptNumber,
  ).lookup(companyName, total, date);

  static (String, int, int) _key(String name, double total, DateTime day) => (
    name,
    (total * 100).round(),
    day.year * 10000 + day.month * 100 + day.day,
  );

  DuplicateReceipt? lookup(String? company, double? total, DateTime? day) {
    if (_byNumber != null) return _byNumber;
    final name = _normalizeName(company);
    if (day == null ||
        name == null ||
        total == null ||
        !total.isFinite ||
        total <= 0) {
      return null;
    }
    final tx = _byContent[_key(name, total, day)];
    return tx == null
        ? null
        : DuplicateReceipt(transaction: tx, reason: 'content');
  }

  static String? _normalizeName(String? value) {
    if (value == null) return null;
    final folded = value
        .replaceAll('İ', 'i')
        .toLowerCase()
        .replaceAll('ı', 'i')
        .replaceAll('ş', 's')
        .replaceAll('ğ', 'g')
        .replaceAll('ü', 'u')
        .replaceAll('ö', 'o')
        .replaceAll('ç', 'c')
        .replaceAll(RegExp(r'[^a-z0-9]+'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    return folded.isEmpty ? null : folded;
  }
}
