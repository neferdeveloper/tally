import 'dart:convert';
import 'dart:io';

import '../../data/models/custom_company.dart';
import '../../data/models/subscription.dart';
import '../../data/models/transaction.dart';

class BackupData {
  const BackupData({
    this.transactions = const [],
    this.subscriptions = const [],
    this.companies = const [],
    this.settings = const {},
  });

  final List<Transaction> transactions;
  final List<Subscription> subscriptions;
  final List<CustomCompany> companies;
  final Map<String, Object?> settings;
}

/// Uygulamanın tüm verisini tek JSON dosyasına yazar ve geri okur.
/// Fiş görselleri ile özel logolar dosyanın içine gömülür.
abstract final class BackupCodec {
  static const String appMarker = 'tally';
  static const int version = 1;

  static Future<String> encode(BackupData data) async {
    final files = <String, Map<String, String>>{};
    final keys = <String, String>{};

    // Dosya yolu yerine yedekteki anahtarı döndürür; eksik dosya atlanır.
    Future<String?> pack(String? path) async {
      if (path == null || path.isEmpty) return null;
      if (path.startsWith('assets/')) return path;
      final known = keys[path];
      if (known != null) return known;
      final file = File(path);
      if (!await file.exists()) return null;
      final key = 'file:${files.length}';
      files[key] = {
        'name': _baseName(path),
        'data': base64Encode(await file.readAsBytes()),
      };
      return keys[path] = key;
    }

    final transactions = <Map<String, Object?>>[];
    for (final t in data.transactions) {
      transactions.add({
        'id': t.id,
        'amount': t.amount,
        'title': t.title,
        'categoryId': t.categoryId,
        'date': t.date.toIso8601String(),
        'note': t.note,
        'type': t.type.name,
        'companyName': t.companyName,
        'logo': await pack(t.logoLocalPath),
        'rawOcrText': t.rawOcrText,
        'receipt': await pack(t.receiptLocalPath),
        'createdAt': t.createdAt.toIso8601String(),
      });
    }

    final companies = <Map<String, Object?>>[];
    for (final c in data.companies) {
      final logo = await pack(c.logoPath);
      if (logo == null) continue;
      companies.add({...c.toJson(), 'logo': logo});
    }

    return jsonEncode({
      'app': appMarker,
      'version': version,
      'createdAt': DateTime.now().toIso8601String(),
      'transactions': transactions,
      'subscriptions': [
        for (final s in data.subscriptions)
          {
            'id': s.id,
            'name': s.name,
            'amount': s.amount,
            'billingDay': s.billingDay,
            'categoryId': s.categoryId,
            'companyName': s.companyName,
            'isActive': s.isActive,
            'lastProcessedDate': s.lastProcessedDate?.toIso8601String(),
            'createdDate': s.createdDate.toIso8601String(),
            'type': s.type.name,
            'installmentCount': s.installmentCount,
            'installmentsPaid': s.installmentsPaid,
          },
      ],
      'companies': companies,
      'settings': data.settings,
      'files': files,
    });
  }

  /// Önce tüm kayıtları doğrular, sonra gömülü dosyaları [documents] içine
  /// açar. Geçersiz dosyada hiçbir şey yazmadan [FormatException] atar.
  static Future<BackupData> decode(String raw, Directory documents) async {
    final Object? root;
    final List<Transaction> transactions;
    final List<Subscription> subscriptions;
    final List<CustomCompany> companies;
    final Map<String, Object?> settings;
    final files = <String, ({String path, List<int> bytes})>{};

    try {
      root = jsonDecode(raw.replaceFirst('\uFEFF', ''));
      if (root is! Map || root['app'] != appMarker) {
        throw const FormatException('Bu dosya bir Tally yedeği değil.');
      }
      if ((root['version'] as int) > version) {
        throw const FormatException(
          'Yedek daha yeni bir sürümden. Önce uygulamayı güncelle.',
        );
      }

      (root['files'] as Map).forEach((key, value) {
        final name = _safeName((value as Map)['name'] as String);
        final folder = name.startsWith('receipts_') ? '' : '/logos';
        files[key as String] = (
          path: '${documents.path}$folder/$name',
          bytes: base64Decode(value['data'] as String),
        );
      });

      String? unpack(Object? value) {
        if (value is! String) return null;
        if (value.startsWith('assets/')) return value;
        return files[value]?.path;
      }

      transactions = [
        for (final m in (root['transactions'] as List).cast<Map>())
          Transaction(
            id: _required(m['id']),
            amount: _amount(m['amount']),
            title: m['title'] as String,
            categoryId: m['categoryId'] as String,
            date: DateTime.parse(m['date'] as String),
            note: m['note'] as String?,
            type: TransactionType.values.byName(m['type'] as String),
            companyName: m['companyName'] as String?,
            logoLocalPath: unpack(m['logo']),
            rawOcrText: m['rawOcrText'] as String?,
            receiptLocalPath: unpack(m['receipt']),
            createdAt: DateTime.parse(m['createdAt'] as String),
          ),
      ];
      subscriptions = [
        for (final m in (root['subscriptions'] as List).cast<Map>())
          Subscription(
            id: _required(m['id']),
            name: _required(m['name']),
            amount: _amount(m['amount']),
            billingDay: (m['billingDay'] as int).clamp(1, 31),
            categoryId: m['categoryId'] as String,
            companyName: m['companyName'] as String?,
            isActive: m['isActive'] as bool,
            lastProcessedDate: m['lastProcessedDate'] == null
                ? null
                : DateTime.parse(m['lastProcessedDate'] as String),
            createdDate: DateTime.parse(m['createdDate'] as String),
            type: TransactionType.values.byName(m['type'] as String),
            installmentCount: (m['installmentCount'] as int?)?.clamp(1, 120),
            installmentsPaid: (m['installmentsPaid'] as int? ?? 0).clamp(0, 121),
          ),
      ];
      companies = [
        for (final m in (root['companies'] as List).cast<Map>())
          if (unpack(m['logo']) case final String logo)
            ?CustomCompany.fromJson({...m, 'logo': logo}),
      ];
      settings = (root['settings'] as Map).cast<String, Object?>();
    } on FormatException {
      rethrow;
    } catch (_) {
      // Eksik ya da yanlış türde alan.
      throw const FormatException('Yedek dosyası bozuk.');
    }

    for (final file in files.values) {
      final target = File(file.path);
      await target.parent.create(recursive: true);
      await target.writeAsBytes(file.bytes);
    }

    return BackupData(
      transactions: transactions,
      subscriptions: subscriptions,
      companies: companies,
      settings: settings,
    );
  }

  static String _baseName(String path) => path.split(RegExp(r'[\\/]')).last;

  /// Yedekteki ad klasör dışına yazamasın.
  static String _safeName(String name) {
    final base = _baseName(name).replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
    if (base.isEmpty || base.startsWith('.')) {
      throw const FormatException('Yedekte geçersiz dosya adı var.');
    }
    return base;
  }

  static String _required(Object? value) {
    final text = value as String;
    if (text.trim().isEmpty || utf8.encode(text).length > 255) {
      throw const FormatException('Yedekte geçersiz kayıt var.');
    }
    return text;
  }

  static double _amount(Object? value) {
    final amount = (value as num).toDouble();
    if (!amount.isFinite || amount <= 0) {
      throw const FormatException('Yedekte geçersiz tutar var.');
    }
    return amount;
  }
}
