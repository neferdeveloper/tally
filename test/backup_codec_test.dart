import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gelir_gider_takip/core/utils/backup_codec.dart';
import 'package:gelir_gider_takip/data/models/custom_company.dart';
import 'package:gelir_gider_takip/data/models/subscription.dart';
import 'package:gelir_gider_takip/data/models/transaction.dart';

void main() {
  final png = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+j6+8AAAAASUVORK5CYII=',
  );
  final jpg = <int>[255, 216, 255, 224, 0, 0, 255, 217];
  late Directory source;
  late Directory target;

  setUp(() async {
    source = await Directory.systemTemp.createTemp('backup_source');
    target = await Directory.systemTemp.createTemp('backup_target');
  });
  tearDown(() async {
    await source.delete(recursive: true);
    await target.delete(recursive: true);
  });

  test('kayıtlar, taksit, logo ve fiş görseli geri gelir', () async {
    final logo = File('${source.path}/custom_bakkal_1.png')
      ..writeAsBytesSync(png);
    final receipt = File('${source.path}/receipts_a.jpg')
      ..writeAsBytesSync(jpg);
    final raw = await BackupCodec.encode(
      BackupData(
        transactions: [
          Transaction(
            id: 't1',
            amount: 12.5,
            title: 'Ekmek',
            categoryId: 'market',
            date: DateTime(2026, 12, 1),
            type: TransactionType.expense,
            logoLocalPath: logo.path,
            receiptLocalPath: receipt.path,
          ),
        ],
        subscriptions: [
          Subscription(
            id: 's1',
            name: 'Telefon',
            amount: 900,
            billingDay: 5,
            categoryId: 'teknoloji',
            createdDate: DateTime(2026, 10, 1),
            installmentCount: 12,
            installmentsPaid: 3,
          ),
        ],
        companies: [CustomCompany(name: 'Bakkal', logoPath: logo.path)],
        settings: const {'user_name': 'Deneme'},
      ),
    );

    final data = await BackupCodec.decode(raw, target);

    final tx = data.transactions.single;
    expect(tx.amount, 12.5);
    expect(tx.logoLocalPath, endsWith('/custom_bakkal_1.png'));
    expect(File(tx.logoLocalPath!).readAsBytesSync(), png);
    expect(File(tx.receiptLocalPath!).readAsBytesSync(), jpg);
    expect(data.subscriptions.single.installmentsPaid, 3);
    expect(data.companies.single.logoPath, tx.logoLocalPath);
    expect(data.settings['user_name'], 'Deneme');
  });

  test('yabancı veya bozuk dosya reddedilir', () async {
    for (final raw in ['merhaba', '{}', '{"app":"tally","version":1}']) {
      expect(() => BackupCodec.decode(raw, target), throwsFormatException);
    }
  });

  test('dosya adı hedef klasörün dışına çıkamaz', () async {
    final raw = jsonEncode({
      'app': 'tally',
      'version': 1,
      'transactions': [],
      'subscriptions': [],
      'companies': [],
      'settings': {},
      'files': {
        'file:0': {'name': '../../disari.png', 'data': base64Encode(png)},
      },
    });
    await BackupCodec.decode(raw, target);
    final paths = target
        .listSync(recursive: true)
        .whereType<File>()
        .map((f) => f.path);
    expect(paths.single, endsWith('disari.png'));
    expect(File(paths.single).readAsBytesSync(), png);
  });

  Map<String, Object?> blank() => {
    'app': 'tally',
    'version': 1,
    'transactions': [],
    'subscriptions': [],
    'companies': [],
    'settings': {},
    'files': {},
  };

  test('physical input file size capped before reading', () async {
    final file = File('${source.path}/oversize.json');
    final handle = await file.open(mode: FileMode.write);
    await handle.truncate(BackupCodec.maxBackupBytes + 1);
    await handle.close();
    await expectLater(
      BackupCodec.decodeFile(file, target),
      throwsFormatException,
    );
    expect(target.listSync(), isEmpty);
  });

  test(
    'invalid records and unsupported attachment do not stage files',
    () async {
      final raw = blank();
      raw['files'] = {
        'file:0': {'name': 'receipts_img.jpg', 'data': base64Encode(png)},
      };
      raw['transactions'] = List.filled(BackupCodec.maxTransactions + 1, {});
      await expectLater(
        BackupCodec.decode(jsonEncode(raw), target),
        throwsFormatException,
      );
      raw['transactions'] = [
        {
          'id': 'bad',
          'amount': BackupCodec.maxAmount + 1,
          'title': 'bad',
          'categoryId': 'market',
          'type': 'expense',
          'date': '2026-12-01',
          'createdAt': '2026-12-01',
          'receipt': 'file:0',
        },
      ];
      await expectLater(
        BackupCodec.decode(jsonEncode(raw), target),
        throwsFormatException,
      );
      raw['transactions'] = [];
      raw['files'] = {
        'file:0': {
          'name': 'test.png',
          'data': base64Encode(utf8.encode('not an image')),
        },
      };
      await expectLater(
        BackupCodec.decode(jsonEncode(raw), target),
        throwsFormatException,
      );
      expect(target.listSync(), isEmpty);
    },
  );

  test('oversized decoded attachment rejected before staging', () async {
    final raw = blank();
    raw['files'] = {
      'file:0': {
        'name': 'large.png',
        'data': base64Encode(
          List<int>.filled(BackupCodec.maxAttachmentBytes + 1, 0),
        ),
      },
    };
    await expectLater(
      BackupCodec.decode(jsonEncode(raw), target),
      throwsFormatException,
    );
    expect(target.listSync(), isEmpty);
  });

  test(
    'legacy duplicate filenames and existing receipts never overwritten',
    () async {
      final existing = File('${target.path}/receipts_a.jpg')
        ..writeAsBytesSync([17]);
      final raw = blank();
      raw['files'] = {
        'file:0': {'name': 'receipts_a.jpg', 'data': base64Encode(jpg)},
        'file:1': {'name': 'receipts_a.jpg', 'data': base64Encode(png)},
        'file:2': {'name': 'receipts_a.jpg', 'data': base64Encode(jpg)},
      };
      raw['transactions'] = [
        for (var i = 0; i < 3; i++)
          {
            'id': 't$i',
            'amount': i + 1,
            'title': 'test',
            'categoryId': 'market',
            'type': 'expense',
            'date': '2026-12-01',
            'createdAt': '2026-12-01',
            'receipt': 'file:$i',
          },
      ];
      final restored = await BackupCodec.decode(jsonEncode(raw), target);
      final paths = restored.transactions
          .map((tx) => tx.receiptLocalPath!)
          .toList();
      expect(paths.toSet().length, 3);
      expect(paths[0], endsWith('.jpg'));
      expect(paths[1], endsWith('.png'));
      expect(File(paths[0]).readAsBytesSync(), jpg);
      expect(File(paths[1]).readAsBytesSync(), png);
      expect(existing.readAsBytesSync(), [17]);
    },
  );
}
