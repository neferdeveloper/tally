import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gelir_gider_takip/core/utils/csv_exchange.dart';
import 'package:gelir_gider_takip/data/models/transaction.dart';
import 'package:gelir_gider_takip/data/repositories/transaction_repository.dart';
import 'package:hive/hive.dart';

void main() {
  late Directory temp;
  late TransactionRepository repository;

  Transaction record(String id) => Transaction(
    id: id,
    amount: 159.25,
    title: 'Deneme marketi',
    categoryId: 'market',
    date: DateTime(2026, 1, 1),
    type: TransactionType.expense,
    createdAt: DateTime(2026, 1, 2, 13, 40),
    receiptLocalPath: 'sample/receipt.jpg',
    rawOcrText: 'Örnek fiş: 159,25 TL',
    note: 'Önceki not',
  );

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('hive_csv_test_');
    Hive.init(temp.path);
    if (!Hive.isAdapterRegistered(0)) {
      Hive.registerAdapter(TransactionAdapter());
    }
    if (!Hive.isAdapterRegistered(1)) {
      Hive.registerAdapter(TransactionTypeAdapter());
    }
    repository = TransactionRepository();
    await repository.init();
  });

  tearDown(() async {
    await Hive.close();
    await temp.delete(recursive: true);
  });

  test('CSV güncellemesi fişi, OCR metnini ve kayıt anını korur', () async {
    final original = record('scanned');
    await repository.add(original);
    final csv = CsvExchange.export([
      original.copyWith(amount: 181.75, note: null),
      record('new'),
    ]);
    expect(csv, isNot(contains(original.receiptLocalPath!)));
    expect(csv, isNot(contains(original.rawOcrText!)));
    final rows = CsvExchange.parse(csv);
    expect(await repository.importCsvRows(rows), (added: 1, updated: 1));

    await repository.box.close();
    await repository.init();
    final stored = repository.box.get('scanned')!;
    expect(stored.amount, 181.75);
    expect(stored.note, isNull);
    expect(stored.receiptLocalPath, original.receiptLocalPath);
    expect(stored.rawOcrText, original.rawOcrText);
    expect(stored.createdAt, original.createdAt);
    expect(repository.box.get('new')!.receiptLocalPath, isNull);
    expect(repository.box.get('new')!.rawOcrText, isNull);
    expect(await repository.importCsvRows(CsvExchange.parse(csv)), (
      added: 0,
      updated: 2,
    ));
    expect(repository.getAll(), hasLength(2));
  });

  test('yinelenen kimliği bir kez sayar, son satır kazanır', () async {
    await repository.add(record('scanned'));
    final rows = CsvExchange.parse(
      CsvExchange.export([
        record('scanned'),
        record('new'),
        record('scanned').copyWith(amount: 12),
        record('new').copyWith(amount: 24),
      ]),
    );
    expect(await repository.importCsvRows(rows), (added: 1, updated: 1));
    expect(repository.box.get('scanned')!.amount, 12);
    expect(repository.box.get('new')!.amount, 24);
    expect(repository.getAll(), hasLength(2));
  });

  test('geçersiz UTF-8 anahtar uzunluğunda önceki satırlar yazılmaz', () async {
    final original = record('scanned');
    await repository.add(original);
    await expectLater(
      repository.importCsvRows([
        original.copyWith(amount: 22),
        record('new'),
        record('ş' * 128),
      ]),
      throwsArgumentError,
    );
    await repository.box.close();
    await repository.init();
    expect(repository.getAll(), hasLength(1));
    expect(repository.box.get('scanned')!.amount, original.amount);
  });

  test(
    'normal güncellemede yerel alanlar bilinçli olarak silinebilir',
    () async {
      final tx = record('scanned');
      await repository.add(tx);
      await repository.update(
        tx.copyWith(receiptLocalPath: null, rawOcrText: null),
      );
      await repository.box.close();
      await repository.init();
      final stored = repository.getAll().single;
      expect(stored.receiptLocalPath, isNull);
      expect(stored.rawOcrText, isNull);
      expect(stored.id, tx.id);
    },
  );
}
