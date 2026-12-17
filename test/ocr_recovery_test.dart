import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gelir_gider_takip/features/scan/utils/ocr_image_prep.dart';
import 'package:image/image.dart' as img;

void main() {
  test('ikinci taramadaki yatay kare ayrı işlemde dikey JPEG olur', () async {
    final synthetic = img.Image(width: 80, height: 20);
    final bytes = img.encodePng(synthetic);
    final output = await compute(OcrImagePrep.recoverBytes, bytes);
    expect(output, isNotNull);
    final decoded = img.decodeJpg(output!);
    expect(decoded?.width, 20);
    expect(decoded?.height, 80);
  });

  test('uzun fişin oranı korunur, küçük görüntü büyütülmez', () {
    for (final (height, expected) in [(3900, 2600), (90, 90)]) {
      final bytes = img.encodePng(img.Image(width: 30, height: height));
      final output = OcrImagePrep.recoverBytes(bytes);
      expect(output, isNotNull);
      final decoded = img.decodeJpg(output!);
      expect(decoded?.height, expected);
      expect(decoded?.width, (30 * expected / height).round());
    }
  });

  test('tanınmayan dosya sahte görüntü üretmez', () {
    expect(OcrImagePrep.recoverBytes(Uint8List(64)), isNull);
  });
}
