import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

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
  // Bounded for mobile devices. Legacy version-1 backups remain readable.
  static const int maxBackupBytes = 32 * 1024 * 1024;
  static const int maxAttachmentBytes = 8 * 1024 * 1024;
  static const int maxTotalAttachmentBytes = 20 * 1024 * 1024;
  static const int maxTransactions = 20000;
  static const int maxSubscriptions = 2000;
  static const int maxCompanies = 2000;
  static const int maxFiles = 4000;
  static const double maxAmount = 1000000000000;

  static Future<Uint8List> _readBounded(File file, int limit) async {
    if (await file.length() > limit) {
      throw const FormatException('Dosya izin verilen boyutu aşıyor.');
    }
    final buffer = BytesBuilder(copy: false);
    await for (final chunk in file.openRead()) {
      if (chunk.length > limit - buffer.length) {
        throw const FormatException('Dosya izin verilen boyutu aşıyor.');
      }
      buffer.add(chunk);
    }
    return buffer.takeBytes();
  }

  /// Checks the physical file and caps bytes even if its size changes.
  static Future<String> readImportText(File file) async =>
      utf8.decode(await _readBounded(file, maxBackupBytes));

  static Future<BackupData> decodeFile(File file, Directory documents) async =>
      decode(await readImportText(file), documents);

  static void _count(int length, int maximum) {
    if (length > maximum) {
      throw const FormatException('Yedekte çok fazla kayıt var.');
    }
  }

  static void _checkRaw(String raw) {
    if (raw.length > maxBackupBytes ||
        utf8.encode(raw).length > maxBackupBytes) {
      throw const FormatException('Yedek boyutu 32 MB sınırını aşıyor.');
    }
  }

  static Future<String> encode(BackupData data) async {
    final files = <String, Map<String, String>>{};
    final keys = <String, String>{};
    var attachmentBytes = 0;
    _count(data.transactions.length, maxTransactions);
    _count(data.subscriptions.length, maxSubscriptions);
    _count(data.companies.length, maxCompanies);

    // Dosya yolu yerine yedekteki anahtarı döndürür; eksik dosya atlanır.
    Future<String?> pack(String? path) async {
      if (path == null || path.isEmpty) return null;
      if (path.startsWith('assets/')) return _assetPath(path);
      final known = keys[path];
      if (known != null) return known;
      final file = File(path);
      if (!await file.exists()) return null;
      _count(files.length + 1, maxFiles);
      final remaining = maxTotalAttachmentBytes - attachmentBytes;
      final limit = remaining < maxAttachmentBytes
          ? remaining
          : maxAttachmentBytes;
      final bytes = await _readBounded(file, limit);
      attachmentBytes += bytes.length;
      final key = 'file:${files.length}';
      files[key] = {
        'name': _imageName(_baseName(path), bytes),
        'data': base64Encode(bytes),
      };
      return keys[path] = key;
    }

    final transactions = <Map<String, Object?>>[];
    for (final t in data.transactions) {
      transactions.add({
        'id': t.id,
        'amount': _amount(t.amount),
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

    final raw = jsonEncode({
      'app': appMarker,
      'version': version,
      'createdAt': DateTime.now().toIso8601String(),
      'transactions': transactions,
      'subscriptions': [
        for (final s in data.subscriptions)
          {
            'id': s.id,
            'name': s.name,
            'amount': _amount(s.amount),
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
    _checkRaw(raw);
    return raw;
  }

  /// Önce tüm kayıtları doğrular, sonra gömülü dosyaları [documents] içine
  /// açar. Geçersiz dosyada hiçbir şey yazmadan [FormatException] atar.
  static Future<BackupData> decode(String raw, Directory documents) async {
    final Object? root;
    final List<Transaction> transactions;
    final List<Subscription> subscriptions;
    final List<CustomCompany> companies;
    final Map<String, Object?> settings;
    final files = <String, ({String relativePath, Uint8List bytes})>{};
    var attachmentBytes = 0;
    _checkRaw(raw);

    try {
      root = jsonDecode(raw.replaceFirst('\uFEFF', ''));
      if (root is! Map || root['app'] != appMarker) {
        throw const FormatException('Bu dosya bir Tally yedeği değil.');
      }
      final backupVersion = root['version'] as int;
      if (backupVersion < 1 || backupVersion > version) {
        throw const FormatException(
          'Yedek daha yeni bir sürümden. Önce uygulamayı güncelle.',
        );
      }

      _count((root['transactions'] as List).length, maxTransactions);
      _count((root['subscriptions'] as List).length, maxSubscriptions);
      _count((root['companies'] as List).length, maxCompanies);
      final embedded = root['files'] as Map;
      _count(embedded.length, maxFiles);
      for (final entry in embedded.entries) {
        final key = _required(entry.key);
        final value = entry.value as Map;
        final encoded = value['data'] as String;
        final remaining = maxTotalAttachmentBytes - attachmentBytes;
        final limit = remaining < maxAttachmentBytes
            ? remaining
            : maxAttachmentBytes;
        // Check the encoded size *before* allocating a decoded buffer.
        if (encoded.length > ((limit + 2) ~/ 3) * 4) {
          throw const FormatException('Yedekteki görseller çok büyük.');
        }
        final bytes = base64Decode(encoded);
        if (bytes.length > limit) {
          throw const FormatException('Yedekteki görseller çok büyük.');
        }
        attachmentBytes += bytes.length;
        final name = _imageName(value['name'] as String, bytes);
        // Each file gets its own slot even if two filenames are identical.
        files[key] = (relativePath: '${files.length}/$name', bytes: bytes);
      }

      String? unpack(Object? value) {
        if (value == null) return null;
        final reference = value as String;
        if (reference.startsWith('assets/')) return _assetPath(reference);
        final file = files[reference];
        if (file == null) {
          throw const FormatException('Yedekte eksik görsel başvurusu var.');
        }
        return file.relativePath;
      }

      transactions = [
        for (final m in (root['transactions'] as List).cast<Map>())
          Transaction(
            id: _required(m['id']),
            amount: _amount(m['amount']),
            title: _text(m['title']),
            categoryId: _required(m['categoryId']),
            date: DateTime.parse(m['date'] as String),
            note: _optionalText(m['note']),
            type: TransactionType.values.byName(m['type'] as String),
            companyName: _optionalText(m['companyName']),
            logoLocalPath: unpack(m['logo']),
            rawOcrText: _optionalText(m['rawOcrText']),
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
            categoryId: _required(m['categoryId']),
            companyName: _optionalText(m['companyName']),
            isActive: m['isActive'] as bool,
            lastProcessedDate: m['lastProcessedDate'] == null
                ? null
                : DateTime.parse(m['lastProcessedDate'] as String),
            createdDate: DateTime.parse(m['createdDate'] as String),
            type: TransactionType.values.byName(m['type'] as String),
            installmentCount: (m['installmentCount'] as int?)?.clamp(1, 120),
            installmentsPaid: (m['installmentsPaid'] as int? ?? 0).clamp(
              0,
              121,
            ),
          ),
      ];
      companies = [
        for (final m in (root['companies'] as List).cast<Map>())
          if (unpack(m['logo']) case final String logo)
            CustomCompany(
              name: _required(m['name']),
              logoPath: logo,
              isCustom: m['custom'] != '0',
              originalLogo: m['original'] == null
                  ? null
                  : _assetPath(m['original'] as String),
            ),
      ];
      _count((root['settings'] as Map).length, 64);
      settings = _settings((root['settings'] as Map).cast<String, Object?>());
      if (transactions.map((tx) => tx.id).toSet().length !=
              transactions.length ||
          subscriptions.map((sub) => sub.id).toSet().length !=
              subscriptions.length) {
        throw const FormatException('Yedekte yinelenen kayıt kimliği var.');
      }
    } on FormatException {
      rethrow;
    } catch (_) {
      // Eksik ya da yanlış türde alan.
      throw const FormatException('Yedek dosyası bozuk.');
    }

    if (files.isEmpty) {
      return BackupData(
        transactions: transactions,
        subscriptions: subscriptions,
        companies: companies,
        settings: settings,
      );
    }

    // Only after all input has been validated, write to a fresh private
    // directory. An invalid import never modifies existing attachment files.
    final stage = await documents.createTemp('tally_restore_');
    String? materialized(String? path) =>
        path == null || path.startsWith('assets/')
        ? path
        : '${stage.path}/$path';
    try {
      for (final file in files.values) {
        final target = File('${stage.path}/${file.relativePath}');
        await target.parent.create(recursive: true);
        await target.writeAsBytes(file.bytes, flush: true);
      }
      return BackupData(
        transactions: [
          for (final tx in transactions)
            tx.copyWith(
              logoLocalPath: materialized(tx.logoLocalPath),
              receiptLocalPath: materialized(tx.receiptLocalPath),
            ),
        ],
        subscriptions: subscriptions,
        companies: [
          for (final c in companies)
            CustomCompany(
              name: c.name,
              logoPath: materialized(c.logoPath)!,
              isCustom: c.isCustom,
              originalLogo: c.originalLogo,
            ),
        ],
        settings: settings,
      );
    } catch (_) {
      // Safe: this path was uniquely created by this restore, not user input.
      await stage.delete(recursive: true);
      rethrow;
    }
  }

  static String _baseName(String path) => path.split(RegExp(r'[\\/]')).last;

  /// Yedekteki ad klasör dışına yazamasın.
  static String _safeName(String name) {
    final base = _baseName(name).replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
    if (base.isEmpty || base.startsWith('.') || base.length > 180) {
      throw const FormatException('Yedekte geçersiz dosya adı var.');
    }
    return base;
  }

  static String _assetPath(String path) {
    final parts = path.split('/');
    if (parts.length < 2 ||
        parts.first != 'assets' ||
        path.length > 512 ||
        path.contains(r'\') ||
        parts.any((part) => part.isEmpty || part == '.' || part == '..')) {
      throw const FormatException('Yedekte geçersiz varlık yolu var.');
    }
    return path;
  }

  static String _imageName(String name, Uint8List bytes) {
    final safe = _safeName(name);
    bool starts(List<int> signature, [int offset = 0]) =>
        bytes.length >= offset + signature.length &&
        List.generate(
          signature.length,
          (i) => bytes[i + offset] == signature[i],
        ).every((match) => match);
    // Legacy backups may contain JPEG bytes under a .png logo filename.
    // Derive the extension from the contents rather than the supplied filename.
    final String extension;
    if (starts([137, 80, 78, 71, 13, 10, 26, 10])) {
      extension = 'png';
    } else if (starts([255, 216, 255])) {
      extension = 'jpg';
    } else if (starts(ascii.encode('GIF87a')) ||
        starts(ascii.encode('GIF89a'))) {
      extension = 'gif';
    } else if (starts(ascii.encode('RIFF')) &&
        starts(ascii.encode('WEBP'), 8)) {
      extension = 'webp';
    } else if (starts(ascii.encode('BM'))) {
      extension = 'bmp';
    } else {
      throw const FormatException('Yedekte desteklenmeyen görsel biçimi var.');
    }
    final dot = safe.lastIndexOf('.');
    final stem = dot > 0 ? safe.substring(0, dot) : safe;
    // Avoid Windows device names while preserving custom_/receipts_ prefixes.
    final windowsDevice = RegExp(
      r'^(con|prn|aux|nul|com[1-9]|lpt[1-9])(?:[.]|$)',
      caseSensitive: false,
    );
    return '${windowsDevice.hasMatch(stem) ? "image_$stem" : stem}.$extension';
  }

  static String _text(Object? value) {
    final text = value as String;
    if (text.length > 65536 || utf8.encode(text).length > 262144) {
      throw const FormatException('Yedekteki metin çok uzun.');
    }
    return text;
  }

  static String? _optionalText(Object? value) =>
      value == null ? null : _text(value);

  static Map<String, Object?> _settings(Map<String, Object?> input) {
    const strings = {'currency', 'accent_id', 'user_name'};
    const booleans = {
      'monday_first',
      'dark_mode',
      'keypad_vibration',
      'scan_auto_capture',
      'greeting_prompted',
    };
    final result = <String, Object?>{};
    for (final entry in input.entries) {
      if (strings.contains(entry.key)) {
        result[entry.key] = _text(entry.value);
      } else if (booleans.contains(entry.key)) {
        result[entry.key] = entry.value as bool;
      } else if (entry.key == 'category_budgets') {
        final budgets = entry.value as Map;
        _count(budgets.length, 1000);
        result[entry.key] = {
          for (final e in budgets.entries) _required(e.key): _amount(e.value),
        };
      }
    }
    return result;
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
    if (!amount.isFinite || amount <= 0 || amount > maxAmount) {
      throw const FormatException('Yedekte geçersiz tutar var.');
    }
    return amount;
  }
}
