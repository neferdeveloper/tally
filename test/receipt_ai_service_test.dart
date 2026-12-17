import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:gelir_gider_takip/features/scan/services/receipt_ai_service.dart';
import 'package:gelir_gider_takip/features/scan/utils/receipt_parser.dart';

ParsedReceipt sampleReceipt() => ParsedReceipt(
  totalAmount: 342.75,
  date: DateTime(2026, 11, 12, 19, 26),
  companyName: 'BURGER KING',
  items: const [ReceiptItem(name: 'WHOPPER', price: 342.75)],
  rawText: 'BURGER KING\nWHOPPER 342,75\nTOPLAM 342,75',
);

String envelope(Map<String, dynamic> data) => jsonEncode({
  'candidates': [
    {
      'content': {
        'parts': [
          {'text': jsonEncode(data)},
        ],
      },
    },
  ],
});

void main() {
  test('API anahtarı yoksa istek atılmadan hata verir', () async {
    expect(
      () => ReceiptAiService.suggest(
        imageBytes: Uint8List(4),
        current: sampleReceipt(),
        apiKey: '   ',
      ),
      throwsA(isA<AiScanException>()),
    );
  });

  test('geçerli yanıt alanlara ve farklara dönüşür', () async {
    final client = MockClient((request) async {
      expect(request.url.queryParameters['key'], 'test-key');
      return http.Response(
        envelope({
          'merchant': 'Burger King',
          'date': '2026-11-12',
          'time': '19:26',
          'total': 348.20,
          'items': [
            {'name': 'WHOPPER MENÜ', 'quantity': 1, 'totalPrice': 348.20},
          ],
          'confidence': 0.82,
        }),
        200,
        headers: {'content-type': 'application/json'},
      );
    });

    final suggestion = await ReceiptAiService.suggest(
      imageBytes: Uint8List.fromList([1, 2, 3]),
      current: sampleReceipt(),
      apiKey: 'test-key',
      client: client,
    );

    expect(suggestion.fields.total, 348.20);
    expect(suggestion.fields.merchant, 'Burger King');
    expect(suggestion.changes, isNotEmpty);
    expect(suggestion.changes.first, contains('342,75'));
    expect(suggestion.changes.first, contains('348,20'));

    final applied = suggestion.applyTo(sampleReceipt());
    expect(applied.totalAmount, 348.20);
    expect(applied.companyName, 'Burger King');
    expect(applied.items.single.name, 'WHOPPER MENÜ');
  });

  test('429 kotası anlaşılır mesaja çevrilir', () async {
    final client = MockClient((_) async => http.Response('{}', 429));
    expect(
      () => ReceiptAiService.suggest(
        imageBytes: Uint8List(4),
        current: sampleReceipt(),
        apiKey: 'k',
        client: client,
      ),
      throwsA(
        isA<AiScanException>().having(
          (e) => e.message,
          'message',
          contains('kota'),
        ),
      ),
    );
  });

  test('bozuk JSON güvenli biçimde reddedilir', () async {
    final client = MockClient((_) async => http.Response('not json', 200));
    expect(
      () => ReceiptAiService.suggest(
        imageBytes: Uint8List(4),
        current: sampleReceipt(),
        apiKey: 'k',
        client: client,
      ),
      throwsA(isA<AiScanException>()),
    );
  });

  test('şema dışı tutar (negatif / aşırı) alanı null bırakır', () async {
    final client = MockClient(
      (_) async => http.Response(
        envelope({
          'total': -5,
          'vat': 1e12,
          'date': '1899-01-01',
          'items': [],
          'confidence': 0.4,
        }),
        200,
      ),
    );

    await expectLater(
      ReceiptAiService.suggest(
        imageBytes: Uint8List(4),
        current: sampleReceipt(),
        apiKey: 'k',
        client: client,
      ),
      throwsA(isA<AiScanException>()),
    );
  });

  test('AI mevcut değeri sessizce değiştirmez: fark listesi boşsa uygulanmaz', () async {
    final client = MockClient(
      (_) async => http.Response(
        envelope({
          'merchant': 'BURGER KING',
          'date': '2026-11-12',
          'time': '19:26',
          'total': 342.75,
          'items': [
            {'name': 'WHOPPER', 'totalPrice': 342.75},
          ],
          'confidence': 0.9,
        }),
        200,
      ),
    );

    final suggestion = await ReceiptAiService.suggest(
      imageBytes: Uint8List(4),
      current: sampleReceipt(),
      apiKey: 'k',
      client: client,
    );
    expect(suggestion.hasChanges, isFalse);
  });

  test('istek gövdesi JSON şeması ve görsel içerir', () {
    final request = ReceiptAiService.buildRequest(
      Uint8List.fromList([9, 9, 9]),
      sampleReceipt(),
    );
    final parts =
        (request['contents'] as List).first['parts'] as List<dynamic>;
    expect(parts.length, 2);
    expect((parts[0] as Map)['text'], contains('OCR'));
    expect(((parts[1] as Map)['inline_data'] as Map)['mime_type'], 'image/jpeg');
    final config = request['generationConfig'] as Map;
    expect(config['responseMimeType'], 'application/json');
    expect(config['responseSchema'], isNotNull);
  });
}
