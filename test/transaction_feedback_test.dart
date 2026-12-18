import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gelir_gider_takip/features/transactions/widgets/thousands_separator_formatter.dart';
import 'package:get/get.dart';
import 'package:hive/hive.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'package:gelir_gider_takip/core/constants/category_icons.dart';
import 'package:gelir_gider_takip/data/models/transaction.dart';
import 'package:gelir_gider_takip/data/repositories/custom_company_repository.dart';
import 'package:gelir_gider_takip/data/repositories/logo_repository.dart';
import 'package:gelir_gider_takip/data/repositories/transaction_repository.dart';
import 'package:gelir_gider_takip/features/settings/controllers/settings_controller.dart';
import 'package:gelir_gider_takip/features/settings/views/settings_view.dart';
import 'package:gelir_gider_takip/features/transactions/views/add_transaction_view.dart';
import 'package:gelir_gider_takip/features/transactions/views/transaction_detail_view.dart';
import 'package:gelir_gider_takip/features/transactions/widgets/custom_numpad.dart';
import 'package:gelir_gider_takip/features/transactions/widgets/transaction_feedback.dart';

class _Transactions extends TransactionRepository {
  final writes = <Transaction>[];
  final pending = Completer<void>();
  bool reject = false;

  @override
  Future<void> add(Transaction tx) async {
    writes.add(tx);
    if (reject) throw StateError('simulated write failure');
    return pending.future;
  }

  @override
  Future<void> update(Transaction tx) => add(tx);
}

class _SlowLogo extends LogoRepository {
  final pending = Completer<String?>();

  @override
  Future<String?> getOrDownloadLogo(String? companyName) => pending.future;
}

Future<_Transactions> _openForm(
  WidgetTester tester, {
  bool edit = false,
}) async {
  final repo = _Transactions();
  Get.put<TransactionRepository>(repo, permanent: true);
  Get.put<LogoRepository>(_SlowLogo(), permanent: true);

  final original = Transaction(
    id: 'sample',
    amount: 12.25,
    title: 'Örnek',
    date: DateTime(2026, 1, 1),
    categoryId: CategoryConstants.expenseCategories.first.id,
    type: TransactionType.expense,
  );
  await tester.pumpWidget(
    GetMaterialApp(
      home: Scaffold(
        body: TextButton(
          onPressed: () => Get.toNamed('/entry', arguments: original),
          child: const Text('Aç'),
        ),
      ),
      getPages: [
        GetPage(
          name: '/entry',
          page: () =>
              edit ? const TransactionDetailView() : const AddTransactionView(),
          transition: Transition.cupertino,
        ),
      ],
    ),
  );
  await tester.tap(find.text('Aç'));
  await tester.pumpAndSettle();
  return repo;
}

Future<void> _digit(WidgetTester tester, String key) async {
  final button = find.descendant(
    of: find.byType(CustomNumpad),
    matching: find.text(key),
  );
  await tester.ensureVisible(button);
  await tester.pumpAndSettle();
  await tester.tap(button);
  await tester.pump();
}

const _keypadChannel = MethodChannel('gelir_gider/keypad_haptics');

List<MethodCall> _androidPulses(
  WidgetTester tester, {
  Future<String> Function()? reply,
}) {
  final messenger = tester.binding.defaultBinaryMessenger;
  final calls = <MethodCall>[];
  messenger.setMockMethodCallHandler(_keypadChannel, (call) async {
    calls.add(call);
    return reply == null ? 'requested' : await reply();
  });
  addTearDown(() => messenger.setMockMethodCallHandler(_keypadChannel, null));
  return calls;
}

List<Object?> _flutterPulses(WidgetTester tester) {
  final messenger = tester.binding.defaultBinaryMessenger;
  final pulses = <Object?>[];
  messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
    if (call.method == 'HapticFeedback.vibrate') pulses.add(call.arguments);
    return null;
  });
  addTearDown(
    () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
  );
  return pulses;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await initializeDateFormatting('tr_TR');
    await Hive.openBox(CustomCompanyRepository.boxName, bytes: Uint8List(0));
  });
  tearDownAll(() async => Hive.close());
  tearDown(() => Get.reset());

  test('Noktalı klavye, binlik işareti ve geri silme ayrılır', () {
    String edit(String old, String next) => const ThousandsSeparatorFormatter()
        .formatEditUpdate(
          TextEditingValue(text: old),
          TextEditingValue(text: next),
        )
        .text;
    expect(edit('12', '12.'), '12,');
    expect(edit('1.234', '1.234.'), '1.234,');
    expect(edit('', '12.50'), '12,50');
    expect(edit('', '1.250'), '1.250');
    expect(edit('1.250', '1.25'), '125');
  });

  testWidgets(
    'Missing Android handler uses one keyboard fallback per accessible key',
    (tester) async {
      _androidPulses(tester, reply: () async => throw MissingPluginException());
      final pulses = _flutterPulses(tester);

      final keys = <String>[];
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: CustomNumpad(
              onKeyPressed: (key) {
                keys.add(key);
                return true;
              },
              onBackspace: () {
                keys.add('delete');
                return true;
              },
            ),
          ),
        ),
      );

      expect(find.bySemanticsLabel('Son basamağı sil'), findsOneWidget);
      expect(find.bySemanticsLabel('Virgül'), findsOneWidget);
      await tester.tap(find.text('7'));
      await tester.tap(find.text(','));
      await tester.tap(find.byIcon(CupertinoIcons.delete_left));
      await tester.pumpAndSettle();
      expect(keys, ['7', ',', 'delete']);
      expect(pulses, List.filled(3, 'HapticFeedbackType.mediumImpact'));
    },
  );

  testWidgets(
    'Add amount reacts once per accepted key without waiting for Android',
    (tester) async {
      final response = Completer<String>();
      final calls = _androidPulses(tester, reply: () => response.future);
      final generic = _flutterPulses(tester);
      await _openForm(tester);
      final delete = find.byIcon(CupertinoIcons.delete_left);
      await tester.ensureVisible(delete);
      await tester.pumpAndSettle();
      await tester.tap(delete); // already zero
      final canceled = await tester.startGesture(tester.getCenter(delete));
      await canceled.cancel();
      for (final key in ['1', ',', ',', '2', '3', '4']) {
        await _digit(tester, key);
      }
      expect(find.text('₺ 1,23'), findsOneWidget);
      expect(calls.map((call) => call.method), List.filled(4, 'pulse'));
      expect(calls.every((call) => call.arguments == null), isTrue);
      response.complete('requested');
      await tester.pumpAndSettle();
      expect(generic, isEmpty);
    },
  );

  testWidgets(
    'An Android policy, absent motor or error never triggers an extra buzz',
    (tester) async {
      final replies = ['disabled', 'unsupported', 'unavailable'];
      final calls = _androidPulses(
        tester,
        reply: () async {
          if (replies.isEmpty) throw PlatformException(code: 'failed');
          return replies.removeAt(0);
        },
      );
      final generic = _flutterPulses(tester);
      await _openForm(tester);
      for (final key in ['1', '2', '3', '4']) {
        await _digit(tester, key);
      }
      expect(find.text('₺ 1.234'), findsOneWidget);
      expect(calls, hasLength(4));
      expect(generic, isEmpty);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Settings preview uses the same pulse and persisted off silences keypad',
    (tester) async {
      final calls = _androidPulses(tester, reply: () async => 'unsupported');
      final repo = _Transactions();
      Get.put<TransactionRepository>(repo, permanent: true);
      Get.put<LogoRepository>(_SlowLogo(), permanent: true);
      await tester.pumpWidget(const GetMaterialApp(home: SettingsView()));
      await tester.pumpAndSettle();
      final preview = find.text('Titreşimi dene');
      await tester.ensureVisible(preview);
      await tester.pumpAndSettle();
      await tester.tap(preview);
      await tester.pumpAndSettle();
      expect(
        find.text('Bu cihazda titreşim desteği bulunamadı.'),
        findsOneWidget,
      );
      expect(calls.single.method, 'pulse');
      await tester.ensureVisible(find.text('Tuş titreşimi'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tuş titreşimi'));
      await tester.pumpAndSettle();
      expect(preview, findsNothing);
      final box = Hive.box(SettingsController.settingsBoxName);
      expect(box.get('keypad_vibration'), false);
      addTearDown(() => box.delete('keypad_vibration'));
      // Reconstitute the controller, then check that entry still works while muted.
      await tester.pumpWidget(const SizedBox());
      Get.reset();
      await _openForm(tester);
      final settings = Get.put(SettingsController());
      await tester.pumpAndSettle();
      expect(settings.settingsReady.value, isTrue);
      expect(settings.keypadVibration.value, isFalse);
      await _digit(tester, '8');
      expect(find.text('₺ 8'), findsOneWidget);
      expect(calls, hasLength(1));
      await settings.setKeypadVibration(true);
      await _digit(tester, '9');
      expect(calls, hasLength(2));
    },
  );

  testWidgets('Missing haptic hardware does not block entry', (tester) async {
    _androidPulses(tester, reply: () async => throw MissingPluginException());
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'HapticFeedback.vibrate') {
        throw PlatformException(code: 'unavailable');
      }
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    final keys = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CustomNumpad(
            onKeyPressed: (key) {
              keys.add(key);
              return true;
            },
            onBackspace: () => false,
          ),
        ),
      ),
    );
    await tester.tap(find.text('8'));
    await tester.pumpAndSettle();
    expect(keys, ['8']);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Invalid entry, held write and double taps cannot create two expenses',
    (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final repo = await _openForm(tester);
      await tester.tap(find.text('Kaydet'));
      await tester.pump();
      expect(find.text('Sıfırdan büyük bir tutar girin.'), findsOneWidget);
      expect(repo.writes, isEmpty);
      for (final key in ['1', '2', ',', '5', '0']) {
        await _digit(tester, key);
      }
      expect(find.text('Sıfırdan büyük bir tutar girin.'), findsNothing);
      expect(find.text('₺ 12,50').hitTestable(), findsOneWidget);

      await tester.tap(find.text('Kaydet'));
      await tester.tap(find.text('Kaydet'));
      await tester.pump();
      expect(repo.writes.single.amount, 12.50);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pump();
      expect(find.byType(AddTransactionView), findsOneWidget);
      repo.pending.complete();
      await tester.pumpAndSettle();
      expect(find.byType(AddTransactionView), findsNothing);
      expect(find.text('Gider kaydedildi.'), findsOneWidget);
      expect(find.textContaining('12,50 · '), findsOneWidget);
      expect(repo.writes, hasLength(1));
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
    },
  );

  testWidgets('Failed income save keeps the form ready to retry', (
    tester,
  ) async {
    final repo = await _openForm(tester);
    repo.reject = true;
    await tester.tap(find.text('Gelir'));
    await tester.pumpAndSettle();
    await _digit(tester, '9');
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();
    expect(find.textContaining('İşlem kaydedilemedi.'), findsOneWidget);
    expect(find.text('₺ 9'), findsOneWidget);
    expect(find.byType(TransactionSaveAction), findsOneWidget);
    repo.reject = false;
    repo.pending.complete();
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();
    expect(find.text('Gelir kaydedildi.'), findsOneWidget);
    expect(repo.writes.last.isIncome, isTrue);
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
  });

  testWidgets('An offline logo does not block a manual entry', (tester) async {
    final repo = await _openForm(tester);
    await tester.enterText(find.byType(TextField).at(1), 'Kurgusal Kurum 123');
    await tester.pumpAndSettle();
    await _digit(tester, '7');
    await tester.tap(find.text('Kaydet'));
    await tester.pump();
    expect(repo.writes, isEmpty);
    await tester.pump(const Duration(milliseconds: 2100));
    expect(repo.writes.single.companyName, 'Kurgusal Kurum 123');
    expect(repo.writes.single.logoLocalPath, isNull);
    repo.pending.complete();
    await tester.pumpAndSettle();
    expect(find.text('Gider kaydedildi.'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
  });

  testWidgets(
    'Editing shows progress then success without creating another entry',
    (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final calls = _androidPulses(tester);
      final repo = await _openForm(tester, edit: true);
      await tester.tap(find.byIcon(CupertinoIcons.pencil).first);
      await tester.pumpAndSettle();
      final backspace = find.byIcon(CupertinoIcons.delete_left);
      await tester.ensureVisible(backspace);
      await tester.pumpAndSettle();
      await tester.tap(backspace);
      await tester.pump();
      await _digit(tester, '6');
      expect(find.text('₺ 12,26').hitTestable(), findsOneWidget);
      expect(calls.map((call) => call.method), ['pulse', 'pulse']);
      await tester.tap(find.text('Bitti'));
      await tester.tap(find.text('Bitti'));
      await tester.pump();
      expect(repo.writes.single.id, 'sample');
      expect(repo.writes.single.amount, 12.26);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      repo.pending.complete();
      await tester.pumpAndSettle();
      expect(find.text('İşlem güncellendi.'), findsOneWidget);
      expect(find.text('İşlem Detayı'), findsOneWidget);
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
    },
  );
}
