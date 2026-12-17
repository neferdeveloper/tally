import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:gelir_gider_takip/features/scan/utils/document_edge_detector.dart';
import 'package:gelir_gider_takip/features/scan/utils/receipt_rectifier.dart';
import 'package:image/image.dart' as img;

const _w = 320;
const _h = 400;
const _size = Size(320, 400);

// A paper silhouette with a printed line at the true projective midpoint.
Uint8List _scene({
  int left = 100,
  int width = 120,
  int spread = 0,
  int desk = 40,
  int paper = 228,
  bool blank = false,
  bool blurred = false,
}) {
  final bytes = Uint8List(_w * _h)..fillRange(0, _w * _h, desk);
  final k = width / (width + 2 * spread);
  for (var y = 40; y < 360; y++) {
    final fraction = (y - 40) / 320;
    final expansion = (spread * fraction).round();
    final start = (left - expansion).clamp(0, _w);
    final end = (left + width + expansion).clamp(0, _w);
    final v = fraction / (k + fraction * (1 - k));
    for (var x = start; x < end; x++) {
      var gray = paper;
      if (!blank && x > start + 6 && x < end - 6) {
        if (blurred) {
          // Defocused lines with strong local range, but no sharp transition.
          gray -= 10 * (8 - (y % 16 - 8).abs());
        } else if ((v - .5).abs() < .018 ||
            ((v - .5).abs() > .12 && y % 22 < 3)) {
          gray = 15;
        }
      }
      bytes[y * _w + x] = gray;
    }
  }
  return bytes;
}

DetectedDocument? _detect(
  Uint8List bytes, {
  DocumentEdgeDetector? detector,
  int repeats = 5,
  bool mirror = false,
}) {
  detector ??= DocumentEdgeDetector();
  DetectedDocument? result;
  for (var i = 0; i < repeats; i++) {
    result = detector.detectLuminance(
      bytes: bytes,
      width: _w,
      height: _h,
      rowStride: _w,
      viewport: _size,
      rotationDegrees: 0,
      mirror: mirror,
    );
  }
  return result;
}

Uint8List _encode(Uint8List bytes, {bool jpeg = false}) {
  final image = img.Image.fromBytes(
    width: _w,
    height: _h,
    bytes: bytes.buffer,
    numChannels: 1,
  );
  return jpeg
      ? img.encodeJpg(image.convert(numChannels: 3), quality: 96)
      : img.encodePng(image);
}

void main() {
  test('skewed till roll has ordered, supported corners on a pale desk', () {
    final doc = _detect(_scene(spread: 32, desk: 182))!;
    expect(doc.isStable, isTrue);
    expect(doc.confidence, greaterThanOrEqualTo(.75));
    const truth = [
      Offset(100, 40),
      Offset(220, 40),
      Offset(252, 360),
      Offset(68, 360),
    ];
    for (var i = 0; i < 4; i++) {
      expect((doc.corners[i] - truth[i]).distance, lessThan(6));
    }
  });

  test('long printed roll remains capturable at low area coverage', () {
    final bytes = _scene(left: 136, width: 48);
    final doc = _detect(bytes)!;
    expect(doc.aspect, greaterThan(6));
    expect(doc.isStable, isTrue);
    expect(
      DocumentEdgeDetector.detectStatic(
        bytes: bytes,
        width: _w,
        height: _h,
        rowStride: _w,
      ),
      isNotNull,
    );
  });

  test(
    'blank or blurred print never auto-locks despite a crisp silhouette',
    () {
      for (final bytes in [_scene(blank: true), _scene(blurred: true)]) {
        final doc = _detect(bytes)!;
        expect(doc.isSharp, isFalse);
        expect(doc.isStable, isFalse);
        expect(doc.confidence, lessThan(.75));
      }
    },
  );

  test('underexposure blocks capture and resets the stability run', () {
    final detector = DocumentEdgeDetector();
    expect(_detect(_scene(), detector: detector)!.isStable, isTrue);
    final dim = _detect(_scene(paper: 100, desk: 18), detector: detector)!;
    expect(dim.isBrightEnough, isFalse);
    expect(dim.isStable, isFalse);
    expect(
      _detect(_scene(), detector: detector, repeats: 1)!.isStable,
      isFalse,
    );
  });

  test('cumulative drift and a mirror change both invalidate auto-lock', () {
    final detector = DocumentEdgeDetector();
    for (var i = 0; i < 10; i++) {
      final doc = _detect(
        _scene(left: 88 + i * 4),
        detector: detector,
        repeats: 1,
      );
      expect(doc!.isStable, isFalse);
    }
    expect(_detect(_scene(), detector: detector)!.isStable, isTrue);
    final mirrored = _detect(
      _scene(),
      detector: detector,
      repeats: 1,
      mirror: true,
    );
    expect(mirrored!.isStable, isFalse);
  });

  test(
    'BGRA honors row padding, rejects overlapping rows and truncated channels',
    () {
      const stride = _w * 4 + 28;
      final plane = Uint8List(stride * _h);
      final bytes = _scene();
      for (var y = 0; y < _h; y++) {
        for (var x = 0; x < _w; x++) {
          final offset = y * stride + x * 4;
          plane.fillRange(offset, offset + 3, bytes[y * _w + x]);
          plane[offset + 3] = 255;
        }
      }
      DetectedDocument? read(int rowStride, int pixelStride) =>
          DocumentEdgeDetector.detectStatic(
            bytes: plane,
            width: _w,
            height: _h,
            rowStride: rowStride,
            pixelStride: pixelStride,
            isBgra: true,
          );
      expect(read(stride, 4), isNotNull);
      expect(read(_w, 4), isNull);
      expect(read(stride, 1), isNull);
    },
  );

  test('equally prominent receipts do not select the wrong sheet', () {
    final a = _scene(left: 20, width: 100);
    final b = _scene(left: 200, width: 100);
    for (var y = 0; y < _h; y++) {
      final start = y * _w + _w ~/ 2;
      a.setRange(start, (y + 1) * _w, b, start);
    }
    expect(_detect(a), isNull);
  });

  test(
    'true perspective midpoint is restored without upscaling a tiny source',
    () {
      for (final jpeg in [true, false]) {
        final encoded = _encode(_scene(spread: 32), jpeg: jpeg);
        final output = ReceiptRectifier.rectifyBytes(encoded)!;
        expect(output.width, inInclusiveRange(145, 165));
        expect(output.height, inInclusiveRange(310, 335));
        final result = img.decodeJpg(output.bytes)!;
        final x = output.width ~/ 2;
        final y = output.height ~/ 2;
        // A mere bilinear quad blend puts this line near 40%, not 50%.
        expect(result.getPixel(x, y).luminance, lessThan(70));
        expect(result.getPixel(x, y + 15).luminance, greaterThan(190));
      }
    },
  );

  test('blank, clipped and corrupt images fall back to original', () {
    for (final input in [
      _encode(_scene(blank: true)),
      _encode(_scene(left: 0)),
      Uint8List(5),
    ]) {
      expect(ReceiptRectifier.rectifyBytes(input), isNull);
    }
  });

  test('unsafe quads rejected and long output bounded without distortion', () {
    const quad = [
      Offset(10, 10),
      Offset(510, 10),
      Offset(510, 4010),
      Offset(10, 4010),
    ];
    final size = RectifyGeometry.targetSize(quad)!;
    expect(
      size.$1 * size.$2,
      lessThanOrEqualTo(ReceiptRectifier.maxOutputPixels),
    );
    expect(size.$2 / size.$1, closeTo(8, .02));
    expect(RectifyGeometry.isUsable(quad, 500, 4200), isFalse);
    expect(
      RectifyGeometry.isUsable([quad[0], quad[1], quad[3], quad[2]], 580, 4200),
      isFalse,
    );
    expect(
      RectifyGeometry.isUsable(
        [const Offset(double.nan, 0), ...quad.skip(1)],
        580,
        4200,
      ),
      isFalse,
    );
  });
}
