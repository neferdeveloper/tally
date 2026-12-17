import 'package:flutter_test/flutter_test.dart';
import 'package:gelir_gider_takip/features/scan/utils/ocr_text_utils.dart';
import 'package:gelir_gider_takip/features/scan/utils/receipt_parser.dart';

void main() {
  group('Fatura tarama: ödenecek tutar', () {
    test('Fatura ve dönem borcu toplamlarını önceki dönemden ayırır', () {
      for (final label in [
        'Fatura Tutarı',
        'Dönem Borcu',
        'ÖDENECEKTUTAR',
        'Tahsil Edilecek Tutar',
      ]) {
        final result = ReceiptParser.parse(
          'Önceki dönem borcu 450,00\n$label 315,25 TL',
        );
        expect(result.totalAmount, 315.25, reason: label);
      }
      expect(
        ReceiptParser.parse('Önceki dönem fatura tutarı 89,00').totalAmount,
        isNull,
      );
    });

    test('Yalnızca eşit öncelikli farklı toplamlar seçilebilir', () {
      final result = ReceiptParser.parse(
        'KDV 20,00\nGenel toplam 120,00\nÖdenecek tutar 110,00\nÖdenecek tutar 110,00\nTahsil edilecek tutar 105,00',
      );
      expect(result.totalChoices.map((e) => e.amount), [110, 105]);
      expect(result.parseConfidence, lessThan(0.45));
    });

    test(
      'KDV dahil tutar vergi değildir, tahsil edilecek tutar önceliklidir',
      () {
        const totals = [
          'ÖDENECEK TUTAR: 1.150,00 TL',
          'KDV DAHİL TUTAR 1.200,00',
          'VERGİLER DAHİL TOPLAM TUTAR: 1.200,00',
        ];
        for (final order in [totals, totals.reversed]) {
          final result = ReceiptParser.parse(
            [
              'E-FATURA',
              'VERGİLER HARİÇ TOPLAM TUTAR 1.000,00',
              'HESAPLANAN KDV (%20): 200,00',
              ...order,
            ].join('\n'),
          );
          expect(result.totalAmount, 1150);
          expect(result.subtotalAmount, 1000);
          expect(result.vatAmount, 200);
        }
      },
    );

    test('KDV matrahı, indirim ve para üstü ayrı kalır', () {
      final result = ReceiptParser.parse('''
KDV MATRAHI 400,00
TOPLAM İNDİRİM 25,00
KDV %10 40,00
KDV DAHİL TUTAR 440.00
NAKİT 500,00
PARA ÜSTÜ 60,00
''');
      expect(result.totalAmount, 440);
      expect(result.subtotalAmount, 400);
      expect(result.vatAmount, 40);
    });

    test('hesaplanan KDV oranları toplanır, toplu satır iki kez sayılmaz', () {
      const tax = 'HESAPLANAN KDV (%10) 10,50\nHESAPLANAN KDV (%20) 21,00';
      for (final suffix in ['', '\nTOPLAM KDV 31,50']) {
        final receipt = ReceiptParser.parse('$tax$suffix\nTOPLAM 241,50');
        expect(receipt.totalAmount, 241.5);
        expect(receipt.vatAmount, 31.5);
      }
    });

    test('vergi, matrah ve tahsilat tek başlarına satış toplamı sayılmaz', () {
      for (final text in [
        'TOPLAM KDV 75,00',
        'KDV MATRAHI: 300,00',
        'ARA TOPLAM: 250,00',
        'TOPLAM İSKONTO 40,00',
        'NAKİT 200,00\nPARA ÜSTÜ 12,00',
        'ÖDENECEK TUTAR\nTOPLAM KDV: 25,00',
        'TOPLAM TÜKETİM (kWh) 129,85',
        'TARİH 02.03.2025\nVKN 1234567890',
      ]) {
        final result = ReceiptParser.parse(text);
        expect(result.totalAmount, isNull, reason: text);
        expect(result.parseConfidence, lessThan(0.45), reason: text);
      }
    });

    test('sıfır ödenecek tutar için pozitif fiyat önerilmez', () {
      final receipt = ReceiptParser.parse(
        'ÜRÜN A 200,00\nGENEL TOPLAM 200,00\nÖDENECEK TUTAR 0,00 TL',
      );
      expect(receipt.totalAmount, isNull);
      expect(receipt.parseConfidence, lessThan(0.45));
      expect(receipt.warnings.join(' '), contains('sıfır'));
    });

    test('kesinleşmemiş veya çelişkili tutarlar için kontrol istenir', () {
      for (final text in [
        'KALEM 12,00\nEKMEK 15,00',
        'ARA TOPLAM 100,00\nKDV %20 20,00',
        'ÖDENECEK TUTAR 530,00\nÖDENECEK TUTAR 540,00',
        'TOPLAM KDV 25,00\nTOPLAM 20,00',
      ]) {
        final result = ReceiptParser.parse(text);
        expect(result.totalAmount, isNotNull, reason: text);
        expect(result.parseConfidence, lessThan(0.45), reason: text);
        expect(result.warnings.join(' '), contains('kontrol'), reason: text);
      }
      final result = ReceiptParser.parse('ARA TOPLAM 100,00\nKDV %20 20,00');
      expect(result.totalAmount, 120);
    });

    test('birleşmiş OCR satırlarında KDV, ödeme ve genel toplam ayrılır', () {
      for (final row in [
        'ARA TOPLAM 100,00 KDV %20 20,00 GENEL TOPLAM 120,00',
        'ÖDENECEK TUTAR 120,00 TL TOPLAM KDV 20,00',
        'TOPLAM KDV 20,00 ÖDENECEK TUTAR 120,00 TL NAKİT 200,00 PARA ÜSTÜ 80,00',
      ]) {
        final result = ReceiptParser.parse(row);
        expect(result.totalAmount, 120, reason: row);
        expect(result.vatAmount, 20, reason: row);
      }
    });

    test('ara toplam + KDV ürün toplamıyla karıştırılmaz', () {
      final result = ReceiptParser.parse(
        'DEFTER 100,00\nARA TOPLAM 100,00\nKDV %20 20,00\nGENEL TOPLAM 120,00',
      );
      expect(result.totalAmount, 120);
      expect(result.warnings.join(' '), isNot(contains('tutmuyor')));
    });
  });

  group('Fatura tarama: sayı ve tarih biçimleri', () {
    test('tutar alt satıra ayrı para birimi ile yazılabilir', () {
      for (final amount in [
        '12345,67 TL',
        '12.345,67',
        '₺12,345.67',
        '12 345,67 TL',
        '12\u202F345,67',
      ]) {
        final parsed = ReceiptParser.parse(
          'ÖDENECEK TUTAR\n$amount\nKDV: 12,00',
        );
        expect(parsed.totalAmount, 12345.67, reason: amount);
      }
    });

    test('sayı grupları, ₺ ve ürün miktarları birbirine karışmaz', () {
      expect(OcrTextUtils.extractAmounts('TOPLAM 1.850.75'), [1850.75]);
      expect(OcrTextUtils.extractAmounts('TOPLAM ₺1750'), [1750]);
      expect(OcrTextUtils.extractAmounts('TOPLAM 1750 ₺'), [1750]);
      expect(OcrTextUtils.extractAmounts('Tutar: 1 234,56 TL'), [1234.56]);
      expect(OcrTextUtils.extractAmounts('KALEM 2 125,50 TL'), [125.50]);
      expect(OcrTextUtils.extractAmounts('25.12.2026 14:41'), isEmpty);
      expect(OcrTextUtils.extractAmounts('TCKN 12345678901'), isEmpty);
    });

    test('vade ya da son ödeme günü, işlem tarihinin yerine geçmez', () {
      for (final label in ['Son Ödeme Tarihi', 'Ödeme Vadesi', 'Vade Tarihi']) {
        final date = ReceiptParser.parse('$label: 26.12.2026\nTOPLAM 10,00');
        expect(date.date, isNull, reason: label);
        expect(date.warnings.join(' '), contains('tarih'));
      }
    });

    test('vade ve düzenleme tarihi aynı OCR satırında ayırt edilir', () {
      for (final row in [
        'Son ödeme tarihi: 03.06.2026 Fatura tarihi: 25.05.2026',
        'Düzenleme tarihi: 25.05.2026 Vade tarihi: 03.06.2026',
      ]) {
        expect(ReceiptParser.parse(row).date, DateTime(2026, 5, 25));
      }
    });

    test('Türkçe ay adı, OCR satır kırılması ve saat birleştirilir', () {
      final parsed = ReceiptParser.parse('''
Son Ödeme Tarihi: 01.03.2026
Fatura Tarihi:
19 Şubat 2026
SAAT: 13:47
TOPLAM 100,00
''');
      expect(parsed.date, DateTime(2026, 2, 19, 13, 47));
      expect(ReceiptParser.parse('TARİH 29.02.2025').date, isNull);
      expect(
        ReceiptParser.parse('TARİH 29.02.2024').date,
        DateTime(2024, 2, 29),
      );
    });
  });
}
