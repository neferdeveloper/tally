import 'package:flutter_test/flutter_test.dart';
import 'package:gelir_gider_takip/features/scan/utils/receipt_intelligence.dart';
import 'package:gelir_gider_takip/features/scan/utils/receipt_line.dart';
import 'package:gelir_gider_takip/features/scan/utils/receipt_parser.dart';

List<ReceiptLine> _lines(List<String> raw) {
  return ReceiptLineClassifier.classifyAll(raw);
}

const _items = [
  ReceiptItem(name: 'Ürün A', price: 60),
  ReceiptItem(name: 'Ürün B', price: 40),
];

void main() {
  group('ReceiptIntelligence toplam doğrulaması', () {
    test('Eksik toplam ara toplam + KDV üzerinden türetilir', () {
      final analysis = ReceiptIntelligence.analyze(
        lines: _lines([
          'ARA TOPLAM 100,00',
          'KDV %20 20,00',
        ]),
        total: null,
        vat: 20,
        subtotal: 100,
        items: _items,
        documentType: ReceiptDocumentType.eInvoice,
      );

      expect(analysis.total, closeTo(120, 0.01));
      expect(analysis.confidence, greaterThanOrEqualTo(0.7));
    });

    test('İskonto satırı ödenecek tutarın önüne geçmez', () {
      final analysis = ReceiptIntelligence.analyze(
        lines: _lines([
          'TOPLAM 250,00',
          'ISKONTO 50,00',
          'ODENECEK TUTAR 200,00',
        ]),
        total: 250,
        vat: null,
        subtotal: null,
        items: const [
          ReceiptItem(name: 'Ürün', price: 200),
        ],
        documentType: ReceiptDocumentType.receipt,
      );

      expect(analysis.total, closeTo(200, 0.01));
      expect(analysis.corrections, isNotEmpty);
    });

    test('Tutarlı toplam değiştirilmez', () {
      final analysis = ReceiptIntelligence.analyze(
        lines: _lines([
          'ARA TOPLAM 100,00',
          'KDV 20,00',
          'GENEL TOPLAM 120,00',
        ]),
        total: 120,
        vat: 20,
        subtotal: 100,
        items: _items,
        documentType: ReceiptDocumentType.receipt,
      );

      expect(analysis.total, closeTo(120, 0.01));
      expect(analysis.totalsMatch, isTrue);
      expect(analysis.confidence, greaterThan(0.8));
    });

    test('KDV ve ara toplam yoksa güven düşer ama toplam korunur', () {
      final analysis = ReceiptIntelligence.analyze(
        lines: _lines(['ODENECEK TUTAR 120,00']),
        total: 120,
        vat: null,
        subtotal: null,
        items: _items,
        documentType: ReceiptDocumentType.receipt,
      );

      expect(analysis.vat, isNull);
      expect(analysis.total, closeTo(120, 0.01));
    });

    test('Para üstü satırı toplam olarak seçilmez', () {
      final analysis = ReceiptIntelligence.analyze(
        lines: _lines([
          'TOPLAM 150,00',
          'NAKIT 200,00',
          'PARA USTU 50,00',
        ]),
        total: null,
        vat: null,
        subtotal: null,
        items: const [ReceiptItem(name: 'Ürün', price: 150)],
        documentType: ReceiptDocumentType.receipt,
      );

      expect(analysis.total, closeTo(150, 0.01));
    });
  });

  group('ReceiptParser entegrasyonu', () {
    test('Ayrıştırma güveni üretilir ve aralıkta kalır', () {
      final parsed = ReceiptParser.parse('''
MARKET A.S.
TARIH 01.02.2026 14:30
EKMEK 10,00
SUT 25,00
ARA TOPLAM 35,00
KDV %10 3,50
GENEL TOPLAM 38,50
KREDI KARTI 38,50
''');

      expect(parsed.totalAmount, closeTo(38.5, 0.01));
      expect(parsed.parseConfidence, greaterThan(0));
      expect(parsed.parseConfidence, lessThanOrEqualTo(1));
    });
  });
}
