import 'package:flutter_test/flutter_test.dart';
import 'package:gelir_gider_takip/data/models/transaction.dart';
import 'package:gelir_gider_takip/features/scan/utils/receipt_identity.dart';
import 'package:gelir_gider_takip/features/scan/utils/receipt_rectifier.dart';

void main() {
  test('Fatura numarasını tam eşleştirir, gelir ve farklı günleri eler', () {
    final day = DateTime(2026, 12, 1);
    Transaction entry(TransactionType type) => Transaction(
      id: type.name,
      amount: 87,
      title: 'İzmir',
      companyName: 'İzmir',
      date: day,
      categoryId: 'market',
      type: type,
      rawOcrText: 'No: GIB2026000000001',
    );
    final entries = [
      entry(TransactionType.income),
      entry(TransactionType.expense),
    ];
    final finder = ReceiptDuplicateFinder(entries, 'ABC2026000000001');
    expect(finder.lookup('izmir', 87, day)?.transaction.isExpense, isTrue);
    expect(finder.lookup('izmir', 87, DateTime(2026, 12, 2)), isNull);
    expect(finder.lookup('izmir', 87, null), isNull);
    expect(
      ReceiptDuplicateFinder([
        entries.first,
      ], 'GIB2026000000001').lookup('izmir', 87, day),
      isNull,
    );
    expect(
      ReceiptDuplicateFinder(
        entries,
        'GIB2026000000001',
      ).lookup(null, null, null)?.reason,
      'receipt_number',
    );
  });

  group('ReceiptIdentityResolver', () {
    test('16 haneli sayısal barkod fiş numarası olur', () {
      final identity = ReceiptIdentityResolver.resolve(['0012345678901234']);
      expect(identity.receiptNumber, '0012345678901234');
      expect(identity.productBarcode, isNull);
      expect(identity.fromBarcode, isTrue);
    });

    test('868 ile başlayan geçerli EAN-13 ürün barkodu elenir', () {
      const valid = '8680000000013';
      expect(ReceiptIdentityResolver.isValidEan13(valid), isTrue);
      final identity = ReceiptIdentityResolver.resolve([valid]);
      expect(identity.receiptNumber, isNull);
      expect(identity.productBarcode, valid);
    });

    test('checksum tutmayan 868 barkodu kimlik sayılmaz', () {
      const invalid = '8680000000011';
      expect(ReceiptIdentityResolver.isValidEan13(invalid), isFalse);
      final identity = ReceiptIdentityResolver.resolve([invalid]);
      expect(identity.productBarcode, isNull);
      expect(identity.receiptNumber, invalid);
    });

    test('https fatura bağlantısı ayrı alana düşer', () {
      final identity = ReceiptIdentityResolver.resolve([
        'https://earsiv.example.com/invoice?id=42',
      ]);
      expect(identity.invoiceLink, isNotNull);
      expect(identity.receiptNumber, isNull);
    });

    test('en uzun sayısal kod fiş numarası olarak seçilir', () {
      final identity = ReceiptIdentityResolver.resolve([
        '12345678',
        '1234567890123456789',
      ]);
      expect(identity.receiptNumber, '1234567890123456789');
    });

    test('harf içeren kod sayısal kimlik olarak kullanılmaz', () {
      final identity = ReceiptIdentityResolver.resolve(['AB12345678']);
      expect(identity.receiptNumber, isNull);
      expect(identity.isEmpty, isTrue);
    });
  });

  group('RectifyGeometry', () {
    test('fiş oranındaki dörtgen kullanılabilir', () {
      final quad = [
        const Offset(100, 100),
        const Offset(700, 100),
        const Offset(700, 1500),
        const Offset(100, 1500),
      ];
      expect(RectifyGeometry.isUsable(quad, 1200, 1600), isTrue);
      final size = RectifyGeometry.targetSize(quad);
      expect(size, isNotNull);
      expect(size!.$1, 1400);
      expect(size.$2, 3267);
    });

    test('alana göre çok küçük dörtgen reddedilir', () {
      final quad = [
        const Offset(10, 10),
        const Offset(40, 10),
        const Offset(40, 60),
        const Offset(10, 60),
      ];
      expect(RectifyGeometry.isUsable(quad, 4000, 4000), isFalse);
    });

    test('kare dörtgen reddedilir', () {
      final quad = [
        const Offset(100, 100),
        const Offset(900, 100),
        const Offset(900, 900),
        const Offset(100, 900),
      ];
      expect(RectifyGeometry.isUsable(quad, 1000, 1000), isFalse);
    });

    test('hedef yükseklik üst sınırla kırpılır', () {
      final quad = [
        const Offset(0, 0),
        const Offset(100, 0),
        const Offset(100, 5000),
        const Offset(0, 5000),
      ];
      final size = RectifyGeometry.targetSize(quad);
      expect(size!.$2, lessThanOrEqualTo(8000));
    });
  });
}
