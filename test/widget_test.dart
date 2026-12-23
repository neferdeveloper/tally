import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:gelir_gider_takip/core/constants/company_presets.dart';
import 'package:gelir_gider_takip/core/utils/currency_formatter.dart';
import 'package:gelir_gider_takip/core/utils/date_helpers.dart';
import 'package:gelir_gider_takip/core/utils/logo_resolver.dart';
import 'package:gelir_gider_takip/data/models/subscription.dart';
import 'package:gelir_gider_takip/data/models/transaction.dart';
import 'package:gelir_gider_takip/features/scan/utils/receipt_parser.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await initializeDateFormatting('tr_TR', null);
    final tempDir = await Directory.systemTemp.createTemp('hive_widget_test');
    Hive.init(tempDir.path);
    if (!Hive.isAdapterRegistered(0)) Hive.registerAdapter(TransactionAdapter());
    if (!Hive.isAdapterRegistered(1)) Hive.registerAdapter(TransactionTypeAdapter());
    if (!Hive.isAdapterRegistered(2)) Hive.registerAdapter(SubscriptionAdapter());
  });

  group('CurrencyFormatter Tests', () {
    test('format and parse currency amounts correctly', () {
      final formatted = CurrencyFormatter.format(1250.50);
      expect(formatted.contains('1.250,50'), isTrue);

      final parsed = CurrencyFormatter.parse('1.250,50');
      expect(parsed, 1250.50);

      final parsedWithSymbol = CurrencyFormatter.parse('₺ 450,25');
      expect(parsedWithSymbol, 450.25);

      final parsedWithDot = CurrencyFormatter.parse('149.99');
      expect(parsedWithDot, 149.99);

      final parsedDotWithSymbol = CurrencyFormatter.parse('₺ 59.90');
      expect(parsedDotWithSymbol, 59.90);

      final withoutSymbol = CurrencyFormatter.formatWithoutSymbol(149.99);
      expect(CurrencyFormatter.parse(withoutSymbol), 149.99);

      expect(CurrencyFormatter.appendDigit('0', '1'), '1');
      expect(CurrencyFormatter.appendDigit('100', '0'), '1.000');
      expect(CurrencyFormatter.appendDigit('1.000', ','), '1.000,');
      expect(CurrencyFormatter.appendDigit('1.000,', '5'), '1.000,5');
      expect(CurrencyFormatter.appendDigit('1.000,50', '9'), '1.000,50');
      expect(CurrencyFormatter.backspace('1.000'), '100');
      expect(CurrencyFormatter.backspace('1'), '0');
      expect(CurrencyFormatter.formatTyping('25000'), '25.000');
      expect(CurrencyFormatter.formatTyping('25000,5'), '25.000,5');
      expect(CurrencyFormatter.parse('1.000'), 1000);
      expect(CurrencyFormatter.parse('25.000,50'), 25000.50);
    });
  });

  group('LogoResolver Tests', () {
    test('normalizes Turkish company names correctly', () {
      expect(LogoResolver.normalize('Şok'), 'sok');
      expect(LogoResolver.normalize('İş Bankası'), 'is_bankasi');
      expect(LogoResolver.normalize('Migros Jet'), 'migros_jet');
    });

    test('generates initials for company avatars without gradient', () {
      expect(LogoResolver.getInitials('Migros'), 'MI');
      expect(LogoResolver.getInitials('İş Bankası'), 'İB');
    });

    test('no third-party brand logo is bundled', () {
      expect(LogoResolver.getLocalAssetLogo('Migros'), isNull);
      expect(LogoResolver.getLocalAssetLogo('Garanti BBVA'), isNull);
      expect(LogoResolver.getLocalAssetLogo('Netflix'), isNull);
    });
  });

  group('ReceiptParser OCR Tests', () {
    test('parses Turkish receipt total amount and date', () {
      const ocrText = '''
MİGROS TİC. A.Ş.
KADIKÖY ŞUBESİ
TARİH: 14.03.2026 SAAT: 15:45
FİŞ NO: 0042
-----------------------------
SÜT 1L                  45,50
EKMEK                   15,00
ZEYTİN                 120,00
-----------------------------
TOPKDV                  36,10
TOPLAM                 180,50
TEŞEKKÜR EDERİZ
''';

      final result = ReceiptParser.parse(ocrText);
      expect(result.totalAmount, 180.50);
    expect(result.date, DateTime(2026, 3, 14, 15, 45));
      expect(result.companyName?.toLowerCase(), contains('migros'));
    });
  });

  group('DateHelpers Tests', () {
    test('generates correct period titles', () {
      final date = DateTime(2026, 3, 14);
      final title = DateHelpers.getPeriodTitle(PeriodType.monthly, date);
      expect(title.toLowerCase(), contains('mart'));
    });
  });

  group('CompanyPresets Tests', () {
    test('searches and finds ŞOK with Turkish and English characters', () {
      final sokSearch1 = CompanyPresets.search('şok');
      expect(sokSearch1, isNotEmpty);
      expect(sokSearch1.any((p) => p.name == 'ŞOK Market'), isTrue);

      final sokSearch2 = CompanyPresets.search('sok');
      expect(sokSearch2, isNotEmpty);
      expect(sokSearch2.any((p) => p.name == 'ŞOK Market'), isTrue);
    });

    test('returns popular companies', () {
      final popular = CompanyPresets.popular;
      expect(popular, isNotEmpty);
      expect(popular.any((p) => p.name == 'ŞOK Market'), isTrue);
    });
  });
}
