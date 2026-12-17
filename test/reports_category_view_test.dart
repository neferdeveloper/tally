import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:hive/hive.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:gelir_gider_takip/app/routes/app_routes.dart';
import 'package:gelir_gider_takip/app/theme/app_theme.dart';
import 'package:gelir_gider_takip/data/models/transaction.dart';
import 'package:gelir_gider_takip/data/repositories/transaction_repository.dart';
import 'package:gelir_gider_takip/features/reports/controllers/reports_controller.dart';
import 'package:gelir_gider_takip/features/reports/views/reports_view.dart';
import 'package:gelir_gider_takip/features/reports/widgets/category_pie_chart.dart';
import 'package:gelir_gider_takip/features/settings/controllers/settings_controller.dart';
import 'package:gelir_gider_takip/widgets/transaction_card/transaction_card.dart';

class _Settings extends SettingsController {
  @override
  // No settings I/O is needed for this UI fixture.
  // ignore: must_call_super
  void onInit() {}
}

void main() {
  late Directory directory;
  late TransactionRepository repository;
  late ReportsController controller;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await initializeDateFormatting('tr_TR');
  });

  setUp(() async {
    Get.testMode = true;
    directory = await Directory.systemTemp.createTemp('reports_category_');
    Hive.init(directory.path);
    if (!Hive.isAdapterRegistered(0)) {
      Hive.registerAdapter(TransactionAdapter());
    }
    if (!Hive.isAdapterRegistered(1)) {
      Hive.registerAdapter(TransactionTypeAdapter());
    }
    repository = TransactionRepository();
    await repository.init();
    Get.put<TransactionRepository>(repository);
    Get.put<SettingsController>(_Settings());
  });

  tearDown(() async {
    Get.reset();
    await Hive.close();
    await directory.delete(recursive: true);
  });

  Future<void> seed(int count) async {
    final date = DateTime.now();
    await repository.box.putAll({
      for (var i = 0; i < count; i++)
        'market-$i': Transaction(
          id: 'market-$i',
          title: 'Market alışverişi $i',
          amount: 100,
          categoryId: 'market',
          date: DateTime(date.year, date.month, 1, 12, 0, i),
          type: TransactionType.expense,
        ),
      'food': Transaction(
        id: 'food',
        title: 'Yemek işlemi',
        amount: 50,
        categoryId: 'yemek',
        date: date,
        type: TransactionType.expense,
      ),
    });
    controller = Get.put(ReportsController());
  }

  Future<void> openReports(WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      GetMaterialApp(
        theme: AppTheme.darkTheme,
        home: const ReportsView(),
        getPages: [
          GetPage(
            name: AppRoutes.transactionDetail,
            page: () => Scaffold(
              body: Text('Detay: ${(Get.arguments as Transaction).title}'),
            ),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> selectMarket(WidgetTester tester) async {
    final pageScroll = find
        .descendant(
          of: find.byType(ReportsView),
          matching: find.byType(Scrollable),
        )
        .first;
    final category = find.byKey(const ValueKey('report-category-market'));
    await tester.scrollUntilVisible(category, 450, scrollable: pageScroll);
    await tester.pumpAndSettle();
    await tester.tap(category);
    await tester.pumpAndSettle();
  }

  testWidgets('Market açıldığında işlemler görünür ve detayına girilir', (
    tester,
  ) async {
    await tester.runAsync(() => seed(5));
    await openReports(tester);
    // Offscreen charts are not mounted until the page reaches them.
    expect(find.byType(CategoryPieChart), findsNothing);
    await selectMarket(tester);
    expect(find.text('Market Harcamaları').hitTestable(), findsOneWidget);
    final card = find.byType(TransactionCard).first;
    expect(card.hitTestable(), findsOneWidget);
    expect(controller.selectedCategoryTransactions, hasLength(5));
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('category-transactions-market')),
        matching: find.text('Yemek işlemi'),
      ),
      findsNothing,
    );
    expect(tester.takeException(), isNull);
    await tester.tap(card);
    await tester.pumpAndSettle();
    expect(find.textContaining('Detay: Market alışverişi'), findsOneWidget);
  });

  testWidgets(
    '1000 Market kaydı bir kerede oluşturulmaz, liste sonuna gidilir',
    (tester) async {
      await tester.runAsync(() => seed(1000));
      await openReports(tester);
      await selectMarket(tester);
      expect(controller.selectedCategoryTransactions, hasLength(1000));
      expect(find.byType(TransactionCard).evaluate().length, lessThan(20));
      final inner = tester.widget<ListView>(
        find.byKey(const ValueKey('category-transactions-market')),
      );
      inner.controller!.jumpTo(inner.controller!.position.maxScrollExtent);
      await tester.pumpAndSettle();
      expect(find.byType(TransactionCard).evaluate().length, lessThan(20));
      expect(
        find.byKey(const ValueKey('market-0')).hitTestable(),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('kategori tekrar seçilince kapanır', (tester) async {
    await tester.runAsync(() => seed(5));
    await openReports(tester);
    await selectMarket(tester);
    final category = find.byKey(const ValueKey('report-category-market'));
    await tester.ensureVisible(category);
    await tester.pumpAndSettle();
    await tester.tap(category);
    await tester.pumpAndSettle();
    expect(find.text('Market Harcamaları'), findsNothing);
    expect(controller.selectedCategoryId.value, isNull);
  });
}
