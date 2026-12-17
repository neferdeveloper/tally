import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:gelir_gider_takip/features/scan/views/scan_view.dart';
import 'package:gelir_gider_takip/features/scan/utils/receipt_code_parser.dart';
import 'package:gelir_gider_takip/features/scan/utils/receipt_parser.dart';

Map<String, Object> invoice({
  String currency = 'TRY',
  String payable = '1080.00',
}) => {
  'vkntckn': '1111111111',
  'avkntckn': '2222222222',
  'senaryo': 'EARSIVFATURA',
  'tip': 'SATIS',
  'tarih': '2026-10-29',
  'no': 'GIB2026000000001',
  'ettn': '04e26a62-7c00-46d0-878c-6f7c60834525',
  'parabirimi': currency,
  'malhizmettoplam': '1000.00',
  'hesaplanankdv(8)': '40.00',
  'hesaplanankdv(20)': '40.00',
  'vergidahil': '1080.00',
  'odenecek': payable,
};

void main() {
  group('GİB invoice QR', () {
    test('Canlı önizleme yalnızca tek TL satış faturasında tutar gösterir', () {
      final qr = jsonEncode(invoice());
      expect(ScanView.codeHint([qr]), contains('1.080,00'));
      expect(
        ScanView.codeHint([qr, jsonEncode(invoice(payable: '10'))]),
        isNot(contains('₺')),
      );
      expect(
        ScanView.codeHint([jsonEncode(invoice(currency: 'USD'))]),
        isNot(contains('₺')),
      );
    });

    test('Bir kuruş farkta bile seçenekleri ve onayı korur', () {
      const ocr = ParsedReceipt(
        totalAmount: 1080.01,
        rawText: 'x',
        parseConfidence: 0.9,
      );
      final qr = ReceiptCodeParser.parse(jsonEncode(invoice()))!;
      final result = qr.merge(ocr);
      expect(result.totalChoices.map((e) => e.amount), [1080, 1080.01]);
      expect(result.parseConfidence, lessThan(0.45));
      expect(
        qr
            .merge(ocr.copyWith(totalAmount: 1080, parseConfidence: 0.2))
            .parseConfidence,
        0.2,
      );
      expect(
        ReceiptCodeParser.parse(
          jsonEncode(invoice(currency: 'USD')),
        )!.merge(result).totalChoices,
        isEmpty,
      );
    });
    test('reads machine amounts, issuer VKN, date and payable', () {
      final code = ReceiptCodeParser.parse(jsonEncode(invoice()))!;
      expect(code.amount, 1080);
      expect(code.vat, 80);
      expect(code.taxNumber, '1111111111');
      expect(code.date, DateTime(2026, 10, 29));
      expect(code.isArchive, isTrue);
    });
    test('payable takes priority over tax-inclusive pre-discount total', () {
      final code = ReceiptCodeParser.parse(
        jsonEncode(invoice(payable: '999.50')),
      )!;
      expect(code.amount, 999.50);
    });
    test('does not guess an invalid payable from a different total', () {
      expect(
        ReceiptCodeParser.parse(
          jsonEncode(invoice(payable: '1.080,00')),
        )!.amount,
        isNull,
      );
    });
    for (final raw in [
      '8690123456789',
      'https://example.com',
      '{',
      '[]',
      '{"total":120}',
    ]) {
      test(
        'rejects non-invoice payload $raw',
        () => expect(ReceiptCodeParser.parse(raw), isNull),
      );
    }
    test('rejects normalized invalid calendar dates and missing identity', () {
      final data = invoice()..['tarih'] = '2026-02-31';
      expect(ReceiptCodeParser.parse(jsonEncode(data)), isNull);
      data['tarih'] = '2026-10-29';
      data.remove('vkntckn');
      expect(ReceiptCodeParser.parse(jsonEncode(data)), isNull);
    });
    test('QR fields enrich OCR without losing familiar merchant or items', () {
      final ocr = ReceiptParser.parse(
        'BİM BİRLEŞİK MAĞAZALAR A.Ş.\nSÜT 1L 24,50\nTOPLAM 24,50',
      );
      final merged = ReceiptCodeParser.parse(jsonEncode(invoice()))!.merge(ocr);
      expect(merged.companyName, 'BİM');
      expect(merged.totalAmount, 1080);
      expect(merged.items, ocr.items);
      expect(merged.receiptNumber, 'GIB2026000000001');
      expect(merged.warnings.any((w) => w.contains('toplam farklı')), isTrue);
    });
    test('foreign currency never becomes a TL expense', () {
      final merged = ReceiptCodeParser.parse(
        jsonEncode(invoice(currency: 'EUR')),
      )!.merge(const ParsedReceipt(totalAmount: 999, rawText: 'test'));
      expect(merged.totalAmount, isNull);
      expect(merged.warnings.any((w) => w.contains('EUR')), isTrue);
    });
    test('refund does not become a positive sale expense', () {
      final data = invoice()..['tip'] = 'IADE';
      final merged = ReceiptCodeParser.parse(
        jsonEncode(data),
      )!.merge(const ParsedReceipt(totalAmount: 999, rawText: 'test'));
      expect(merged.totalAmount, isNull);
    });
    test('mismatched issuer keeps original OCR', () {
      final original = ParsedReceipt(
        totalAmount: 42,
        date: DateTime(2026, 1, 1),
        receiptNumber: 'ABC2026000000001',
        taxNumber: '9876543210',
        rawText: 'original',
      );
      final merged = ReceiptCodeParser.parse(
        jsonEncode(invoice()),
      )!.merge(original);
      expect(merged.totalAmount, 42);
      expect(merged.date, original.date);
      expect(merged.receiptNumber, original.receiptNumber);
      expect(merged.warnings.any((w) => w.contains('eşleşmiyor')), isTrue);
    });
    test('accepts only public-looking HTTPS links', () {
      expect(
        ReceiptCodeParser.invoiceLink('https://invoice.example.com/a?id=123'),
        isNotNull,
      );
      for (final raw in [
        'http://example.com/a',
        'file:///etc/passwd',
        'javascript:alert(1)',
        'https://localhost/a',
        'https://127.0.0.1/a',
        'https://printer.local/a',
        'https://user:password@example.com/a',
        'https://example.com:8443/a',
      ]) {
        expect(ReceiptCodeParser.invoiceLink(raw), isNull, reason: raw);
      }
    });
  });

  group('Familiar merchant names', () {
    test('wrapped issuer and missing brand prefix resolve to BİM', () {
      for (final title in [
        'BİM\nBİRLEŞİK MAĞAZALAR A.Ş.',
        'BİRLEŞİK MAĞAZALAR A.Ş.',
        'B I M BİRLEŞİK MAĞAZALAR A.Ş.',
      ]) {
        final parsed = ReceiptParser.parse(
          '$title\nTARİH: 29.10.2026\nTOPLAM 125,50',
        );
        expect(parsed.companyName, 'BİM', reason: title);
        expect(parsed.legalCompanyName, isNotNull);
        expect(parsed.merchantAlternatives, isNot(contains('BİM')));
      }
    });
    test('unknown legal suffix is shortened while original title survives', () {
      final parsed = ReceiptParser.parse(
        'YILDIZ ELEKTRONİK LİMİTED ŞİRKETİ\nTOPLAM 250,00',
      );
      expect(parsed.companyName, 'YILDIZ ELEKTRONİK');
      expect(parsed.legalCompanyName, 'YILDIZ ELEKTRONİK LİMİTED ŞİRKETİ');
    });
  });
}
