import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gelir_gider_takip/data/models/transaction.dart';
import 'package:gelir_gider_takip/data/repositories/logo_repository.dart';
import 'package:gelir_gider_takip/data/repositories/transaction_repository.dart';
import 'package:gelir_gider_takip/features/settings/controllers/settings_controller.dart';
import 'package:gelir_gider_takip/features/wrapped/views/wrapped_view.dart';
import 'package:get/get.dart';
import 'package:hive/hive.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  late Directory dir;

  setUpAll(() async {
    await initializeDateFormatting('tr_TR');
  });

  tearDown(() async {
    Get.reset();
    await Hive.close();
    await dir.delete(recursive: true);
  });

  testWidgets('kartlar ilerler, basılı tutunca durur ve paylaşılır', (
    tester,
  ) async {
    final shared = <String>[];
    await tester.runAsync(() async {
      dir = await Directory.systemTemp.createTemp('tally_wrapped');
      Hive.init(dir.path);
      if (!Hive.isAdapterRegistered(0)) {
        Hive.registerAdapter(TransactionAdapter());
      }
      if (!Hive.isAdapterRegistered(1)) {
        Hive.registerAdapter(TransactionTypeAdapter());
      }
      final repo = TransactionRepository();
      await repo.init();
      Get.put<TransactionRepository>(repo);
      Get.put<LogoRepository>(LogoRepository());
      await Get.put(SettingsController()).whenReady();
      await repo.add(
        Transaction(
          id: 'a',
          amount: 250,
          title: 'Migros',
          companyName: 'Migros',
          categoryId: 'market',
          date: DateTime(2025, 3, 5),
          type: TransactionType.expense,
        ),
      );
    });

    final messenger = tester.binding.defaultBinaryMessenger;
    const paths = MethodChannel('plugins.flutter.io/path_provider');
    const share = MethodChannel('dev.fluttercommunity.plus/share');
    messenger.setMockMethodCallHandler(paths, (_) async => dir.path);
    messenger.setMockMethodCallHandler(share, (call) async {
      shared.addAll(
        List<String>.from((call.arguments as Map)['paths'] as List),
      );
      return 'ok';
    });
    addTearDown(() {
      messenger.setMockMethodCallHandler(paths, null);
      messenger.setMockMethodCallHandler(share, null);
    });

    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    Future<void> run(int ms) async {
      for (var t = 0; t < ms; t += 100) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    double page() =>
        tester.widget<PageView>(find.byType(PageView)).controller!.page!;

    await tester.pumpWidget(
      const GetMaterialApp(home: WrappedView(year: 2025)),
    );
    await run(8000);
    expect(page(), 1, reason: '7 saniyede kendiliğinden ilerler');

    final hold = await tester.startGesture(const Offset(200, 400));
    await run(15000);
    expect(page(), 1, reason: 'basılı tutarken durur');
    await hold.up();

    await tester.tapAt(const Offset(20, 400));
    await run(600);
    expect(page(), 0, reason: 'sol kenar geri döner');

    for (var i = 0; i < 12 && find.text('Paylaş').evaluate().isEmpty; i++) {
      await tester.tapAt(const Offset(300, 400));
      await run(1500);
    }
    await tester.tap(find.text('Tutarı gizle'));
    await run(300);
    expect(find.textContaining('₺'), findsNothing);

    await tester.tap(find.text('Paylaş'));
    // PNG üretimi ve dosya yazımı gerçek zaman ister.
    for (var i = 0; i < 40 && shared.isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
    }
    expect(shared, hasLength(1));
    expect(File(shared.single).lengthSync(), greaterThan(5000));
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox());
  });
}
