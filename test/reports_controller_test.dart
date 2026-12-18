import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:hive/hive.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:gelir_gider_takip/core/utils/date_helpers.dart';
import 'package:gelir_gider_takip/data/models/transaction.dart';
import 'package:gelir_gider_takip/data/repositories/transaction_repository.dart';
import 'package:gelir_gider_takip/features/reports/controllers/reports_controller.dart';
import 'package:gelir_gider_takip/features/settings/controllers/settings_controller.dart';

class _Settings extends SettingsController {
  // Bu test yalnızca hafta tercihini kullanır; ayar I/O'sunu başlatmaz.
  @override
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
    directory = await Directory.systemTemp.createTemp('gelir_reports_');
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
    controller = ReportsController();
  });
  tearDown(() async {
    Get.reset();
    await Hive.close();
    await directory.delete(recursive: true);
  });
  Future<void> add(
    String id,
    DateTime date,
    double amount, {
    bool income = false,
  }) => repository.add(
    Transaction(
      id: id,
      amount: amount,
      title: id,
      categoryId: 'market',
      date: date,
      type: income ? TransactionType.income : TransactionType.expense,
    ),
  );

  test(
    'aylık grafik ve trend ay sonu ile haftanın son saatlerini içerir',
    () async {
      await add('seventh', DateTime(2026, 10, 7, 23, 59), 70);
      await add('month-end', DateTime(2026, 10, 31, 23, 59, 59, 999, 999), 240);
      await add('income', DateTime(2026, 10, 29, 12), 500, income: true);
      await add('next-month', DateTime(2026, 11, 1), 999);
      controller.anchorDate.value = DateTime(2026, 10, 22);
      controller.calculateReports();
      expect(controller.totalExpense.value, 310);
      expect(controller.barData, hasLength(5));
      expect(controller.barData.first.expense, 70);
      expect(controller.barData.last.expense, 240);
      expect(
        controller.barData.fold<double>(0, (sum, item) => sum + item.expense),
        310,
      );
      expect(controller.trendData.last.expense, 310);
      expect(controller.trendData.last.income, 500);
      expect(controller.dailyAverage.value, 10);
    },
  );

  test('önceki ay karşılaştırması takvim ayının tamamını kullanır', () async {
    await add('january-outside', DateTime(2026, 1, 31, 23), 1000);
    await add('february', DateTime(2026, 2, 1, 0), 100);
    await add('march', DateTime(2026, 3, 31, 12), 200);
    controller.anchorDate.value = DateTime(2026, 3, 20);
    controller.calculateReports();
    expect(controller.percentChangeVsPrev.value, 100);
  });

  test('pazar başlayan haftada gün etiketleri verilerle eşleşir', () async {
    final settings = Get.put<SettingsController>(_Settings());
    settings.isMondayFirst.value = false;
    await add('sunday', DateTime(2026, 10, 18, 23), 70);
    await add('saturday', DateTime(2026, 10, 24, 23), 140);
    controller.anchorDate.value = DateTime(2026, 10, 22);
    controller.setPeriod(PeriodType.weekly);
    expect(controller.barData.first.label, 'Paz');
    expect(controller.barData.last.label, 'Cmt');
    expect(controller.barData.first.expense, 70);
    expect(controller.barData.last.expense, 140);
    expect(controller.trendData.last.expense, 210);
    expect(controller.dailyAverage.value, 30);
  });

  test('artık yıl günlük ortalaması 366 günü kullanır', () async {
    await add('leap', DateTime(2028, 2, 29), 366);
    controller.anchorDate.value = DateTime(2028, 5, 1);
    controller.setPeriod(PeriodType.yearly);
    expect(controller.dailyAverage.value, 1);
    expect(controller.trendData.last.expense, 366);
  });
}
