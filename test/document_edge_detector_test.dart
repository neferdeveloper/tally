import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:gelir_gider_takip/features/scan/utils/document_edge_detector.dart';

Uint8List scene({
  int width = 120,
  int height = 160,
  int stride = 140,
  Rect paper = const Rect.fromLTWH(30, 20, 60, 120),
  bool clutter = false,
}) {
  final bytes = Uint8List(stride * height)..fillRange(0, stride * height, 30);
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      if (paper.contains(Offset(x.toDouble(), y.toDouble()))) {
        bytes[y * stride + x] = 220;
      }
      if (clutter && x > 2 && x < 13 && y > 3 && y < 14) {
        bytes[y * stride + x] = 255;
      }
      // Simulate printed rows with paper margins joining the component.
      if (paper.deflate(7).contains(Offset(x.toDouble(), y.toDouble())) &&
          y % 12 == 0) {
        bytes[y * stride + x] = 45;
      }
    }
  }
  return bytes;
}

void main() {
  group('Preview coordinate geometry', () {
    test('cover cropping is centered and never clamps cut-off corners', () {
      expect(
        DocumentPreviewGeometry.project(
          const Offset(960, 540),
          const Size(1920, 1080),
          const Size(400, 800),
        ),
        const Offset(200, 400),
      );
      expect(
        DocumentPreviewGeometry.project(
          Offset.zero,
          const Size(1920, 1080),
          const Size(400, 800),
        ).dx,
        closeTo(425, 0.01),
      );
    });
    test(
      'all sensor rotations and front-camera mirror map the center identically',
      () {
        for (final rotation in [0, 90, 180, 270]) {
          for (final mirror in [false, true]) {
            expect(
              DocumentPreviewGeometry.project(
                const Offset(80, 60),
                const Size(160, 120),
                const Size(240, 320),
                rotationDegrees: rotation,
                mirror: mirror,
              ),
              const Offset(120, 160),
            );
          }
        }
      },
    );
  });
  group('Paper detection', () {
    test(
      'follows a narrow receipt despite padded rows, ink and bright clutter',
      () {
        final detector = DocumentEdgeDetector();
        DetectedDocument? doc;
        for (var i = 0; i < 5; i++) {
          doc = detector.detectLuminance(
            bytes: scene(clutter: true),
            width: 120,
            height: 160,
            rowStride: 140,
            viewport: const Size(240, 320),
            rotationDegrees: 0,
          );
        }
        expect(doc, isNotNull);
        expect(doc!.corners.first.dx, closeTo(60, 4));
        expect(doc.corners.first.dy, closeTo(40, 4));
        expect(doc.aspect, closeTo(2, 0.1));
        expect(doc.isStable, isTrue);
      },
    );
    test('landscape sensor rotation produces a tall receipt on screen', () {
      final doc = DocumentEdgeDetector().detectLuminance(
        bytes: scene(
          width: 160,
          height: 120,
          stride: 180,
          paper: const Rect.fromLTWH(20, 30, 120, 60),
        ),
        width: 160,
        height: 120,
        rowStride: 180,
        viewport: const Size(240, 320),
      );
      expect(doc, isNotNull);
      expect(doc!.aspect, closeTo(2, 0.1));
      expect(doc.corners[0].dx, lessThan(doc.corners[1].dx));
      expect(doc.corners[0].dy, lessThan(doc.corners[3].dy));
    });
    test('cut-off paper never becomes ready even after stable frames', () {
      final detector = DocumentEdgeDetector();
      DetectedDocument? doc;
      for (var i = 0; i < 8; i++) {
        doc = detector.detectLuminance(
          bytes: scene(paper: const Rect.fromLTWH(0, 20, 75, 120)),
          width: 120,
          height: 160,
          rowStride: 140,
          viewport: const Size(240, 320),
          rotationDegrees: 0,
        );
      }
      expect(doc, isNotNull);
      expect(doc!.isFullyVisible, isFalse);
      expect(doc.isStable, isFalse);
    });
    test('uniform background, darkness and malformed buffers are rejected', () {
      final detector = DocumentEdgeDetector();
      for (final brightness in [0, 30, 220, 255]) {
        expect(
          detector.detectLuminance(
            bytes: Uint8List(120 * 160)..fillRange(0, 120 * 160, brightness),
            width: 120,
            height: 160,
            rowStride: 120,
            viewport: const Size(240, 320),
          ),
          isNull,
        );
      }
      expect(
        detector.detectLuminance(
          bytes: Uint8List(3),
          width: 120,
          height: 160,
          rowStride: 120,
          viewport: const Size(240, 320),
        ),
        isNull,
      );
    });
    test('movement immediately resets ready state', () {
      final detector = DocumentEdgeDetector();
      for (var i = 0; i < 6; i++) {
        detector.detectLuminance(
          bytes: scene(),
          width: 120,
          height: 160,
          rowStride: 140,
          viewport: const Size(240, 320),
          rotationDegrees: 0,
        );
      }
      final moved = detector.detectLuminance(
        bytes: scene(paper: const Rect.fromLTWH(40, 20, 60, 120)),
        width: 120,
        height: 160,
        rowStride: 140,
        viewport: const Size(240, 320),
        rotationDegrees: 0,
      );
      expect(moved!.isStable, isFalse);
    });
  });
}
