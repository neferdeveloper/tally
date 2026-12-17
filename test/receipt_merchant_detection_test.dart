import 'package:flutter_test/flutter_test.dart';
import 'package:gelir_gider_takip/features/scan/utils/ocr_text_utils.dart';
import 'package:gelir_gider_takip/features/scan/utils/receipt_line.dart';
import 'package:gelir_gider_takip/features/scan/utils/receipt_parser.dart';
import 'package:gelir_gider_takip/features/scan/utils/turkish_ocr_sanitizer.dart';

/// Kullanıcının bildirdiği kök hatanın ("VIP GSM fişi → ŞOK Market") ve
/// benzer yanlış pozitiflerin kalıcı regresyon testleri.
void main() {
  group('Marka tespiti - adres kısaltması tuzakları', () {
    test('VIP GSM fişi: adresteki "SOK." asla ŞOK Market olamaz', () {
      const ocrText = '''
VIP GSM İLETİŞİM
ATATÜRK CAD. 5. SOK. NO:12/A
MERKEZ / ÇANAKKALE
TEL: 0286 217 55 55
TARİH: 12.03.2026  SAAT: 15:20
FİŞ NO: 0042
KONTÖR 250 TL  250,00
SİLİKON KILIF  150,00
TOPLAM  400,00
KREDİ KARTI  400,00
''';
      final parsed = ReceiptParser.parse(ocrText);

      expect(parsed.companyName, 'VIP GSM İLETİŞİM');
      expect(parsed.companyName, isNot('ŞOK Market'));
      expect(parsed.suggestedCategoryId, 'teknoloji');
      expect(parsed.totalAmount, 400.00);
      expect(parsed.receiptNumber, '0042');
      expect(parsed.paymentMethod, 'Kredi Kartı');
      expect(parsed.date, DateTime(2026, 3, 12, 15, 20));
      expect(parsed.items.length, 2);
      expect(parsed.items.first.name, 'KONTÖR');
    });

    test('Adreste "SK." kısaltması geçen bilinmeyen marka ŞOK sayılmaz', () {
      const ocrText = '''
YILMAZ TELEKOM
CUMHURİYET MAH. LALE SK. NO:8
TARİH: 01.04.2026
ŞARJ ALETİ  350,00
TOPLAM  350,00
NAKİT  350,00
''';
      final parsed = ReceiptParser.parse(ocrText);

      expect(parsed.companyName, 'YILMAZ TELEKOM');
      expect(parsed.companyName, isNot('ŞOK Market'));
      expect(parsed.suggestedCategoryId, 'teknoloji');
      expect(parsed.merchantConfidence, lessThan(0.5));
    });

    test('"BİN" kelimesi BİM markasına dönüşmez (yazı ile tutar satırı)', () {
      const ocrText = '''
XYZ TİCARET
MAL TOPLAMI: 1.000,00 TL
HESAPLANAN KDV (%20): 200,00 TL
ÖDENECEK TUTAR: 1.200,00 TL
BİR BİN İKİ YÜZ TÜRK LİRASI
''';
      final parsed = ReceiptParser.parse(ocrText);

      expect(parsed.companyName, 'XYZ TİCARET');
      expect(parsed.companyName, isNot('BİM'));
      expect(parsed.totalAmount, 1200.00);
      expect(parsed.vatAmount, 200.00);
    });

    test('"A101" posta kodu ve sokak numarası A101 markası sayılmaz', () {
      const ocrText = '''
DENİZ BAKKALİYE
101. SOKAK NO:5
34100 FATİH/İSTANBUL
EKMEK  10,00
TOPLAM  10,00
''';
      final parsed = ReceiptParser.parse(ocrText);

      expect(parsed.companyName, 'DENİZ BAKKALİYE');
      expect(parsed.companyName, isNot('A101'));
      expect(parsed.suggestedCategoryId, 'market');
    });

    test('Ürün satırındaki marka kelimesi şirket adı üretmez', () {
      const ocrText = '''
MAHALLE BAKKALI
TARİH: 05.05.2026
ŞOKOLOTA 80GR  18,75
SÜT 1L  24,50
TOPLAM  43,25
''';
      final parsed = ReceiptParser.parse(ocrText);

      expect(parsed.companyName, 'MAHALLE BAKKALI');
      expect(parsed.totalAmount, 43.25);
    });
  });

  group('Marka tespiti - pozitif eşleşmeler', () {
    test('Tek kelimelik "ŞOK" başlığı ŞOK Market olarak tanınır', () {
      const ocrText = '''
ŞOK
YETER DE ARTAR
TARİH: 01.02.2026
SÜT 1L  24,50
TOPLAM  24,50
NAKİT  24,50
''';
      final parsed = ReceiptParser.parse(ocrText);

      expect(parsed.companyName, 'ŞOK Market');
      expect(parsed.suggestedCategoryId, 'market');
      expect(parsed.merchantConfidence, greaterThanOrEqualTo(0.6));
    });

    test('Alt bilgideki marka alan adı kanıt olarak kabul edilir', () {
      const ocrText = '''
KÜÇÜK MARKETİM
TARİH: 02.02.2026
SÜT 1L  24,50
TOPLAM  24,50
Bize ulaşın: www.migros.com.tr
''';
      final parsed = ReceiptParser.parse(ocrText);

      expect(parsed.companyName, 'Migros');
      expect(parsed.suggestedCategoryId, 'market');
    });

    test('OCR ile bozulmuş marka adı toleranslı eşleşir', () {
      const ocrText = '''
MIGR0S JET
TARİH: 03.02.2026
SÜT 1L  24,50
TOPLAM  24,50
''';
      final parsed = ReceiptParser.parse(ocrText);

      expect(parsed.companyName, 'Migros');
    });

    test('Akaryakıt fişi ulaşım kategorisine düşer', () {
      const ocrText = '''
OPET PETROLCÜLÜK A.Ş.
D-100 KARAYOLU ÜZERİ
TARİH: 04.02.2026
YAKIT / DİZEL  1.850,75
TOPLAM  1.850,75
K.KARTI : 1850,75
''';
      final parsed = ReceiptParser.parse(ocrText);

      expect(parsed.companyName, 'Opet');
      expect(parsed.suggestedCategoryId, 'ulasim');
      expect(parsed.totalAmount, 1850.75);
    });
  });

  group('Gelişmiş alanlar', () {
    const ocrText = '''
ŞOK MARKETLER TİCARET A.Ş.
ŞUBE: 1452
BÜYÜK MÜKELLEFLER VDB 1750051846
TARİH: 09.09.2026
SÜT 1L  24,50
TOPLAM  24,50
KREDİ KARTI  24,50
451454******1339
''';

    test('Şube, vergi dairesi ve kart bilgisi okunur', () {
      final parsed = ReceiptParser.parse(ocrText);

      expect(parsed.companyName, 'ŞOK Market');
      expect(parsed.branch, '1452');
      expect(parsed.taxOffice, 'BÜYÜK MÜKELLEFLER');
      expect(parsed.taxNumber, '1750051846');
      expect(parsed.cardBrand, 'Visa');
      expect(parsed.cardLast4, '1339');
      expect(parsed.cardSummary, 'Visa •••• 1339');
      expect(parsed.paymentMethod, 'Kredi Kartı');
      expect(parsed.totalAmount, 24.50);
    });

    test('Mastercard BIN\'i doğru kart markasını üretir', () {
      final parsed = ReceiptParser.parse('''
BİM BİRLEŞİK MAĞAZALAR A.Ş.
TOPLAM  100,00
KREDİ KARTI  100,00
521807******920
''');

      expect(parsed.cardBrand, 'Mastercard');
      expect(parsed.cardLast4, '920');
    });

    test('Belge tipi doğru sınıflanır', () {
      expect(ReceiptParser.parse(ocrText).documentType, ReceiptDocumentType.receipt);
      expect(
        ReceiptParser.parse('ABC LTD\nE-ARŞİV FATURA BİLGİ FİŞİ\nTOPLAM 10,00').documentType,
        ReceiptDocumentType.eArchiveInvoice,
      );
      expect(
        ReceiptParser.parse('ABC LTD\nZ RAPORU\nGÜN SONU\nTOPLAM 10,00').documentType,
        ReceiptDocumentType.zReport,
      );
    });

    test('Okunamayan alanlar için kullanıcıya uyarı üretilir', () {
      final parsed = ReceiptParser.parse('GİZEMLİ SATICI\nSÜT 1L  24,50\nTOPLAM  24,50');

      expect(parsed.warnings, isNotEmpty);
      expect(parsed.warnings.any((w) => w.contains('tarih')), isTrue);
    });

    test('Ayrıştırılmış satırlar tanı amacıyla dışa aktarılır', () {
      final parsed = ReceiptParser.parse(ocrText);

      expect(parsed.lines, isNotEmpty);
      expect(parsed.sanitizedText, contains('ŞOK MARKETLER'));
    });
  });

  group('Satır sınıflandırma', () {
    ReceiptLineKind kindOf(String line) {
      final lines = ReceiptLineClassifier.classifyAll([line]);
      return lines.single.kind;
    }

    test('Adres kısaltmaları adres satırı üretir', () {
      expect(kindOf('ATATÜRK CAD. 5. SOK. NO:12/A'), ReceiptLineKind.address);
      expect(kindOf('CUMHURİYET MAH. LALE SK. NO:8'), ReceiptLineKind.address);
      expect(kindOf('115. Sokak No:1'), ReceiptLineKind.address);
      expect(kindOf('10100 KARESİ / BALIKESİR'), ReceiptLineKind.address);
      expect(kindOf('ÜMRANİYE / İSTANBUL'), ReceiptLineKind.address);
    });

    test('Adres kelimesi içermeyen işletme adı adres sayılmaz', () {
      expect(kindOf('MAHALLE BAKKALI'), isNot(ReceiptLineKind.address));
    });

    test('Toplam, ara toplam ve KDV satırları ayrışır', () {
      expect(kindOf('TOPLAM 100,00'), ReceiptLineKind.total);
      expect(kindOf('GENEL TOPLAM: 205,50 TL'), ReceiptLineKind.total);
      expect(kindOf('ÖDENECEK TUTAR: 1.500,00 TL'), ReceiptLineKind.total);
      expect(kindOf('ARA TOPLAM 3600,00 TL'), ReceiptLineKind.subtotal);
      expect(kindOf('MAL HİZMET TOPLAM TUTARI: 1.250,00 TL'), ReceiptLineKind.subtotal);
      expect(kindOf('TOPKDV *21,58'), ReceiptLineKind.vat);
      expect(kindOf('TOPLAM KDV: 20,55'), ReceiptLineKind.vat);
      expect(kindOf('HESAPLANAN KDV (%20): 250,00 TL'), ReceiptLineKind.vat);
      expect(kindOf('VERGİ (%15) 540,00 TL'), ReceiptLineKind.vat);
    });

    test('Ürün satırındaki KDV ibaresi satırı vergi satırı yapmaz', () {
      expect(kindOf('SÜT 1L %1 KDV *24,50'), isNot(ReceiptLineKind.vat));
    });

    test('Tablo başlığı toplam satırı sanılmaz', () {
      expect(
        kindOf('ÜRÜN AÇIKLAMASI    ADET    FİYAT    TOPLAM'),
        ReceiptLineKind.metadata,
      );
    });

    test('Ayraç ve iletişim satırları doğru türü alır', () {
      expect(kindOf('-------------------------------------------'), ReceiptLineKind.separator);
      expect(kindOf('TEL: 0286 217 55 55'), ReceiptLineKind.contact);
      expect(kindOf('Bize ulaşın: www.sokmarket.com.tr'), ReceiptLineKind.contact);
      expect(kindOf('KREDİ KARTI *53,25'), ReceiptLineKind.payment);
      expect(kindOf('TARİH: 06.09.2026 SAAT: 16:45'), ReceiptLineKind.metadata);
    });
  });

  group('Türkçe OCR temizleyici', () {
    test('Harf harf dizilmiş başlıklar birleştirilir', () {
      expect(TurkishOcrSanitizer.sanitize('T O P L A M'), 'TOPLAM');
      expect(TurkishOcrSanitizer.sanitize('T O P K D V *3,15'), contains('TOPKDV'));
    });

    test('Rakam/harf karışıklığı sözlükle düzeltilir', () {
      expect(TurkishOcrSanitizer.sanitize('T0PLAM *53,25'), 'TOPLAM *53,25');
      expect(TurkishOcrSanitizer.sanitize('K0DV *3,15'), 'KDV *3,15');
    });

    test('Termal baskı bozulmaları düzeltilir', () {
      expect(TurkishOcrSanitizer.sanitize('TORKDV *21,58'), 'TOPKDV *21,58');
      expect(TurkishOcrSanitizer.sanitize('TOPKOV *21,58'), 'TOPKDV *21,58');
      expect(TurkishOcrSanitizer.sanitize('TOPLAN *53,25'), 'TOPLAM *53,25');
    });

    test('Eksik Türkçe aksanlar geri kazanılır', () {
      expect(TurkishOcrSanitizer.sanitize('lPTAL'), 'İPTAL');
      expect(TurkishOcrSanitizer.sanitize('GUNLER'), 'GÜNLER');
      expect(TurkishOcrSanitizer.sanitize('B!LG!'), 'BİLGİ');
      expect(TurkishOcrSanitizer.sanitize('MUSTERI'), 'MÜŞTERİ');
    });

    test('Küçük harfli metin büyük harfe zorlanmaz', () {
      expect(TurkishOcrSanitizer.sanitize('İndirim!'), 'İndirim!');
      expect(TurkishOcrSanitizer.sanitize('Kadın Montu'), 'Kadın Montu');
    });

    test('Aralıklı tutarlar bitişik yazılır', () {
      expect(TurkishOcrSanitizer.sanitize('TOPLAM : * 1.850 , 75'), 'TOPLAM : *1.850,75');
    });

    test('Ürün adları sözlük restorasyonundan zarar görmez', () {
      const line = 'GÜLŞAHASETON125            %20       *20,75';
      expect(TurkishOcrSanitizer.sanitize(line), contains('GÜLŞAHASETON125'));
      expect(TurkishOcrSanitizer.sanitize('SİYAHÇAY 1KG FSKBRLK %1. *99.50'),
          contains('SİYAHÇAY'));
    });
  });

  group('OCR metin yardımcıları', () {
    test('Görsel olarak karışan karakterler aynı anahtara düşer', () {
      expect(OcrTextUtils.wordKey('T0PLAM'), OcrTextUtils.wordKey('TOPLAM'));
      expect(OcrTextUtils.wordKey('B1M'), OcrTextUtils.wordKey('BİM'));
      expect(OcrTextUtils.wordKey('lPTAL'), OcrTextUtils.wordKey('İPTAL'));
      expect(OcrTextUtils.wordKey('ŞOK'), OcrTextUtils.wordKey('SOK'));
    });

    test('Bulanık eşleşme uzun kelimelerde çalışır, kısada kapalıdır', () {
      expect(OcrTextUtils.looksLike('TOPLAN', 'TOPLAM'), isTrue);
      expect(OcrTextUtils.looksLike('FPTURA', 'FATURA'), isTrue);
      expect(OcrTextUtils.looksLike('SOK', 'SK'), isFalse);
      expect(OcrTextUtils.looksLike('BIM', 'BIN'), isFalse);
    });

    test('Türk ondalık biçimi doğru çözülür', () {
      expect(OcrTextUtils.parseAmount('1.234,56'), 1234.56);
      expect(OcrTextUtils.parseAmount('1234,56'), 1234.56);
      expect(OcrTextUtils.parseAmount('99.50'), 99.50);
      expect(OcrTextUtils.parseAmount('1.234'), 1234.0);
      expect(OcrTextUtils.parseAmount('₺1.850,75'), 1850.75);
    });

    test('VKN ve kart numaraları tutar olarak sayılmaz', () {
      expect(OcrTextUtils.extractAmounts('BÜYÜK MÜKELLEFLER VDB 1750051846'), isEmpty);
      expect(OcrTextUtils.extractAmounts('451454******1339'), isEmpty);
      expect(OcrTextUtils.extractAmounts('TOPLAM *151.00'), [151.00]);
      expect(OcrTextUtils.extractAmounts('SÜT 1L %1 KDV *24,50'), [24.50]);
    });

    test('A101 toleranslı kalıbı sınır korumalıdır', () {
      final pattern = OcrTextUtils.buildTolerantRegex('a101')!;

      expect(pattern.hasMatch(OcrTextUtils.asciiFold('A101')), isTrue);
      expect(pattern.hasMatch(OcrTextUtils.asciiFold('A-101')), isTrue);
      expect(pattern.hasMatch(OcrTextUtils.asciiFold('A - 101')), isTrue);
      expect(pattern.hasMatch(OcrTextUtils.asciiFold('A1O1')), isTrue);
      expect(pattern.hasMatch(OcrTextUtils.asciiFold('BANKA 101')), isFalse);
      expect(pattern.hasMatch(OcrTextUtils.asciiFold('SAYFA 101')), isFalse);
      expect(pattern.hasMatch(OcrTextUtils.asciiFold('10100 KARESİ')), isFalse);
      expect(pattern.hasMatch(OcrTextUtils.asciiFold('FATURA NO: 0123456789101')), isFalse);
    });
  });

  group('Uçtan uca gerçekçi fiş', () {
    const ocrText = '''
GÜLHAN TELEKOMÜNİKASYON
İSTİKLAL CAD. NO:45/A
BEYOĞLU / İSTANBUL
VERGİ DAİRESİ: BEYOĞLU
VKN: 1234567890
TARİH: 15.06.2026 SAAT: 11:30
FİŞ NO: 0311
KULAKLIK  750,00
EKRAN KORUYUCU  250,00
TOPLAM  1.000,00
KREDİ KARTI  1.000,00
VISA  4025******1234
TEŞEKKÜR EDERİZ, İYİ GÜNLER
www.gulhantelekom.com
''';

    test('Tüm alanlar doğru okunur ve yanlış marka üretilmez', () {
      final parsed = ReceiptParser.parse(ocrText);

      expect(parsed.companyName, 'GÜLHAN TELEKOMÜNİKASYON');
      expect(parsed.suggestedCategoryId, 'teknoloji');
      expect(parsed.totalAmount, 1000.00);
      expect(parsed.date, DateTime(2026, 6, 15, 11, 30));
      expect(parsed.receiptNumber, '0311');
      expect(parsed.paymentMethod, 'Kredi Kartı');
      expect(parsed.cardBrand, 'Visa');
      expect(parsed.cardLast4, '1234');
      expect(parsed.taxOffice, 'BEYOĞLU');
      expect(parsed.taxNumber, '1234567890');
      expect(parsed.documentType, ReceiptDocumentType.receipt);
      expect(parsed.items.length, 2);
      expect(parsed.items[0].name, 'KULAKLIK');
      expect(parsed.items[1].name, 'EKRAN KORUYUCU');
    });

    test('Kalem toplamı ile fiş toplamı uyumlu olduğunda uyarı üretilmez', () {
      final parsed = ReceiptParser.parse(ocrText);

      expect(parsed.warnings.any((w) => w.contains('tutmuyor')), isFalse);
      expect(parsed.warnings.any((w) => w.contains('Toplam tutar okunamadı')), isFalse);
    });

    test('Ürün adları marka sanılmaz', () {
      final parsed = ReceiptParser.parse('''
BİM BİRLEŞİK MAĞAZALAR A.Ş.
TARİH: 15.06.2026
MİGROS MARKA SÜT 1L  24,50
A101 POŞET  2,50
ŞOK ÇİKOLATA  18,75
TOPLAM  45,75
NAKİT  45,75
''');

      // Başlıktaki gerçek marka kazanır, ürün adlarındaki markalar kazanmaz.
      expect(parsed.companyName, 'BİM');
      expect(parsed.totalAmount, 45.75);
      expect(parsed.items.length, 3);
      expect(parsed.items[0].name, contains('MİGROS'));
      expect(parsed.items[1].name, contains('A101'));
      expect(parsed.items[2].name, contains('ŞOK'));
    });
  });
}

