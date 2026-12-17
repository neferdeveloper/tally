import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:hive/hive.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'package:gelir_gider_takip/app/routes/app_routes.dart';
import 'package:gelir_gider_takip/app/theme/app_theme.dart';
import 'package:gelir_gider_takip/core/utils/currency_formatter.dart';
import 'package:gelir_gider_takip/core/utils/date_helpers.dart';
import 'package:gelir_gider_takip/data/models/transaction.dart';
import 'package:gelir_gider_takip/data/repositories/transaction_repository.dart';
import 'package:gelir_gider_takip/features/dashboard/controllers/dashboard_controller.dart';
import 'package:gelir_gider_takip/features/dashboard/views/dashboard_view.dart';
import 'package:gelir_gider_takip/features/dashboard/widgets/hero_glass_card.dart';
import 'package:gelir_gider_takip/features/settings/controllers/settings_controller.dart';

class _Settings extends SettingsController {
  @override
  // This fixture does not open persistent settings.
  // ignore: must_call_super
  void onInit() {}
}

class _Repository extends TransactionRepository {
  final entries = <Transaction>[];

  @override
  Stream<BoxEvent> watch() => const Stream.empty();

  @override
  List<Transaction> getByDateRange(DateTime start, DateTime end) => entries
      .where((t) => !t.date.isBefore(start) && !t.date.isAfter(end))
      .toList();
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await initializeDateFormatting('tr_TR');
  });
  late _Repository repo;
  setUp(() {
    Get.testMode = true;
    repo = _Repository();
    Get.put<TransactionRepository>(repo);
    Get.put<SettingsController>(_Settings());
  });
  tearDown(() => Get.reset());

  Future<void> render(
    WidgetTester tester, {
    double width = 390,
    double scale = 1,
    bool dark = false,
    bool reducedMotion = true,
  }) async {
    tester.view.physicalSize = Size(width, 820);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      GetMaterialApp(
        theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(scale),
            disableAnimations: reducedMotion,
          ),
          child: child!,
        ),
        home: const DashboardView(),
        getPages: [
          for (final route in [AppRoutes.scanReceipt, AppRoutes.addTransaction])
            GetPage(
              name: route,
              page: () => Scaffold(body: Text(route)),
            ),
        ],
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'Özet has direct scanner and manual routes and reloads on return',
    (tester) async {
      await render(tester);
      expect(find.text('Fatura tara').hitTestable(), findsOneWidget);
      expect(find.text('İşlem ekle').hitTestable(), findsOneWidget);
      await tester.tap(find.text('Fatura tara'));
      await tester.pumpAndSettle();
      expect(find.text(AppRoutes.scanReceipt), findsOneWidget);
      repo.entries.add(
        Transaction(
          id: 'demo',
          title: 'Deneme',
          amount: 250,
          type: TransactionType.expense,
          categoryId: 'market',
          date: DateTime.now(),
        ),
      );
      Get.back();
      await tester.pumpAndSettle();
      expect(Get.find<DashboardController>().balance.value, -250);
      expect(find.text('Bu dönemde gelir kaydı yok.'), findsOneWidget);
      await tester.tap(find.text('İşlem ekle'));
      await tester.pumpAndSettle();
      expect(find.text(AppRoutes.addTransaction), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Daily share uses the selected period and start of week', (
    tester,
  ) async {
    repo.entries.add(
      Transaction(
        id: 'demo',
        title: 'Deneme',
        amount: 4200,
        type: TransactionType.income,
        categoryId: 'maas',
        date: DateTime.now(),
      ),
    );
    await render(tester);
    final controller = Get.find<DashboardController>();
    final today = DateTime.now();
    for (final mondayFirst in [false, true]) {
      Get.find<SettingsController>().isMondayFirst.value = mondayFirst;
      await tester.tap(find.text('Hafta'));
      await tester.pumpAndSettle();
      final lastDay = DateHelpers.getPeriodRange(
        PeriodType.weekly,
        today,
        mondayFirst: mondayFirst,
      ).$2;
      final days = DateHelpers.calendarDaysInclusive(today, lastDay);
      expect(controller.daysRemaining.value, days);
      if (days > 1) {
        expect(
          find.text(
            'Kalan $days gün için günlük pay: ${CurrencyFormatter.format(4200 / days)}',
          ),
          findsOneWidget,
        );
      }
      await tester.tap(find.text('Gün'));
      await tester.pumpAndSettle();
      expect(controller.daysRemaining.value, 1);
      expect(find.textContaining('günlük pay'), findsNothing);
    }
  });

  testWidgets(
    'Dark dashboard handles larger type, narrow screens and long names',
    (tester) async {
      Get.find<SettingsController>().userName.value = 'Adı çok uzun olan kişi';
      await render(tester, width: 320, scale: 1.7, dark: true);
      expect(tester.takeException(), isNull);
      await tester.scrollUntilVisible(
        find.text('İşlem ekle'),
        180,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.text('İşlem ekle').hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Animated greeting and avatar follow the saved name', (
    tester,
  ) async {
    await render(tester, reducedMotion: false);
    Get.find<SettingsController>().userName.value = 'ipek';
    await tester.pumpAndSettle();
    expect(find.text('İ'), findsOneWidget);
    expect(find.textContaining('ipek!', findRichText: true), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Tiny rounding errors do not show a false deficit', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HeroGlassCard(
            periodTitle: 'Bugün',
            balance: .3 - (.1 + .2),
            income: .3,
            expense: .1 + .2,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('aştı'), findsNothing);
    expect(find.text(CurrencyFormatter.format(0)), findsOneWidget);
  });
}
