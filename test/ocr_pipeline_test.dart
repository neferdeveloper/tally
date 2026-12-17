import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:gelir_gider_takip/features/scan/utils/ocr_line_assembler.dart';
import 'package:gelir_gider_takip/features/scan/utils/ocr_text_utils.dart';
import 'package:gelir_gider_takip/features/scan/utils/receipt_parser.dart';
import 'package:gelir_gider_takip/features/scan/utils/turkish_ocr_sanitizer.dart';

void main() {
  group('OcrLineAssembler', () {
    test('aynı satırdaki ürün adı ve fiyatı birleştirir', () {
      final text = OcrLineAssembler.fromSpans(const [
        OcrTextSpan(text: 'SÜT 1L', box: Rect.fromLTWH(20, 80, 90, 18)),
        OcrTextSpan(text: '24,50', box: Rect.fromLTWH(180, 82, 50, 16)),
        OcrTextSpan(text: 'EKMEK', box: Rect.fromLTWH(20, 110, 70, 18)),
        OcrTextSpan(text: '10,00', box: Rect.fromLTWH(180, 111, 50, 16)),
        OcrTextSpan(text: 'TOPLAM', box: Rect.fromLTWH(20, 150, 80, 18)),
        OcrTextSpan(text: '34,50', box: Rect.fromLTWH(180, 151, 50, 16)),
      ]);

      expect(text.split('\n'), ['SÜT 1L 24,50', 'EKMEK 10,00', 'TOPLAM 34,50']);
    });

    test('kırık kelimeyi dar boşlukta birleştirir', () {
      final text = OcrLineAssembler.fromSpans(const [
        OcrTextSpan(text: 'TOP', box: Rect.fromLTWH(20, 40, 24, 16)),
        OcrTextSpan(text: 'LAM', box: Rect.fromLTWH(46, 40, 28, 16)),
        OcrTextSpan(text: '53,25', box: Rect.fromLTWH(160, 41, 48, 16)),
      ]);

      expect(text, 'TOPLAM 53,25');
    });
  });

  group('TurkishOcrSanitizer sayı onarımı', () {
    test('tarihteki O/l harflerini rakama çevirir', () {
      final clean = TurkishOcrSanitizer.sanitize('TARİH: 23.0l.2024');
      expect(clean, contains('23.01.2024'));
    });

    test('tutardaki O harfini sıfıra çevirir', () {
      expect(TurkishOcrSanitizer.sanitize('TOPLAM *24,5O'), contains('24,50'));
      expect(TurkishOcrSanitizer.sanitize('TOPLAM *1.85O,75'), contains('1.850,75'));
    });
  });

  group('OcrTextUtils tutar onarımı', () {
    test('nokta ile okunmuş Türk ondalığını çözer', () {
      expect(OcrTextUtils.parseAmount('1.850.75'), 1850.75);
      expect(OcrTextUtils.parseAmount('1.234,56'), 1234.56);
    });
  });

  group('ReceiptParser OCR bozulmaları', () {
    test('sütunlu OCR: adlar sonra fiyatlar yine doğru toplanır', () {
      const ocrText = '''
BİM BİRLEŞİK MAĞAZALAR A.Ş.
TARİH: 05.09.2026
SÜT 1L
EKMEK
24,50
10,00
TOPLAM
34,50
NAKİT
34,50
''';
      final parsed = ReceiptParser.parse(ocrText);
      expect(parsed.companyName, 'BİM');
      expect(parsed.totalAmount, 34.50);
      expect(parsed.items.length, 2);
      expect(parsed.items[0].price, 24.50);
      expect(parsed.items[1].price, 10.00);
      expect(parsed.paymentMethod, 'Nakit');
    });

    test('etiket ve tutar ayrı satırdaysa toplam yine bulunur', () {
      const ocrText = '''
A101 YENİ MAĞAZACILIK A.Ş.
TARİH: 06.09.2026
SÜT 1L
24,50
TOPLAM
53,25
KREDİ KARTI
53,25
''';
      final parsed = ReceiptParser.parse(ocrText);
      expect(parsed.companyName, 'A101');
      expect(parsed.totalAmount, 53.25);
      expect(parsed.items, isNotEmpty);
      expect(parsed.items.first.price, 24.50);
    });

    test('bozuk tarih ve tutar glifi onarılır', () {
      const ocrText = '''
SHELL
TARİH: 04.0l.2026
YAKIT / DİZEL
1.85O,75
TOPLAM
1.85O,75
''';
      final parsed = ReceiptParser.parse(ocrText);
      expect(parsed.companyName, 'Shell');
      expect(parsed.date, DateTime(2026, 1, 4));
      expect(parsed.totalAmount, 1850.75);
    });
  });
}
