import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:gelir_gider_takip/data/models/subscription.dart';
import 'package:gelir_gider_takip/data/models/transaction.dart';
import 'package:gelir_gider_takip/data/repositories/subscription_repository.dart';
import 'package:gelir_gider_takip/data/repositories/transaction_repository.dart';
import 'package:gelir_gider_takip/features/subscriptions/controllers/subscription_controller.dart';
import 'package:gelir_gider_takip/features/subscriptions/services/subscription_service.dart';
import 'package:hive/hive.dart';

void main() {
  late Directory tempDir;
  late SubscriptionRepository subRepo;
  late TransactionRepository txRepo;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('hive_sub_test');
    Hive.init(tempDir.path);

    if (!Hive.isAdapterRegistered(0)) {
      Hive.registerAdapter(TransactionAdapter());
    }
    if (!Hive.isAdapterRegistered(1)) {
      Hive.registerAdapter(TransactionTypeAdapter());
    }
    if (!Hive.isAdapterRegistered(2)) {
      Hive.registerAdapter(SubscriptionAdapter());
    }

    subRepo = SubscriptionRepository();
    await subRepo.init();

    txRepo = TransactionRepository();
    await txRepo.init();
  });

  tearDown(() async {
    await Hive.close();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  group('Subscription Auto-Processing Engine Tests', () {
    Subscription makeSubscription({
      int day = 31,
      DateTime? paid,
      DateTime? created,
    }) =>
        Subscription(
          id: 'regression',
          name: 'Netflix',
          amount: 100,
          billingDay: day,
          categoryId: 'eglence',
          createdDate: created ?? DateTime(2026, 1, 1),
          lastProcessedDate: paid,
        );

    test('eşzamanlı vade kontrolleri tek gider üretir', () async {
      await subRepo.add(
        makeSubscription(day: 1, created: DateTime(2026, 9, 1)),
      );
      final service = SubscriptionService(subRepo: subRepo, txRepo: txRepo);
      await Future.wait(
        List.generate(
          5,
          (_) => service.checkAndProcessSubscriptions(
            referenceDate: DateTime(2026, 9, 4),
          ),
        ),
      );
      expect(txRepo.getAll(), hasLength(1));
      expect(
        subRepo.getById('regression')!.lastProcessedDate,
        DateTime(2026, 9, 1),
      );
    });

    test('işlenme tarihi yazılamayan gider yeniden oluşturulmaz', () async {
      await subRepo.add(
        makeSubscription(day: 1, created: DateTime(2026, 9, 1)),
      );
      final id = 'subscription:regression:2026-9';
      await txRepo.add(
        Transaction(
          id: id,
          amount: 100,
          title: 'Önceden kaydedildi',
          categoryId: 'eglence',
          date: DateTime(2026, 9, 1),
          type: TransactionType.expense,
        ),
      );
      final generated = await SubscriptionService(
        subRepo: subRepo,
        txRepo: txRepo,
      ).checkAndProcessSubscriptions(referenceDate: DateTime(2026, 9, 4));
      expect(generated, isEmpty);
      expect(txRepo.getAll(), hasLength(1));
      expect(txRepo.getAll().single.title, 'Önceden kaydedildi');
      expect(
        subRepo.getById('regression')!.lastProcessedDate,
        DateTime(2026, 9, 1),
      );
    });

    test('31 gün vadeli abonelik Şubat sonunda işlenir', () async {
      await subRepo.add(makeSubscription(created: DateTime(2026, 2, 1)));
      final generated = await SubscriptionService(
        subRepo: subRepo,
        txRepo: txRepo,
      ).checkAndProcessSubscriptions(referenceDate: DateTime(2026, 2, 28));
      expect(generated.single.date, DateTime(2026, 2, 28));
    });

    test('sıradaki vade kısa ay ve ödenmiş vade için doğru hesaplanır', () {
      expect(
        makeSubscription().daysUntilNextBilling(
          referenceDate: DateTime(2026, 2, 27),
        ),
        1,
      );
      expect(
        makeSubscription().daysUntilNextBilling(
          referenceDate: DateTime(2026, 1, 31),
        ),
        0,
      );
      expect(
        makeSubscription(
          paid: DateTime(2026, 1, 31),
        ).daysUntilNextBilling(referenceDate: DateTime(2026, 1, 31)),
        28,
      );
      expect(
        makeSubscription().daysUntilNextBilling(
          referenceDate: DateTime(2028, 2, 28),
        ),
        1,
      );
    });

    test('creates transaction when subscription billing day is due', () async {
      final sub = Subscription(
        id: 'sub_1',
        name: 'Netflix',
        companyName: 'Netflix',
        amount: 149.99,
        billingDay: 4, // 4th of month
        categoryId: 'eglence',
        createdDate: DateTime(2026, 9, 1),
      );
      await subRepo.add(sub);

      final service = SubscriptionService(subRepo: subRepo, txRepo: txRepo);

      // 4 Eylül 2026'da kontrol ediliyor (vade günü bugün)
      final refDate = DateTime(2026, 9, 4);
      final generated = await service.checkAndProcessSubscriptions(
        referenceDate: refDate,
      );

      expect(generated.length, 1);
      expect(generated.first.title, contains('Netflix'));
      expect(generated.first.amount, 149.99);
      expect(generated.first.date.day, 4);

      // Veritabanında Transaction oluşturulduğunu kontrol et
      final allTx = txRepo.getAll();
      expect(allTx.length, 1);
      expect(allTx.first.title, contains('Netflix'));

      // lastProcessedDate güncellendiğini kontrol et
      final updatedSub = subRepo.getById('sub_1')!;
      expect(updatedSub.lastProcessedDate, isNotNull);
      expect(updatedSub.lastProcessedDate!.month, 9);
      expect(updatedSub.lastProcessedDate!.year, 2026);
    });

    test('does NOT create duplicate transaction in the same month', () async {
      final sub = Subscription(
        id: 'sub_1',
        name: 'Spotify',
        amount: 59.99,
        billingDay: 1,
        categoryId: 'eglence',
        lastProcessedDate: DateTime(2026, 9, 1), // Eylül ayı için zaten işlendi
        createdDate: DateTime(2026, 8, 1),
      );
      await subRepo.add(sub);

      final service = SubscriptionService(subRepo: subRepo, txRepo: txRepo);
      final generated = await service.checkAndProcessSubscriptions(
        referenceDate: DateTime(2026, 9, 4),
      );

      expect(generated.isEmpty, isTrue);
      expect(txRepo.getAll().isEmpty, isTrue);
    });

    test(
      'does NOT create transaction if billing day has not arrived yet',
      () async {
        final sub = Subscription(
          id: 'sub_1',
          name: 'YouTube Premium',
          amount: 79.99,
          billingDay: 20, // Ayın 20'si
          categoryId: 'eglence',
          createdDate: DateTime(2026, 9, 1),
        );
        await subRepo.add(sub);

        final service = SubscriptionService(subRepo: subRepo, txRepo: txRepo);
        // 4 Eylül'de henüz 20 Eylül gelmedi
        final generated = await service.checkAndProcessSubscriptions(
          referenceDate: DateTime(2026, 9, 4),
        );

        expect(generated.isEmpty, isTrue);
        expect(txRepo.getAll().isEmpty, isTrue);
      },
    );

    test(
      'calculates total monthly expense correctly for active subscriptions',
      () async {
        await subRepo.add(
          Subscription(
            id: '1',
            name: 'Sub 1',
            amount: 100.0,
            billingDay: 5,
            categoryId: 'cat',
            isActive: true,
            createdDate: DateTime.now(),
          ),
        );
        await subRepo.add(
          Subscription(
            id: '2',
            name: 'Sub 2',
            amount: 200.0,
            billingDay: 10,
            categoryId: 'cat',
            isActive: false, // Pasif
            createdDate: DateTime.now(),
          ),
        );
        await subRepo.add(
          Subscription(
            id: '3',
            name: 'Sub 3',
            amount: 50.0,
            billingDay: 15,
            categoryId: 'cat',
            isActive: true,
            createdDate: DateTime.now(),
          ),
        );

        expect(subRepo.getTotalMonthlyExpense(), 150.0);
      },
    );

    test(
      'successfully adds and persists a custom (Diğer) subscription',
      () async {
        final customSub = Subscription(
          id: 'custom_sub_1',
          name: 'Midjourney AI',
          companyName: 'Midjourney',
          amount: 320.50,
          billingDay: 18,
          categoryId: 'diger_gider',
          createdDate: DateTime.now(),
        );

        await subRepo.add(customSub);

        final retrieved = subRepo.getById('custom_sub_1');
        expect(retrieved, isNotNull);
        expect(retrieved!.name, 'Midjourney AI');
        expect(retrieved.amount, 320.50);
        expect(retrieved.categoryId, 'diger_gider');
        expect(subRepo.getAll().any((s) => s.id == 'custom_sub_1'), isTrue);
      },
    );

    test('maaş ve kira geliri otomatik gelir işlemi oluşturur', () async {
      await subRepo.add(
        Subscription(
          id: 'salary',
          name: 'Maaş',
          amount: 45000,
          billingDay: 1,
          categoryId: 'maas',
          createdDate: DateTime(2026, 9, 1),
          type: TransactionType.income,
        ),
      );
      await subRepo.add(
        Subscription(
          id: 'rent',
          name: 'Kira Geliri',
          amount: 12000,
          billingDay: 5,
          categoryId: 'kira_geliri',
          createdDate: DateTime(2026, 9, 1),
          type: TransactionType.income,
        ),
      );

      final generated = await SubscriptionService(
        subRepo: subRepo,
        txRepo: txRepo,
      ).checkAndProcessSubscriptions(referenceDate: DateTime(2026, 9, 6));

      expect(generated, hasLength(2));
      expect(generated.every((tx) => tx.isIncome), isTrue);
      expect(
        generated.map((tx) => tx.title),
        everyElement(contains('Düzenli Gelir')),
      );
      expect(txRepo.getAll().where((tx) => tx.isIncome), hasLength(2));
    });

    Future<List<Transaction>> process(DateTime now) => SubscriptionService(
      subRepo: subRepo,
      txRepo: txRepo,
    ).checkAndProcessSubscriptions(referenceDate: now);

    test('uygulama açılmayan aylar da sırayla eklenir', () async {
      await subRepo.add(
        makeSubscription(day: 5, paid: DateTime(2026, 6, 5)),
      );
      final generated = await process(DateTime(2026, 9, 4));
      expect(generated.map((t) => t.date), [
        DateTime(2026, 7, 5),
        DateTime(2026, 8, 5),
      ]);
      expect(await process(DateTime(2026, 9, 4)), isEmpty);
    });

    test('taksit son taksitte durur', () async {
      await subRepo.add(
        makeSubscription(day: 1, created: DateTime(2026, 1, 1)).copyWith(
          installmentCount: 6,
          installmentsPaid: 4,
        ),
      );
      final generated = await process(DateTime(2026, 9, 4));
      expect(generated.map((t) => t.title), [
        'Netflix (Taksit 5/6)',
        'Netflix (Taksit 6/6)',
      ]);
      final saved = subRepo.getById('regression')!;
      expect(saved.installmentsPaid, 6);
      expect(saved.isActive, isFalse);
    });

    test('devam ettirilen ödemede duraklatılan aylar eklenmez', () async {
      final resumed = SubscriptionController.skipPausedMonths(
        makeSubscription(day: 1, paid: DateTime(2026, 3, 1)),
        now: DateTime(2026, 9, 4),
      );
      await subRepo.add(resumed);
      final generated = await process(DateTime(2026, 9, 4));
      expect(generated.single.date, DateTime(2026, 9, 1));
    });

    test('gelir ve gider toplamları ayrı hesaplanır', () async {
      await subRepo.add(
        Subscription(
          id: 'income',
          name: 'Maaş',
          amount: 50000,
          billingDay: 1,
          categoryId: 'maas',
          createdDate: DateTime.now(),
          type: TransactionType.income,
        ),
      );
      await subRepo.add(
        Subscription(
          id: 'expense',
          name: 'Kira',
          amount: 18000,
          billingDay: 1,
          categoryId: 'faturalar',
          createdDate: DateTime.now(),
        ),
      );

      expect(subRepo.getTotalMonthlyIncome(), 50000);
      expect(subRepo.getTotalMonthlyExpense(), 18000);
    });
  });
}
