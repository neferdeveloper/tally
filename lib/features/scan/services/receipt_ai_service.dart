import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:image/image.dart' as img;

import '../../../core/utils/currency_formatter.dart';
import '../utils/receipt_parser.dart';

/// AI'nın döndürdüğü tek kalem.
class AiReceiptItem {
  const AiReceiptItem({
    required this.name,
    required this.price,
    this.quantity,
    this.unitPrice,
  });

  final String name;
  final double price;
  final double? quantity;
  final double? unitPrice;
}

/// AI'nın okuduğu alanlar. Her alan bağımsız olarak `null` olabilir.
class AiReceiptFields {
  const AiReceiptFields({
    this.merchant,
    this.date,
    this.total,
    this.vat,
    this.paymentMethod,
    this.receiptNumber,
    this.items = const [],
  });

  final String? merchant;
  final DateTime? date;
  final double? total;
  final double? vat;
  final String? paymentMethod;
  final String? receiptNumber;
  final List<AiReceiptItem> items;
}

/// AI önerisi: alanlar + kullanıcıya gösterilecek insan okunur farklar.
class AiSuggestion {
  const AiSuggestion({
    required this.fields,
    required this.changes,
    required this.confidence,
    required this.model,
  });

  final AiReceiptFields fields;

  /// "Toplam ₺342,75 → ₺348,20" gibi satırlar. Boşsa AI OCR'ı doğruladı.
  final List<String> changes;

  final double confidence;
  final String model;

  bool get hasChanges => changes.isNotEmpty;

  /// AI alanlarını mevcut kayda uygular. Hiçbir alan sessizce değişmez:
  /// kullanıcı [changes] listesini onayladıktan sonra bu çağrılır.
  ParsedReceipt applyTo(ParsedReceipt current) {
    return current.copyWith(
      companyName: fields.merchant ?? current.companyName,
      totalAmount: fields.total ?? current.totalAmount,
      vatAmount: fields.vat ?? current.vatAmount,
      date: _mergeDate(current.date, fields.date),
      paymentMethod: fields.paymentMethod ?? current.paymentMethod,
      receiptNumber: fields.receiptNumber ?? current.receiptNumber,
      items: fields.items.isEmpty
          ? current.items
          : [
              for (final item in fields.items)
                ReceiptItem(
                  name: item.name,
                  price: item.price,
                  quantity: item.quantity,
                ),
            ],
      warnings: [
        ...current.warnings,
        'Fiş bilgileri AI ile düzeltildi; kaydetmeden önce kontrol edin.',
      ],
    );
  }

  /// AI yalnızca gün verdiyse mevcut saat korunur.
  static DateTime? _mergeDate(DateTime? current, DateTime? ai) {
    if (ai == null) return current;
    if (current == null) return ai;
    if (ai.hour == 0 && ai.minute == 0 && current.hour != 0) {
      return DateTime(ai.year, ai.month, ai.day, current.hour, current.minute);
    }
    return ai;
  }
}

class AiScanException implements Exception {
  const AiScanException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Fiş fotoğrafını Gemini'ye gönderip alanları düzelten opsiyonel katman.
///
/// Tasarım kuralları:
/// * **Varsayılan kapalı.** Yalnızca kullanıcı "AI ile düzelt"e bastığında ve
///   ayarlarda anahtar varsa çalışır.
/// * Yalnızca kırpılmış/düzeltilmiş fiş görseli gider, tam kamera karesi değil.
/// * Sonuç asla doğrudan kaydedilmez; alan alan fark gösterilip onay istenir.
/// * Hata, kota veya ağ yokluğunda manuel giriş engellenmez.
abstract final class ReceiptAiService {
  static const String defaultModel = 'gemini-2.5-flash';

  static final Uri _base = Uri(
    scheme: 'https',
    host: 'generativelanguage.googleapis.com',
  );

  /// Görüntüyü göndermeden önce küçültür (uzun kenar ≤ 1024, JPEG q80).
  static Future<Uint8List> prepareImage(Uint8List source) async {
    final prepared = await compute(_prepareImageSync, source);
    return prepared ?? source;
  }

  static Future<AiSuggestion> suggest({
    required Uint8List imageBytes,
    required ParsedReceipt current,
    required String apiKey,
    String model = defaultModel,
    http.Client? client,
    Duration timeout = const Duration(seconds: 22),
  }) async {
    final key = apiKey.trim();
    if (key.isEmpty) {
      throw const AiScanException(
        'AI için API anahtarı yok. Ayarlar > Fiş tarama bölümünden ekleyin.',
      );
    }

    final prepared = await prepareImage(imageBytes);
    final body = jsonEncode(buildRequest(prepared, current));

    final uri = _base.replace(
      path: '/v1beta/models/$model:generateContent',
      queryParameters: {'key': key},
    );

    final ownsClient = client == null;
    final httpClient = client ?? http.Client();
    try {
      final response = await httpClient
          .post(
            uri,
            headers: const {'Content-Type': 'application/json'},
            body: body,
          )
          .timeout(timeout);
      return parseResponse(response.statusCode, response.body, current, model);
    } on AiScanException {
      rethrow;
    } on Exception catch (error) {
      throw AiScanException(_networkMessage(error));
    } finally {
      if (ownsClient) httpClient.close();
    }
  }

  static Map<String, dynamic> buildRequest(
    Uint8List image,
    ParsedReceipt current,
  ) {
    final ocrHint = _ocrHint(current);
    return {
      'contents': [
        {
          'role': 'user',
          'parts': [
            {
              'text':
                  'Bu bir Türk perakende fişi veya faturası fotoğrafı.\n'
                  'Görevin: görüntüde GERÇEKTEN yazan bilgileri çıkarmak.\n'
                  'Kurallar:\n'
                  '- Yalnızca görüntüden oku. Emin olmadığın alanı boş bırak.\n'
                  '- Tutar uydurma; toplam = ödenen tutar (KDV dahil).\n'
                  '- Ürün adlarını fişteki haliyle, Türkçe karakterlerle yaz.\n'
                  '- Tarih YYYY-MM-DD, saat HH:mm biçiminde.\n'
                  '- Adet varsa quantity, birim fiyat varsa unitPrice doldur.\n'
                  '- Para birimi Türk lirası; ondalık ayırıcı virgüldür.\n'
                  'Aşağıdaki OCR metni hatalı olabilir; görüntüyü esas al.\n'
                  '--- OCR ---\n$ocrHint',
            },
            {
              'inline_data': {
                'mime_type': 'image/jpeg',
                'data': base64Encode(image),
              },
            },
          ],
        },
      ],
      'generationConfig': {
        'temperature': 0.1,
        'responseMimeType': 'application/json',
        'responseSchema': _schema,
      },
    };
  }

  static AiSuggestion parseResponse(
    int statusCode,
    String body,
    ParsedReceipt current,
    String model,
  ) {
    if (statusCode != 200) {
      throw AiScanException(_statusMessage(statusCode, body));
    }

    final Map<String, dynamic> envelope;
    try {
      envelope = jsonDecode(body) as Map<String, dynamic>;
    } catch (_) {
      throw const AiScanException('AI yanıtı okunamadı. Tekrar deneyin.');
    }

    final text = _extractText(envelope);
    if (text == null) {
      final blocked = envelope['promptFeedback'] != null;
      throw AiScanException(
        blocked
            ? 'AI bu görüntüyü işleyemedi. Fişin tamamını düz çekip tekrar deneyin.'
            : 'AI boş yanıt döndü. Tekrar deneyin.',
      );
    }

    final Map<String, dynamic> data;
    try {
      data = jsonDecode(text) as Map<String, dynamic>;
    } catch (_) {
      throw const AiScanException(
        'AI yanıtı beklenen biçimde değil. Tekrar deneyin.',
      );
    }

    final fields = _readFields(data);
    if (fields.total == null && fields.items.isEmpty && fields.date == null) {
      throw const AiScanException(
        'AI fişte okunabilir bir tutar bulamadı; alanları elle kontrol edin.',
      );
    }

    final confidence = _clampDouble(data['confidence'], 0, 1) ?? 0.5;
    return AiSuggestion(
      fields: fields,
      changes: _diff(current, fields),
      confidence: confidence,
      model: model,
    );
  }

  // ------------------------------------------------------------------
  // Alan okuma ve doğrulama
  // ------------------------------------------------------------------

  static AiReceiptFields _readFields(Map<String, dynamic> data) {
    final now = DateTime.now();
    final earliest = DateTime(2000);

    final items = <AiReceiptItem>[];
    final rawItems = data['items'];
    if (rawItems is List) {
      for (final raw in rawItems.take(80)) {
        if (raw is! Map) continue;
        final name = _clampText(raw['name'], 80);
        final price = _clampDouble(raw['totalPrice'], 0.01, 1e9);
        if (name == null || price == null) continue;
        items.add(
          AiReceiptItem(
            name: name,
            price: price,
            quantity: _clampDouble(raw['quantity'], 0.01, 9999),
            unitPrice: _clampDouble(raw['unitPrice'], 0.01, 1e9),
          ),
        );
      }
    }

    DateTime? date;
    final rawDate = _clampText(data['date'], 10);
    if (rawDate != null) {
      final parsed = DateTime.tryParse(rawDate);
      if (parsed != null &&
          parsed.isAfter(earliest) &&
          parsed.isBefore(now.add(const Duration(days: 1)))) {
        date = parsed;
      }
    }
    if (date != null) {
      final rawTime = _clampText(data['time'], 5);
      if (rawTime != null) {
        final parts = rawTime.split(RegExp(r'[:.]'));
        if (parts.length >= 2) {
          final hour = int.tryParse(parts[0]);
          final minute = int.tryParse(parts[1]);
          if (hour != null &&
              minute != null &&
              hour >= 0 &&
              hour < 24 &&
              minute >= 0 &&
              minute < 60) {
            date = DateTime(date.year, date.month, date.day, hour, minute);
          }
        }
      }
    }

    return AiReceiptFields(
      merchant: _clampText(data['merchant'], 60),
      date: date,
      total: _clampDouble(data['total'], 0.01, 1e9),
      vat: _clampDouble(data['vat'], 0, 1e9),
      paymentMethod: _clampText(data['paymentMethod'], 24),
      receiptNumber: _clampText(data['receiptNumber'], 24),
      items: items,
    );
  }

  static List<String> _diff(ParsedReceipt current, AiReceiptFields ai) {
    final changes = <String>[];

    if (ai.total != null &&
        (current.totalAmount == null ||
            (current.totalAmount! - ai.total!).abs() > 0.01)) {
      changes.add(
        'Toplam: ${_money(current.totalAmount)} → ${_money(ai.total)}',
      );
    }
    if (ai.merchant != null &&
        _norm(current.companyName) != _norm(ai.merchant)) {
      changes.add(
        'Satıcı: ${current.companyName ?? '—'} → ${ai.merchant}',
      );
    }
    if (ai.date != null && current.date != null) {
      final sameDay = ai.date!.year == current.date!.year &&
          ai.date!.month == current.date!.month &&
          ai.date!.day == current.date!.day;
      if (!sameDay) {
        changes.add('Tarih: ${_shortDate(current.date)} → ${_shortDate(ai.date)}');
      }
    } else if (ai.date != null && current.date == null) {
      changes.add('Tarih: — → ${_shortDate(ai.date)}');
    }
    if (ai.items.isNotEmpty) {
      final differentCount = ai.items.length != current.items.length;
      final differentNames = !differentCount &&
          _itemSignature(ai) !=
              current.items.map((item) => _norm(item.name) ?? '').join('|');
      if (differentCount) {
        changes.add(
          'Kalemler: ${current.items.length} → ${ai.items.length} satır',
        );
      } else if (differentNames) {
        changes.add('Kalem adları yeniden okundu (${ai.items.length} satır)');
      }
    }
    if (ai.receiptNumber != null &&
        ai.receiptNumber != current.receiptNumber &&
        current.receiptNumber == null) {
      changes.add('Fiş no: ${ai.receiptNumber}');
    }
    return changes;
  }

  static String _itemSignature(AiReceiptFields ai) =>
      ai.items.map((item) => _norm(item.name) ?? '').join('|');

  static String? _norm(String? value) {
    if (value == null) return null;
    final folded = value
        .toLowerCase()
        .replaceAll('ı', 'i')
        .replaceAll('ş', 's')
        .replaceAll('ğ', 'g')
        .replaceAll('ü', 'u')
        .replaceAll('ö', 'o')
        .replaceAll('ç', 'c')
        .replaceAll(RegExp(r'[^a-z0-9]+'), ' ')
        .trim();
    return folded.isEmpty ? null : folded;
  }

  static String _money(double? value) =>
      value == null ? '—' : CurrencyFormatter.format(value, symbol: '₺');

  static String _shortDate(DateTime? value) {
    if (value == null) return '—';
    final day = value.day.toString().padLeft(2, '0');
    final month = value.month.toString().padLeft(2, '0');
    final hour = value.hour.toString().padLeft(2, '0');
    final minute = value.minute.toString().padLeft(2, '0');
    return value.hour == 0 && value.minute == 0
        ? '$day.$month.${value.year}'
        : '$day.$month.${value.year} $hour:$minute';
  }

  static String _ocrHint(ParsedReceipt current) {
    final text = current.sanitizedText.isEmpty
        ? current.rawText
        : current.sanitizedText;
    final compact = text.replaceAll(RegExp(r'\n{2,}'), '\n').trim();
    return compact.length <= 1800
        ? compact
        : compact.substring(0, 1800);
  }

  static String? _extractText(Map<String, dynamic> envelope) {
    final candidates = envelope['candidates'];
    if (candidates is! List || candidates.isEmpty) return null;
    final content = candidates.first;
    if (content is! Map) return null;
    final parts = content['content'];
    if (parts is! Map) return null;
    final list = parts['parts'];
    if (list is! List) return null;
    for (final part in list) {
      if (part is! Map) continue;
      final text = part['text'];
      if (text is String && text.trim().isNotEmpty) return text;
    }
    return null;
  }

  static String? _clampText(Object? value, int maxLength) {
    if (value is! String) return null;
    final trimmed = value.trim();
    if (trimmed.isEmpty) return null;
    return trimmed.length <= maxLength
        ? trimmed
        : trimmed.substring(0, maxLength);
  }

  static double? _clampDouble(Object? value, double min, double max) {
    double? parsed;
    if (value is num) {
      parsed = value.toDouble();
    } else if (value is String) {
      parsed = double.tryParse(value.replaceAll(',', '.').replaceAll(' ', ''));
    }
    if (parsed == null || !parsed.isFinite) return null;
    if (parsed < min || parsed > max) return null;
    return double.parse(parsed.toStringAsFixed(2));
  }

  static String _statusMessage(int statusCode, String body) {
    switch (statusCode) {
      case 400:
        return 'AI isteği reddedildi. Anahtar geçerli mi ve model adı doğru mu?';
      case 401:
      case 403:
        return 'AI anahtarı geçersiz veya yetkisiz. Ayarlardan kontrol edin.';
      case 404:
        return 'AI modeli bulunamadı. Ayarlarda farklı bir model deneyin.';
      case 429:
        return 'AI kotası doldu. Bir süre sonra tekrar deneyin.';
      default:
        if (statusCode >= 500) {
          return 'AI servisi şu anda yanıt vermiyor. Sonra tekrar deneyin.';
        }
        return 'AI isteği başarısız ($statusCode).';
    }
  }

  static String _networkMessage(Exception error) {
    if (error is SocketException || error.toString().contains('Timeout')) {
      return 'AI için internet bağlantısı kurulamadı. Çevrimdışı okuma kullanıldı.';
    }
    return 'AI isteği tamamlanamadı. Tekrar deneyin.';
  }

  static const Map<String, dynamic> _schema = {
    'type': 'OBJECT',
    'properties': {
      'merchant': {'type': 'STRING'},
      'date': {'type': 'STRING'},
      'time': {'type': 'STRING'},
      'total': {'type': 'NUMBER'},
      'vat': {'type': 'NUMBER'},
      'paymentMethod': {'type': 'STRING'},
      'receiptNumber': {'type': 'STRING'},
      'items': {
        'type': 'ARRAY',
        'items': {
          'type': 'OBJECT',
          'properties': {
            'name': {'type': 'STRING'},
            'quantity': {'type': 'NUMBER'},
            'unitPrice': {'type': 'NUMBER'},
            'totalPrice': {'type': 'NUMBER'},
          },
          'required': ['name', 'totalPrice'],
          'propertyOrdering': ['name', 'quantity', 'unitPrice', 'totalPrice'],
        },
      },
      'confidence': {'type': 'NUMBER'},
    },
    'required': ['confidence'],
    'propertyOrdering': [
      'merchant',
      'date',
      'time',
      'total',
      'vat',
      'paymentMethod',
      'receiptNumber',
      'items',
      'confidence',
    ],
  };
}

Uint8List? _prepareImageSync(Uint8List source) {
  try {
    var image = img.decodeImage(source);
    if (image == null) return null;
    image = img.bakeOrientation(image);
    final longest = math.max(image.width, image.height);
    if (longest > 1024) {
      final scale = 1024 / longest;
      image = img.copyResize(
        image,
        width: math.max(1, (image.width * scale).round()),
        height: math.max(1, (image.height * scale).round()),
        interpolation: img.Interpolation.average,
      );
    }
    return img.encodeJpg(image, quality: 80);
  } catch (_) {
    return null;
  }
}
