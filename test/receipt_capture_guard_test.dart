import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gelir_gider_takip/features/scan/utils/document_edge_detector.dart';
import 'package:gelir_gider_takip/features/scan/utils/receipt_capture_guard.dart';
import 'package:gelir_gider_takip/features/scan/views/scan_view.dart';
import 'package:gelir_gider_takip/features/scan/widgets/dynamic_document_overlay.dart';

DetectedDocument _document({
  bool sharp = true,
  bool bright = true,
  bool stable = true,
  bool visible = true,
  double confidence = .9,
  Rect footprint = const Rect.fromLTWH(40, 32, 152, 312),
}) => DetectedDocument(
  corners: [
    footprint.topLeft,
    footprint.topRight,
    footprint.bottomRight,
    footprint.bottomLeft,
  ],
  isStable: stable,
  isFullyVisible: visible,
  isSharp: sharp,
  isBrightEnough: bright,
  confidence: confidence,
);

void main() {
  const ready = ReceiptFrameStatus.ready;

  testWidgets(
    'camera fallback actions are visible and tappable below the header',
    (tester) async {
      tester.view.physicalSize = const Size(320, 600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/camera'),
        (call) async => call.method == 'availableCameras' ? <Object>[] : null,
      );
      await tester.pumpWidget(const MaterialApp(home: ScanView()));
      await tester.pumpAndSettle();
      final title = find.text('Fiş veya fatura tara');
      for (final label in ['Galeriden seç', 'Kenar kırp', 'PDF yükle']) {
        final action = find.text(label);
        await tester.ensureVisible(action);
        await tester.pumpAndSettle();
        expect(action.hitTestable(), findsOneWidget);
        expect(
          tester.getTopLeft(action).dy,
          greaterThan(tester.getBottomLeft(title).dy),
        );
      }
      expect(tester.takeException(), isNull);
    },
  );

  test('the frame and the shutter share the same quality decision', () {
    expect(ReceiptFrameStatus.of(null), ReceiptFrameStatus.searching);
    expect(
      ReceiptFrameStatus.of(_document(visible: false)),
      ReceiptFrameStatus.clipped,
    );
    expect(
      ReceiptFrameStatus.of(_document(bright: false)),
      ReceiptFrameStatus.dark,
    );
    expect(
      ReceiptFrameStatus.of(_document(sharp: false)),
      ReceiptFrameStatus.blurry,
    );
    expect(
      ReceiptFrameStatus.of(_document(stable: false)),
      ReceiptFrameStatus.moving,
    );
    expect(
      ReceiptFrameStatus.of(_document(confidence: .749)),
      ReceiptFrameStatus.weakEdges,
    );
    expect(
      ReceiptFrameStatus.of(_document(confidence: double.nan)),
      ReceiptFrameStatus.weakEdges,
    );
    expect(ReceiptFrameStatus.of(_document(confidence: .75)), ready);
  });

  test('shutter waits for a closer receipt, including narrow till rolls', () {
    const preview = Size(311, 552);
    const far = Rect.fromLTWH(117, 222, 78, 110);
    const close = Rect.fromLTWH(80, 125, 150, 310);
    const roll = Rect.fromLTWH(129, 86, 50, 380);
    const tooNarrow = Rect.fromLTWH(135, 86, 39, 380);
    final guard = ReceiptCaptureGuard();
    ReceiptFrameStatus status(Rect box) =>
        ReceiptFrameStatus.of(_document(footprint: box), viewport: preview);

    // Approximate the actual emulator pre-capture geometry (311 × 552).
    expect(status(far), ReceiptFrameStatus.tooFar);
    for (var ms = 0; ms <= 1500; ms += 150) {
      expect(guard.submit(status(far), ms, enabled: true), isFalse);
    }
    expect(guard.progress, 0);
    for (var ms = 1650; ms < 2250; ms += 150) {
      expect(guard.submit(status(close), ms, enabled: true), isFalse);
    }
    expect(guard.submit(status(close), 2250, enabled: true), isTrue);

    expect(status(roll), ready);
    expect(status(tooNarrow), ReceiptFrameStatus.tooFar);
    expect(
      ReceiptFrameStatus.of(
        _document(footprint: const Rect.fromLTWH(80, 130, 330, 54)),
        viewport: const Size(552, 311),
      ),
      ready,
    );
  });

  test('requires elapsed time AND distinct real samples; fires only once', () {
    final guard = ReceiptCaptureGuard();
    bool sample(int ms) => guard.submit(ready, ms, enabled: true);
    for (final ms in [0, 300, 300, 600]) {
      expect(sample(ms), isFalse);
    }
    expect(guard.progress, lessThan(1));
    expect(sample(750), isTrue);
    expect(guard.progress, 1);
    expect(sample(900), isFalse);
    guard.reset();
    for (final ms in [1000, 1130, 1260, 1390, 1520]) {
      expect(sample(ms), isFalse);
    }
    expect(sample(1650), isTrue);
  });

  test(
    'lost / stale frames, time reversal and manual mode discard the hold',
    () {
      for (final status in ReceiptFrameStatus.values) {
        final guard = ReceiptCaptureGuard();
        bool sample(int ms) => guard.submit(ready, ms, enabled: true);
        for (final ms in [0, 160, 320, 480]) {
          expect(sample(ms), isFalse);
        }
        expect(guard.progress, closeTo(.8, .01));
        expect(guard.submit(status, 630, enabled: status != ready), isFalse);
        expect(guard.progress, 0);
        for (final ms in [770, 920, 1070, 1220, 1800, 1950, 2100, 2250, 2000]) {
          expect(sample(ms), isFalse);
        }
        expect(guard.progress, 0);
      }
    },
  );

  test(
    'rotated, padded Y-plane: interrupting the hold requires a fresh run',
    () {
      final detector = DocumentEdgeDetector();
      final guard = ReceiptCaptureGuard();
      const stride = 416;
      final empty = Uint8List(stride * 320)..fillRange(0, stride * 320, 32);
      final frame = Uint8List.fromList(empty);
      for (var y = 100; y < 220; y++) {
        for (var x = 40; x < 360; x++) {
          final print = y > 106 && y < 214 && x % 22 < 3;
          frame[y * stride + x] = print ? 24 : 228;
        }
      }
      var now = 0;
      bool sample(Uint8List bytes) {
        now += 150;
        final doc = detector.detectLuminance(
          bytes: bytes,
          width: 400,
          height: 320,
          rowStride: stride,
          viewport: const Size(240, 300),
          rotationDegrees: 90,
        );
        return guard.submit(
          ReceiptFrameStatus.of(doc, viewport: const Size(240, 300)),
          now,
          enabled: true,
        );
      }

      for (var i = 0; i < 8; i++) {
        expect(sample(frame), isFalse);
      }
      expect(guard.progress, greaterThan(0));
      expect(sample(empty), isFalse);
      expect(guard.progress, 0);
      var shots = 0;
      for (var i = 0; i < 14; i++) {
        if (sample(frame)) shots++;
      }
      expect(shots, 1);
    },
  );

  testWidgets('compact overlay explains what to fix without promising a shot', (
    tester,
  ) async {
    Future<void> render(
      DetectedDocument doc, {
      bool live = true,
      ReceiptFrameStatus? frameStatus,
    }) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Center(
            child: SizedBox(
              width: 232,
              height: 376,
              child: DynamicDocumentOverlay(
                detectedDocument: doc,
                frameStatus: frameStatus,
                fallbackFrame: const Rect.fromLTWH(40, 32, 152, 312),
                isProcessing: false,
                liveDetection: live,
                canFocus: true,
              ),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(find.textContaining('Otomatik çekim'), findsNothing);
    }

    await render(_document(sharp: false));
    expect(find.text('Netlemek için belgeye dokun'), findsOneWidget);
    await render(_document(bright: false));
    expect(find.textContaining('Işığı artır'), findsOneWidget);
    await render(_document(visible: false));
    expect(find.textContaining('Biraz uzaklaş'), findsOneWidget);
    await render(_document(), frameStatus: ReceiptFrameStatus.tooFar);
    expect(find.textContaining('Biraz yaklaş'), findsOneWidget);

    await render(_document(), live: false);
    expect(find.text('Belgeyi ortala ve çek'), findsOneWidget);
  });
}
