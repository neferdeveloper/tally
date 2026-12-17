import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:gelir_gider_takip/features/scan/utils/ocr_receipt_layout.dart';
import 'package:gelir_gider_takip/features/scan/utils/receipt_parser.dart';

/// Sahte ML Kit çıktısı: her element gerçek bir kelime kutusu taşır.
TextElement element(String text, double left, double top) {
  final box = Rect.fromLTWH(left, top, text.length * 8.0, 20);
  return TextElement(
    text: text,
    symbols: const [],
    boundingBox: box,
    recognizedLanguages: const [],
    cornerPoints: const [],
    confidence: 0.9,
    angle: 0,
  );
}

TextBlock block(List<TextElement> elements, String text) {
  final top = elements.map((e) => e.boundingBox.top).reduce((a, b) => a < b ? a : b);
  final bottom =
      elements.map((e) => e.boundingBox.bottom).reduce((a, b) => a > b ? a : b);
  final left = elements.map((e) => e.boundingBox.left).reduce((a, b) => a < b ? a : b);
  final right =
      elements.map((e) => e.boundingBox.right).reduce((a, b) => a > b ? a : b);
  final box = Rect.fromLTRB(left, top, right, bottom);
  return TextBlock(
    text: text,
    lines: [
      TextLine(
        text: text,
        elements: elements,
        boundingBox: box,
        recognizedLanguages: const [],
        cornerPoints: const [],
        confidence: 0.9,
        angle: 0,
      ),
    ],
    boundingBox: box,
    recognizedLanguages: const [],
    cornerPoints: const [],
  );
}

RecognizedText twoColumnReceipt() {
  final elements = <TextElement>[
    element('BURGER', 10, 10),
    element('KING', 80, 10),
    element('TARIH', 10, 50),
    element('12.11.2026', 70, 50),
    element('19:26', 200, 50),
    element('WHOPPER', 10, 100),
    element('MENU', 90, 100),
    element('129,00', 300, 100),
    element('PATATES', 10, 140),
    element('39,00', 300, 140),
    element('KOLA', 10, 180),
    element('25,00', 300, 180),
    element('TOPLAM', 10, 220),
    element('193,00', 300, 220),
    element('NAKIT', 10, 260),
    element('200,00', 300, 260),
  ];
  return RecognizedText(
    text: elements.map((e) => e.text).join(' '),
    blocks: [block(elements, 'receipt')],
  );
}

void main() {
  test('iki sütunlu fişte ad ve tutar geometriyle eşleşir', () {
    final layout = OcrReceiptLayout.fromRecognizedText(twoColumnReceipt());
    expect(layout, isNotNull);
    expect(layout!.priceColumnLeft, closeTo(300, 1));

    final whopper = layout.rows.firstWhere(
      (row) => row.name.contains('WHOPPER'),
    );
    expect(whopper.name, 'WHOPPER MENU');
    expect(whopper.amounts, [129.00]);

    final kola = layout.rows.firstWhere((row) => row.name == 'KOLA');
    expect(kola.amounts, [25.00]);

    // Header satırında tutar sütunu yok: ad olarak kalmalı.
    final header = layout.rows.firstWhere((row) => row.name.contains('BURGER'));
    expect(header.amounts, isEmpty);
  });

  test('layout metni ayrıştırıcıya verilince kalem ve toplam doğru çıkar', () {
    final layout = OcrReceiptLayout.fromRecognizedText(twoColumnReceipt())!;
    final parsed = ReceiptParser.parse(layout.text, layout: layout);

    expect(parsed.totalAmount, closeTo(193.00, 0.01));
    expect(parsed.items.length, 3);
    expect(
      parsed.items.map((item) => item.price).reduce((a, b) => a + b),
      closeTo(193.00, 0.01),
    );
    expect(
      parsed.items.any((item) => item.name.contains('WHOPPER')),
      isTrue,
    );
  });

  test('kutu yoksa layout üretilmez, ayrıştırıcı metinle çalışmaya devam eder', () {
    final empty = RecognizedText(text: '', blocks: const []);
    expect(OcrReceiptLayout.fromRecognizedText(empty), isNull);
  });

  test('adet öneki kalemden ayrılır, fiyat çarpılmaz', () {
    final parsed = ReceiptParser.parse('2 x AYRAN 30,00\nTOPLAM 30,00');
    final ayran = parsed.items.firstWhere(
      (item) => item.name.toUpperCase().contains('AYRAN'),
    );
    expect(ayran.price, closeTo(30.00, 0.01));
    expect(ayran.quantity, 2);
  });
}
