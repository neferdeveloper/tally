import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gelir_gider_takip/app/routes/app_pages.dart';
import 'package:gelir_gider_takip/app/routes/app_routes.dart';
import 'package:gelir_gider_takip/core/utils/currency_formatter.dart';
import 'package:gelir_gider_takip/data/models/transaction.dart';
import 'package:gelir_gider_takip/features/scan/utils/document_edge_detector.dart';
import 'package:gelir_gider_takip/features/scan/utils/receipt_identity.dart';
import 'package:gelir_gider_takip/features/scan/utils/receipt_parser.dart';
import 'package:gelir_gider_takip/features/scan/views/scan_view.dart';
import 'package:gelir_gider_takip/features/scan/widgets/dynamic_document_overlay.dart';
import 'package:gelir_gider_takip/features/scan/widgets/scanner_animation_overlay.dart';
import 'package:get/get.dart';
import 'package:gelir_gider_takip/features/scan/widgets/receipt_confirmation_sheet.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:hive/hive.dart';

/// 1x1 piksellik geçerli PNG — `Image.file` gerçek dosya bekler.
const List<int> _onePixelPng = <int>[
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D, //
  0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01, //
  0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4, 0x89, 0x00, 0x00, 0x00, //
  0x0A, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00, //
  0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00, 0x00, 0x00, 0x00, 0x49, //
  0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82, //
];

void main() {
  late Directory tempDir;
  late File imageFile;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await initializeDateFormatting('tr_TR', null);
  });

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('receipt_sheet_test');
    Hive.init(tempDir.path);
    await Hive.openBox('app_settings_box');
    imageFile = File('${tempDir.path}/receipt.png');
    await imageFile.writeAsBytes(_onePixelPng);
  });

  tearDown(() async {
    await Hive.close();
    if (await tempDir.exists()) await tempDir.delete(recursive: true);
  });

  /// Onay sayfasını telefon boyutunda bir yüzeyde açar.
  Future<void> pumpSheet(
    WidgetTester tester,
    ParsedReceipt receipt, {
    Future<String?> Function(ReceiptConfirmationResult)? onSave,
    DuplicateReceipt? duplicate,
    ReceiptDuplicateFinder? duplicates,
    double width = 430,
  }) async {
    tester.view.physicalSize = Size(width * 2, 1864);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(useMaterial3: true),
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: const [Locale('tr', 'TR'), Locale('en', 'US')],
        home: Scaffold(
          body: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () => ReceiptConfirmationSheet.show(
                context,
                receipt: receipt,
                imageFile: imageFile,
                onSave: onSave,
                duplicate: duplicate,
                duplicates: duplicates,
              ),
              child: const Text('aç'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('aç'));
    await tester.pumpAndSettle();
  }

  /// Kaydırılabilir liste içindeki bir hedefi görünür yapıp dokunur.
  Future<void> tapVisible(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  test(
    'Çelişen ikinci okumada daha net tutar işaretlenir ama onaysız kalmaz',
    () {
      const first = ParsedReceipt(
        rawText: 'TEST A',
        totalAmount: 18.70,
        parseConfidence: 0.3,
      );
      const second = ParsedReceipt(
        rawText: 'TEST B',
        totalAmount: 78.70,
        parseConfidence: 0.9,
      );
      final checked = ScanView.reconcileReads(first, second);
      expect(checked.totalAmount, 78.70);
      expect(checked.parseConfidence, lessThan(0.45));
      expect(checked.warnings.single, contains('İki farklı tutar'));
      expect(ScanView.reconcileReads(second, first).totalAmount, 78.70);
    },
  );
  test('Boş okumada ikinci sonuç açılır, tutarsız aday doğru sonucu ezmez', () {
    const first = ParsedReceipt(rawText: '', parseConfidence: 0);
    const second = ParsedReceipt(
      rawText: 'TEST',
      totalAmount: 18.70,
      parseConfidence: 0.7,
    );
    expect(ScanView.reconcileReads(first, second), same(second));
    expect(ScanView.reconcileReads(second, first), same(second));
  });

  testWidgets(
    'Uygulamanın tarama girişinde kamera yoksa galeri ve PDF kullanılabilir',
    (tester) async {
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/camera'),
        (call) async => call.method == 'availableCameras' ? <Object>[] : null,
      );
      Get.testMode = true;
      addTearDown(Get.reset);
      final scanner = AppPages.routes.firstWhere(
        (p) => p.name == AppRoutes.scanReceipt,
      );
      await tester.pumpWidget(
        GetMaterialApp(
          getPages: [scanner],
          home: Scaffold(
            body: TextButton(
              onPressed: () => Get.toNamed(AppRoutes.scanReceipt),
              child: const Text('Tara'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Tara'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.pump();
      expect(find.text('Kameraya erişilemiyor'), findsOneWidget);
      expect(find.text('Galeriden seç'), findsOneWidget);
      expect(find.text('PDF yükle'), findsOneWidget);
      Get.back();
      await tester.pumpAndSettle();
      expect(find.text('Tara'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Dar ekranda tarama aşaması ve uzun QR durumu taşmadan görünür', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: ScannerAnimationOverlay(
            isScanning: true,
            scanningText: 'QR bağlantısındaki fatura okunuyor...',
            stage: ScanStage.read,
            child: SizedBox.expand(),
          ),
        ),
      ),
    );
    expect(find.text('2 / 3'), findsOneWidget);
    expect(find.text('QR bağlantısındaki fatura okunuyor...'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Çerçeve, elle çekimde otomatik fotoğraf sözü vermez', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: DynamicDocumentOverlay(
            detectedDocument: DetectedDocument(
              corners: [
                Offset(0, 0),
                Offset(180, 0),
                Offset(180, 300),
                Offset(0, 300),
              ],
              isStable: true,
              confidence: 1,
            ),
            fallbackFrame: Rect.zero,
            isProcessing: false,
            autoCaptureEnabled: false,
          ),
        ),
      ),
    );
    expect(find.text('Hazır · Çekmek için dokun'), findsOneWidget);
    expect(find.textContaining('Otomatik çekim'), findsNothing);
  });

  group('ReceiptConfirmationSheet', () {
    testWidgets(
      'Tutar alanında metin değişikliği tek hafif titreşim gönderir',
      (tester) async {
        await pumpSheet(
          tester,
          const ParsedReceipt(rawText: '', companyName: 'Market'),
        );
        final messenger = tester.binding.defaultBinaryMessenger;
        final pulses = <Object?>[];
        messenger.setMockMethodCallHandler(SystemChannels.platform, (
          call,
        ) async {
          if (call.method == 'HapticFeedback.vibrate') {
            pulses.add(call.arguments);
          }
          return null;
        });
        addTearDown(
          () =>
              messenger.setMockMethodCallHandler(SystemChannels.platform, null),
        );
        await tester.enterText(find.byType(TextField).at(1), '2');
        await tester.pumpAndSettle();
        expect(pulses, ['HapticFeedbackType.lightImpact']);
      },
    );

    testWidgets('Tutar seçimi ve elle düzeltme mükerrer uyarısını yeniler', (
      tester,
    ) async {
      final day = DateTime(2026, 12, 1);
      final duplicates = ReceiptDuplicateFinder([
        Transaction(
          id: 'old',
          amount: 87,
          title: 'Örnek',
          companyName: 'ÖRNEK',
          date: day,
          categoryId: 'market',
          type: TransactionType.expense,
        ),
      ], null);
      ReceiptConfirmationResult? saved;
      await pumpSheet(
        tester,
        ScanView.reconcileReads(
          ParsedReceipt(
            rawText: 'A',
            totalAmount: 37,
            date: day,
            companyName: 'Örnek',
          ),
          const ParsedReceipt(rawText: 'B', totalAmount: 87),
        ),
        width: 320,
        duplicates: duplicates,
        onSave: (result) async {
          saved = result;
          return null;
        },
      );
      expect(find.text('Benzer bir harcama bulundu'), findsNothing);
      await tester.tap(find.text('İkinci okuma'));
      await tester.pumpAndSettle();
      expect(find.text('Benzer bir harcama bulundu'), findsOneWidget);
      await tester.tap(find.text('Onayla ve kaydet'));
      await tester.pumpAndSettle();
      expect(find.text('Aynı fiş olabilir'), findsOneWidget);
      await tester.tap(find.text('Geri dön'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).at(1), '89,50');
      await tester.pumpAndSettle();
      expect(find.text('Benzer bir harcama bulundu'), findsNothing);
      await tester.tap(find.text('Onayla ve kaydet'));
      await tester.pumpAndSettle();
      expect(saved?.amount, 89.50);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Önizlemedeki eksik alanlar girişe odaklanır', (tester) async {
      await pumpSheet(tester, const ParsedReceipt(rawText: ''), width: 320);
      await tester.tap(find.text('Firma ekle'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<TextField>(find.byType(TextField).first)
            .focusNode!
            .hasFocus,
        isTrue,
      );
      await tester.ensureVisible(find.text('Tutar ekle'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tutar ekle'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<TextField>(find.byType(TextField).at(1))
            .focusNode!
            .hasFocus,
        isTrue,
      );
    });

    testWidgets(
      'Zayıf tutar doğru değilse işletme ve tutar elle düzeltilebilir',
      (tester) async {
        ReceiptConfirmationResult? stored;
        await pumpSheet(
          tester,
          const ParsedReceipt(
            documentType: ReceiptDocumentType.eInvoice,
            rawText: 'ÖRNEK',
            companyName: 'Deneme',
            totalAmount: 251.20,
            parseConfidence: 0.3,
          ),
          width: 320,
          onSave: (result) async {
            stored = result;
            return null;
          },
        );
        expect(find.text('Faturayı doğrula'), findsOneWidget);
        await tester.tap(find.text('Onayla ve kaydet'));
        await tester.pumpAndSettle();
        expect(find.text('Toplam tutar doğru mu?'), findsOneWidget);
        await tester.tap(find.text('Geri dön'));
        await tester.pumpAndSettle();
        expect(stored, isNull);
        await tester.enterText(find.byType(TextField).first, 'Kırtasiye');
        await tester.enterText(find.byType(TextField).at(1), '1250,35');
        await tester.pumpAndSettle();
        expect(find.text(CurrencyFormatter.format(1250.35)), findsOneWidget);
        expect(find.text('Düzenlendi'), findsNWidgets(2));
        await tester.tap(find.text('Onayla ve kaydet'));
        await tester.pumpAndSettle();
        expect(stored?.amount, 1250.35);
        expect(stored?.title, 'Kırtasiye Fişi');
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('Mükerrer fiş ikinci onay olmadan kaydedilmez', (tester) async {
      var saves = 0;
      await pumpSheet(
        tester,
        const ParsedReceipt(
          rawText: 'TEST',
          companyName: 'Market',
          totalAmount: 30,
          parseConfidence: 0.9,
        ),
        duplicate: DuplicateReceipt(
          transaction: Transaction(
            id: 'test',
            amount: 30,
            date: DateTime(2026, 1, 1),
            categoryId: 'market',
            title: 'Market',
            type: TransactionType.expense,
          ),
          reason: 'content',
        ),
        onSave: (result) async {
          saves++;
          return null;
        },
      );
      await tester.tap(find.text('Onayla ve kaydet'));
      await tester.pumpAndSettle();
      expect(find.text('Aynı fiş olabilir'), findsOneWidget);
      expect(saves, 0);
      await tester.tap(find.text('Ayrı olarak kaydet'));
      await tester.pumpAndSettle();
      expect(saves, 1);
    });

    testWidgets('Kayıt sürerken ikinci dokunuş engellenir, hata formu silmez', (
      tester,
    ) async {
      var saves = 0;
      final gate = Completer<String?>();
      await pumpSheet(
        tester,
        const ParsedReceipt(
          rawText: 'TEST',
          companyName: 'Örnek',
          totalAmount: 45.5,
        ),
        onSave: (result) async {
          saves++;
          if (saves == 1) return await gate.future;
          return null;
        },
      );
      await tester.tap(find.text('Onayla ve kaydet'));
      await tester.pump();
      expect(find.text('Kaydediliyor…'), findsOneWidget);
      await tester.tap(find.text('Kaydediliyor…'), warnIfMissed: false);
      await tester.binding.handlePopRoute();
      await tester.pump();
      expect(saves, 1);
      gate.complete('Görsel saklanamadı.');
      await tester.pumpAndSettle();
      expect(find.text('Görsel saklanamadı.'), findsOneWidget);
      expect(find.widgetWithText(TextField, 'Örnek'), findsOneWidget);
      await tester.tap(find.text('Tekrar kaydet'));
      await tester.pumpAndSettle();
      expect(saves, 2);
      expect(find.text('Fişi doğrula'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Okunamayan fişte yeniden tara kayıt oluşturmadan döner', (
      tester,
    ) async {
      var saved = false;
      await pumpSheet(
        tester,
        const ParsedReceipt(rawText: '', parseConfidence: 0),
        onSave: (result) async {
          saved = true;
          return null;
        },
      );
      expect(find.text('Tutar ekle'), findsOneWidget);
      await tester.tap(find.text('Yeniden tara'));
      await tester.pumpAndSettle();
      expect(saved, isFalse);
      expect(find.text('aç'), findsOneWidget);
    });

    testWidgets('Uzun resmî unvan dar ekranda taşmadan korunur', (
      tester,
    ) async {
      const receipt = ParsedReceipt(
        rawText: 'TEST',
        companyName: 'BİM',
        totalAmount: 60,
        legalCompanyName:
            'BİM BİRLEŞİK MAĞAZALAR PERAKENDE GIDA VE TÜKETİM ÜRÜNLERİ TİCARET ANONİM ŞİRKETİ',
      );
      await pumpSheet(tester, receipt);
      expect(find.widgetWithText(TextField, 'BİM'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
    testWidgets(
      'VIP GSM fişi doğru mağaza adıyla açılır, ŞOK olarak işaretlemez',
      (tester) async {
        final receipt = ReceiptParser.parse('''
VIP GSM İLETİŞİM
ATATÜRK CAD. 5. SOK. NO:12/A
MERKEZ / ÇANAKKALE
TARİH: 12.03.2026  SAAT: 15:20
FİŞ NO: 0042
KONTÖR 250 TL  250,00
SİLİKON KILIF  150,00
TOPLAM  400,00
KREDİ KARTI  400,00
''');

        await pumpSheet(tester, receipt);

        // Mağaza alanı VIP GSM ile dolu olmalı; ŞOK seçilmiş olmamalı.
        expect(
          find.widgetWithText(TextField, 'VIP GSM İLETİŞİM'),
          findsOneWidget,
        );
        expect(find.widgetWithText(TextField, 'ŞOK Market'), findsNothing);
        expect(find.text('Fişi doğrula'), findsOneWidget);
        expect(find.text('Düşük güven'), findsOneWidget);
        expect(
          find.textContaining('Marka veritabanında eşleşme yok'),
          findsOneWidget,
        );
      },
    );

    testWidgets('Yüksek güvenli marka tespitinde rozet ve kanıt gösterilir', (
      tester,
    ) async {
      final receipt = ReceiptParser.parse('''
ŞOK MARKETLER TİCARET A.Ş.
ŞUBE: 1452
TARİH: 09.09.2026
SÜT 1L  24,50
TOPLAM  24,50
NAKİT  24,50
''');

      await pumpSheet(tester, receipt);

      expect(find.widgetWithText(TextField, 'ŞOK Market'), findsOneWidget);
      expect(find.text('Yüksek güven'), findsOneWidget);
      expect(find.textContaining('Fişte okunan kanıt'), findsOneWidget);
      expect(find.textContaining('Şube: 1452'), findsOneWidget);
      expect(find.textContaining('Yazar Kasa Fişi'), findsOneWidget);
    });

    testWidgets('Onayla ve kaydet sayfayı kapatır', (tester) async {
      final receipt = ReceiptParser.parse('''
ŞOK MARKETLER TİCARET A.Ş.
TARİH: 09.09.2026
SÜT 1L  24,50
TOPLAM  24,50
NAKİT  24,50
''');

      await pumpSheet(tester, receipt);

      final button = find.widgetWithText(FilledButton, 'Onayla ve kaydet');
      expect(tester.widget<FilledButton>(button).enabled, isTrue);

      await tester.tap(button);
      await tester.pumpAndSettle();

      expect(find.text('Fişi doğrula'), findsNothing);
      expect(find.text('aç'), findsOneWidget);
    });

    testWidgets(
      'Tutar boşaltıldığında birincil eylem devre dışı kalır ve hata duyurulur',
      (tester) async {
        final receipt = ReceiptParser.parse('''
ŞOK MARKETLER TİCARET A.Ş.
TOPLAM  24,50
''');

        await pumpSheet(tester, receipt);

        // Alan sırası: mağaza adı, toplam tutar, açıklama.
        final amountField = find.byType(TextField).at(1);
        await tester.ensureVisible(amountField);
        await tester.pumpAndSettle();
        await tester.enterText(amountField, '');
        await tester.pumpAndSettle();

        expect(find.text('Tutar girin.'), findsWidgets);

        final button = tester.widget<FilledButton>(
          find.widgetWithText(FilledButton, 'Onayla ve kaydet'),
        );
        expect(button.enabled, isFalse);
      },
    );

    testWidgets('Alternatif marka çipi mağaza adını ve kategoriyi değiştirir', (
      tester,
    ) async {
      const receipt = ParsedReceipt(
        rawText: 'TEST',
        companyName: 'YANLIŞ MARKA',
        totalAmount: 100,
        merchantConfidence: 0.35,
        merchantAlternatives: ['BİM', 'A101'],
      );

      await pumpSheet(tester, receipt);

      expect(find.text('Başka bir marka mı?'), findsOneWidget);

      await tapVisible(tester, find.text('A101').last);

      expect(find.widgetWithText(TextField, 'A101 Fişi'), findsOneWidget);
      expect(find.widgetWithText(TextField, 'YANLIŞ MARKA'), findsNothing);
    });

    testWidgets('Okunan kalemler listelenir ve tümü gösterilebilir', (
      tester,
    ) async {
      const receipt = ParsedReceipt(
        rawText: 'TEST',
        companyName: 'MARKET',
        totalAmount: 60,
        merchantConfidence: 0.9,
        items: [
          ReceiptItem(name: 'SÜT', price: 20),
          ReceiptItem(name: 'EKMEK', price: 10),
          ReceiptItem(name: 'PEYNİR', price: 15),
          ReceiptItem(name: 'ZEYTİN', price: 5),
          ReceiptItem(name: 'ÇAY', price: 10),
        ],
      );

      await pumpSheet(tester, receipt);

      expect(find.text('OKUNAN KALEMLER (5)'), findsOneWidget);
      expect(find.text('ÇAY'), findsNothing);

      await tapVisible(tester, find.text('Tümünü göster'));

      expect(find.text('ÇAY'), findsOneWidget);
      expect(find.text('Daha az göster'), findsOneWidget);
    });

    testWidgets('Uyarılar ikon ve metinle birlikte duyurulur', (tester) async {
      const receipt = ParsedReceipt(
        rawText: 'TEST',
        companyName: 'MARKET',
        totalAmount: 60,
        warnings: ['Fiş tarihi okunamadı, bugünün tarihi kullanıldı.'],
      );

      await pumpSheet(tester, receipt);

      expect(
        find.text('Fiş tarihi okunamadı, bugünün tarihi kullanıldı.'),
        findsOneWidget,
      );
      expect(find.bySemanticsLabel(RegExp('Dikkat:')), findsOneWidget);
    });

    testWidgets('Ham fiş metni açılıp kapanabilir', (tester) async {
      const receipt = ParsedReceipt(
        rawText: 'TEST',
        companyName: 'MARKET',
        totalAmount: 60,
        merchantConfidence: 0.9,
        sanitizedText: 'TOPLAM 60,00',
      );

      await pumpSheet(tester, receipt);

      expect(find.text('TOPLAM 60,00'), findsNothing);

      await tapVisible(tester, find.text('Ham fiş metnini gör'));
      expect(find.text('TOPLAM 60,00'), findsOneWidget);

      await tapVisible(tester, find.text('Ham metni gizle'));
      expect(find.text('TOPLAM 60,00'), findsNothing);
    });

    testWidgets(
      'Kategori bölümü seçili kategoriyi gösterir ve değiştirilebilir',
      (tester) async {
        const receipt = ParsedReceipt(
          rawText: 'TEST',
          companyName: 'MARKET',
          totalAmount: 60,
          merchantConfidence: 0.9,
          suggestedCategoryId: 'market',
        );

        await pumpSheet(tester, receipt);

        expect(find.text('KATEGORİ'), findsOneWidget);

        await tapVisible(tester, find.text('Ulaşım').last);

        // Seçim başlığı ve kategori çipi güncellenmiş olmalı.
        expect(find.text('Ulaşım'), findsWidgets);
      },
    );

    testWidgets('İkon butonları 44pt dokunma hedefini karşılar', (
      tester,
    ) async {
      final receipt = ReceiptParser.parse('''
ŞOK MARKETLER TİCARET A.Ş.
TOPLAM  24,50
''');

      await pumpSheet(tester, receipt);

      final iconButtons = tester.widgetList<IconButton>(
        find.byType(IconButton),
      );
      expect(iconButtons, isNotEmpty);
      for (final button in iconButtons) {
        final size = tester.getSize(find.byWidget(button));
        expect(size.height, greaterThanOrEqualTo(44));
        expect(size.width, greaterThanOrEqualTo(44));
      }
    });
  });
}
