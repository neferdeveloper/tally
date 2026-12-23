import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gelir_gider_takip/core/utils/backup_codec.dart';
import 'package:gelir_gider_takip/data/models/custom_company.dart';
import 'package:gelir_gider_takip/data/models/subscription.dart';
import 'package:gelir_gider_takip/data/models/transaction.dart';

void main() {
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
      ..writeAsBytesSync([1, 2, 3]);
    final receipt = File('${source.path}/receipts_a.jpg')
      ..writeAsBytesSync([4, 5]);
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
    expect(tx.logoLocalPath, '${target.path}/logos/custom_bakkal_1.png');
    expect(File(tx.logoLocalPath!).readAsBytesSync(), [1, 2, 3]);
    expect(File(tx.receiptLocalPath!).readAsBytesSync(), [4, 5]);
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
        'file:0': {'name': '../../disari.png', 'data': 'AQ=='},
      },
    });
    await BackupCodec.decode(raw, target);
    expect(File('${target.path}/logos/disari.png').existsSync(), isTrue);
  });
}
