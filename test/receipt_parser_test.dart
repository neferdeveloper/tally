import 'package:flutter_test/flutter_test.dart';
import 'package:gelir_gider_takip/features/scan/utils/receipt_parser.dart';
import 'package:gelir_gider_takip/features/scan/utils/turkish_ocr_sanitizer.dart';

void main() {
  group('ReceiptParser Tests', () {
    test('A101 Fişi - Standart Başlık ile A101 Tespiti', () {
      const ocrText = '''
A101 YENİ MAĞAZACILIK A.Ş.
SARAY MAH. NAYA SK. NO: 2/A
ÜMRANİYE / İSTANBUL
TARİH: 06.09.2026 SAAT: 16:45
FİŞ NO: 0255
SÜT 1L %1 KDV *24,50
EKMEK 200GR *10,00
ÇİKOLATA 80GR %10 *18,75
TOPKDV *3,15
TOPLAM *53,25
KREDİ KARTI *53,25
''';
      final clean = TurkishOcrSanitizer.sanitize(ocrText);
      final parsed = ReceiptParser.parse(clean);

      expect(parsed.totalAmount, 53.25);
      expect(parsed.companyName, 'A101');
      expect(parsed.suggestedCategoryId, 'market');
      expect(parsed.receiptNumber, '0255');
      expect(parsed.paymentMethod, 'Kredi Kartı');
      expect(parsed.items.length, greaterThanOrEqualTo(2));
    });

    test(
      'A101 Fişi - Tireli "A-101" ve "A-101 FİŞİ" Formatı (Kullanıcının Belirttiği Durum)',
      () {
        const ocrText = '''
A-101
HARCA HARCA BİTMEZ
TARİH: 07.09.2026
FİŞ NO: 0014
BEYAZ PEYNİR 500GR %1 *85,00
SÜT 1L *24,50
TOPLAM *109,50
KREDİ KARTI *109,50
''';
        final clean = TurkishOcrSanitizer.sanitize(ocrText);
        final parsed = ReceiptParser.parse(clean);

        expect(parsed.totalAmount, 109.50);
        expect(parsed.companyName, 'A101');
        expect(parsed.suggestedCategoryId, 'market');
        expect(parsed.paymentMethod, 'Kredi Kartı');
      },
    );

    test('A101 Fişi - Boşluklu "A - 101" ve OCR Harf Karışması "A1O1"', () {
      const ocrText = '''
A - 101
SARAY MAH. CAD. NO: 12
SÜT 1L %1 KDV *24,50
TOPLAM *24,50
NAKİT *24,50
''';
      final clean = TurkishOcrSanitizer.sanitize(ocrText);
      final parsed = ReceiptParser.parse(clean);

      expect(parsed.totalAmount, 24.50);
      expect(parsed.companyName, 'A101');
      expect(parsed.suggestedCategoryId, 'market');
      expect(parsed.paymentMethod, 'Nakit');
    });

    test(
      'A101 Fişi - Slogan ve Resmi Ünvan ("HARCA HARCA BİTMEZ", "YENİ MAĞAZACILIK")',
      () {
        const ocrText = '''
YENİ MAĞAZACILIK A.Ş.
HARCA HARCA BİTMEZ
MAHMUTBEY CAD.
TARİH: 01.09.2026
EKMEK 200GR *10,00
TOPLAM *10,00
''';
        final clean = TurkishOcrSanitizer.sanitize(ocrText);
        final parsed = ReceiptParser.parse(clean);

        expect(parsed.totalAmount, 10.00);
        expect(parsed.companyName, 'A101');
        expect(parsed.suggestedCategoryId, 'market');
      },
    );

    test('BİM Market Fişi - TOPLAM *34,50 ve Şirket Adı BİM', () {
      const ocrText = '''
BİM BİRLEŞİK MAĞAZALAR A.Ş.
GIDA MARKET
TARİH: 05.09.2026 SAAT: 14:22
FİŞ NO: 0142
SÜT 1L %1 KDV *24,50
EKMEK *10,00
TOPKDV *3,45
TOPLAM *34,50
KREDİ KARTI *34,50
''';
      final clean = TurkishOcrSanitizer.sanitize(ocrText);
      final parsed = ReceiptParser.parse(clean);

      expect(parsed.totalAmount, 34.50);
      expect(parsed.companyName, 'BİM');
      expect(parsed.suggestedCategoryId, 'market');
    });

    test('ŞOK Market Fişi - Şirket Adı ŞOK Market', () {
      const ocrText = '''
ŞOK MARKETLER TİCARET A.Ş.
ŞUBE: 1452
PEYNİR 500GR %10 *85,00
TOPLAM *85,00
NAKİT *85,00
''';
      final clean = TurkishOcrSanitizer.sanitize(ocrText);
      final parsed = ReceiptParser.parse(clean);

      expect(parsed.totalAmount, 85.00);
      expect(parsed.companyName, 'ŞOK Market');
      expect(parsed.suggestedCategoryId, 'market');
    });

    test('Ürün Satırı Asla Şirket Adı Olarak Seçilmemeli', () {
      const ocrText = '''
TARİH: 07.09.2026 SAAT: 12:00
FİŞ NO: 999
DOMATES SALÇASI 830GR %1 *45,00
DETERJAN 4KG %20 *120,00
TOPLAM *165,00
''';
      final clean = TurkishOcrSanitizer.sanitize(ocrText);
      final parsed = ReceiptParser.parse(clean);

      expect(parsed.totalAmount, 165.00);
      expect(parsed.companyName, isNot('DOMATES SALÇASI 830GR %1 *45,00'));
      expect(parsed.companyName, isNot('DETERJAN 4KG %20 *120,00'));
      expect(parsed.companyName, isNull);
    });

    test(
      'A101 Yanlış Eşleşme Tuzağı - Fatura 101, Banka 101 veya 10100 Posta Kodu Asla A101 Olamaz',
      () {
        const ocrText = '''
FATURA NO: 0123456789101
10100 KARESİ / BALIKESİR
BANKA 101
SAYFA 101
TOPLAM 250,00 TL
''';
        final parsed = ReceiptParser.parse(ocrText);

        expect(parsed.companyName, isNot('A101'));
        expect(parsed.suggestedCategoryId, isNot('market'));
      },
    );

    test('E-Arşiv Fatura - ÖDENECEK TUTAR 1.500,00 TL', () {
      const ocrText = '''
ABC TİCARET LİMİTED ŞİRKETİ
VERGİ NO: 1234567890
FATURA TARİHİ: 01/09/2026
FATURA NO: GIB2026000001234
MAL HİZMET TOPLAM TUTARI: 1.250,00 TL
HESAPLANAN KDV (%20): 250,00 TL
ÖDENECEK TUTAR: 1.500,00 TL
BİR BİN BEŞ YÜZ TÜRK LİRASI
''';
      final clean = TurkishOcrSanitizer.sanitize(ocrText);
      final parsed = ReceiptParser.parse(clean);
      expect(parsed.totalAmount, 1500.00);
      expect(parsed.companyName, 'ABC TİCARET');
      expect(parsed.legalCompanyName, 'ABC TİCARET LİMİTED ŞİRKETİ');
      expect(parsed.receiptNumber, 'GIB2026000001234');
    });

    test('Ayrı satırda TOPLAM ve tutar', () {
      const ocrText = '''
STARBUCKS COFFEE
TARİH: 03.09.2026
2X LATTE 280,00
TOPLAM
280,00 TL
''';
      final clean = TurkishOcrSanitizer.sanitize(ocrText);
      final parsed = ReceiptParser.parse(clean);
      expect(parsed.totalAmount, 280.00);
      expect(parsed.companyName, 'Starbucks');
      // Kahve zincirleri artık ayrı 'kafe' kategorisine düşer.
      expect(parsed.suggestedCategoryId, 'kafe');
    });

    test('Aralıklı virgül ve yıldız işareti (* 1.850 , 75)', () {
      const ocrText = '''
SHELL PETROL A.Ş.
YAKIT / DİZEL
TOPLAM : * 1.850 , 75
K.KARTI : 1850,75
''';
      final clean = TurkishOcrSanitizer.sanitize(ocrText);
      final parsed = ReceiptParser.parse(clean);
      expect(parsed.totalAmount, 1850.75);
      expect(parsed.companyName, 'Shell');
      expect(parsed.suggestedCategoryId, 'ulasim');
    });

    test('Eczane Fişi - GENEL TOPLAM', () {
      const ocrText = '''
ŞİFA ECZANESİ
KADIKÖY / İSTANBUL
TARİH: 02.09.2026
İLAÇ A %10 120,00
İLAÇ B %10 85,50
TOPLAM KDV: 20,55
GENEL TOPLAM: 205,50 TL
NAKİT: 205,50
''';
      final clean = TurkishOcrSanitizer.sanitize(ocrText);
      final parsed = ReceiptParser.parse(clean);
      expect(parsed.totalAmount, 205.50);
      expect(parsed.companyName, 'ŞİFA ECZANESİ');
      expect(parsed.suggestedCategoryId, 'saglik');
      expect(parsed.paymentMethod, 'Nakit');
    });

    test('Gerçek Kullanıcı Fişi 1 - BİM E-Arşiv Fatura Bilgi Fişi', () {
      const ocrText = '''
BİM BİRLEŞİK MAĞAZALAR A.Ş.
NUSRATİYE MAH. MANOLYA SOK. NO:4/1
ÇORLU/TEKİRDAĞ
BÜYÜK MÜKELLEFLER VDB 1750051846

E-ARŞİV FATURA BİLGİ FİŞİ

23.01.2024 11:40        NO : 20
ETTN b4e007ec-1592-42d7-93e6-08fc3fa17673

SİYAHÇAY 1KG FSKBRLK %1.       *99.50
SÜT Y.YAĞLI 1L DOST  %1.       *20.50
NOODLE 5Lİ TAVUK350G %1.       *31.00
-------------------------------------
TOPKDV                          *1.50
TOPLAM                         *151.00
-------------------------------------
Banka Kredi Kartı (1)
                               *151.00
YAPI KREDİ
I:2600572698 T:00A061AD 521807******920
23.01.2024 11:40 B:75 S:3
Onay No:224035   Ref.No:2227608463
''';
      final parsed = ReceiptParser.parse(ocrText);

      expect(parsed.companyName, 'BİM');
      expect(parsed.totalAmount, 151.00);
      expect(parsed.vatAmount, 1.50);
      expect(parsed.receiptNumber, '20');
      expect(parsed.date, DateTime(2024, 1, 23, 11, 40));
      expect(parsed.paymentMethod, 'Kredi Kartı');
      expect(parsed.suggestedCategoryId, 'market');
      expect(parsed.items.length, 3);
      expect(parsed.items[0].name, contains('SİYAHÇAY'));
      expect(parsed.items[0].price, 99.50);
      expect(parsed.items[1].name, contains('SÜT'));
      expect(parsed.items[1].price, 20.50);
      expect(parsed.items[2].name, contains('NOODLE'));
      expect(parsed.items[2].price, 31.00);
    });

    test(
      'Gerçek Kullanıcı Fişi 2 - A101 Bilgi Fişi (TORKDV Termal Baskı Hatası ile)',
      () {
        const ocrText = '''
Mgz Adı:Kızıltepe Merkez / Mgz Kodu:H064
A101 YENİ MAGAZACILIK A.Ş.
15 Temmuz Mh.
115. Sokak No:1
ÜSKÜDAR/9480423762

TARİH   : 05.05.2024
SAAT    : 19:26
FİŞ NO  : 0143

       BiLGi FiŞi

TÜR : E-ARŞİV FATURA
MÜŞTERİ TCKN : 11111111111

Belge No:17064020505402870143
ETTN NO:9bfaca3e-e766-460b-ad56-843fd5636bcf

GÜLŞAHASETON125            %20       *20,75
PALETTESAÇBOYASI           %20      *108,75
-------------------------------------------
TORKDV                               *21,58
TOPLAM                              *129,50
-------------------------------------------
KREDİ KARTI                         *129,50
Halkbank Peşin (1)
Provizyon No : 011930
Puan:0,00
HALK BANKASI
I:2512744 T:01568715  451454******1339
05.05.2024 19:21  B:624 S:16
Onay No:011930    Ref.No:
''';
        final parsed = ReceiptParser.parse(ocrText);

        expect(parsed.companyName, 'A101');
        expect(parsed.totalAmount, 129.50);
        expect(parsed.vatAmount, 21.58);
        expect(parsed.receiptNumber, '0143');
        expect(parsed.date, DateTime(2024, 5, 5, 19, 26));
        expect(parsed.paymentMethod, 'Kredi Kartı');
        expect(parsed.suggestedCategoryId, 'market');
        expect(parsed.items.length, 2);
        expect(parsed.items[0].name, contains('GÜLŞAHASETON125'));
        expect(parsed.items[0].price, 20.75);
        expect(parsed.items[1].name, contains('PALETTESAÇBOYASI'));
        expect(parsed.items[1].price, 108.75);
      },
    );

    test('Gerçek Kullanıcı Fatura 3 - AKALLAR GİYİM E-Faturası', () {
      const ocrText = '''
AKALLAR GİYİM

Tarih 21-01-2032
0123456789101 Fatura No

FATURA KESİLEN Harun Dürüst
+0 212 123 24 25
Atatürk Mah. Gazi Bulvarı No: 12
10100 Karesi/Balıkesir

ÜRÜN AÇIKLAMASI    ADET    FİYAT    TOPLAM

Kadın Montu         1     1000,00 TL  1000,00 TL
Yeni Sezon Bot      1     1500,00 TL  1500,00 TL
Kadın Aksesuar      2      250,00 TL   500,00 TL
Kadın Ayakkabı      3      150,00 TL   450,00 TL
Modern Çanta        1      150,00 TL   150,00 TL

------------------------------------------------
ARA TOPLAM                            3600,00 TL
VERGİ (%15)                            540,00 TL
GENEL TOPLAM                          4140,00 TL
------------------------------------------------

ÖDEME BİLGİSİ
Akallar Bank
Hesap Adı: Akallar Giyim Şirketi
Hesap No: 123 456 789 00
Ödeme Vadesi: 01 Ocak 2026
''';
      final parsed = ReceiptParser.parse(ocrText);

      expect(parsed.companyName, 'AKALLAR GİYİM');
      expect(parsed.totalAmount, 4140.00);
      expect(parsed.vatAmount, 540.00);
      expect(parsed.receiptNumber, '0123456789101');
      expect(parsed.date, DateTime(2032, 1, 21));
      expect(parsed.suggestedCategoryId, 'giyim');
      expect(parsed.items.length, 5);
      expect(parsed.items[0].name, 'Kadın Montu');
      expect(parsed.items[0].price, 1000.00);
      expect(parsed.items[1].name, 'Yeni Sezon Bot');
      expect(parsed.items[1].price, 1500.00);
      expect(parsed.items[2].name, 'Kadın Aksesuar');
      expect(parsed.items[2].price, 500.00);
      expect(parsed.items[3].name, 'Kadın Ayakkabı');
      expect(parsed.items[3].price, 450.00);
      expect(parsed.items[4].name, 'Modern Çanta');
      expect(parsed.items[4].price, 150.00);
    });
    test('Uzun elektrik faturası — Aksa Çoruh, ödenecek tutar ve saat', () {
      const ocrText = '''
FATURANIZ DIJITAL, KATKINIZ KALICI OLSUN!
AKSA ÇORUH ELEKTRİK PERAKENDE SATIŞ A.Ş.
Pelitli Mah. Rize Cad. Toki İş Yerleri C Blok
Fatura No: P/1672305
Fatura Dönemi: 2026/10
Fatura Tarihi: 20.10.2026 09:07:26
Belge No: CPS1026008413427
Tüketici/Teki No: 1658738
Ad / Soyad / Unvan: DURSUN ÇELİK
Adres: OLİMPİYAT BULVARI NO:3 PELİTLİ MH.
Ödenecek Tutar (₺) 741,00
Son Ödeme Tarihi 30.10.2026
Fatura Ort. Tüketim 7,150
Toplam Tüketim (kWh) 3596,028 3825,619 228,791
Enerji Tüketim Bedeli 220,731 2,018965 667,84
Elektr. ve Hvg. Tük. Ver. 10,0 673,49
KDV 741,20
Ödenecek Tutar 741,00
Bu fatura kapsamında ilgili dönemin
tüketim bedeli 1.522,00 TL olup 781,00
TL'lik devlet desteği sonrasında
ödenmesi gereken fatura tutarı 741,00
TL'dir.
      ''';
      final parsed = ReceiptParser.parse(ocrText);

      expect(parsed.totalAmount, 741.00);

      expect(parsed.totalAmount, 741.00);
      expect(parsed.companyName, 'Aksa Elektrik');
      expect(parsed.suggestedCategoryId, 'faturalar');
      expect(parsed.documentType, ReceiptDocumentType.invoice);
      expect(parsed.date, DateTime(2026, 10, 20, 9, 7, 26));
    });

    test('Burusuk BIM e-Arsiv fisi', () {
      const ocrText = '''
E-Arsiv Fatura
BIM BIRLESIK MAGAZALAR A.S.
PELITLI MAH. PELITLI AKAR SOK. NO:63BB
ORTAHISAR / TRABZON
Buyuk Mukellefler VDM 1750051846
FATURA NO:T102026146989999
23.10.2026 17:40 Sira No : 205
ETTN:7bef4a60-1e09-4557-b5f5-71853f3c7830
14355012310610070205
TCKN/VKN:11111111111-NIHAI TUKETICI
GAZLI ICECEK 2,5L COLA %10 *64.00
EKMEK SUSAMLI %1 *35.00
3 ad X 10,00
GOFRET CIKOLATALI 36G %1 *30.00
TOPLAM KDV *6.46
Odenecek KDV Dahil Tutar *129.00
Banka Kredi Karti (1) *129.00
IS BANKASI
I:683416515 T:S141V101 403998****2130
23.10.2026 17:40 B:1086 S:24
Onay No:558626 Ref.No:629617665361
KDV MATRAH KDV TUTAR KDV DAHIL
%1 84.36 *0.64 *65.00
%10 58.18 *5.82 *64.00
''';
      final parsed = ReceiptParser.parse(ocrText);

      expect(parsed.totalAmount, 129.00);
      expect(parsed.companyName, 'BİM');
      expect(parsed.totalAmount, 129.00);
      expect(parsed.suggestedCategoryId, 'market');
      expect(parsed.documentType, ReceiptDocumentType.eArchiveInvoice);
      expect(parsed.date, DateTime(2026, 10, 23, 17, 40));
      expect(parsed.paymentMethod, 'Kredi Kartı');
      expect(parsed.vatAmount, 6.46);
      expect(parsed.cardLast4, '2130');
    });
  });
}
