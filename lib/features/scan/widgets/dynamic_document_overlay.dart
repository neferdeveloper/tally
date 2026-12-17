import 'dart:math';

import 'package:flutter/material.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../utils/document_edge_detector.dart';
import '../utils/receipt_capture_guard.dart';

/// CamScanner / Adobe Scan tarzı kadraj: belge dışı karartılır, köşeler
/// L-braket, neon dolgu ve lazer çizgisi yok.
class DynamicDocumentOverlay extends StatelessWidget {
  final DetectedDocument? detectedDocument;
  final ReceiptFrameStatus? frameStatus;
  final Rect fallbackFrame;
  final bool isProcessing;
  final bool autoCaptureEnabled;
  final bool liveDetection;
  final bool canFocus;

  const DynamicDocumentOverlay({
    super.key,
    required this.detectedDocument,
    this.frameStatus,
    required this.fallbackFrame,
    required this.isProcessing,
    this.autoCaptureEnabled = true,
    this.liveDetection = true,
    this.canFocus = false,
  });

  @override
  Widget build(BuildContext context) {
    if (isProcessing) return const SizedBox.shrink();

    final doc = detectedDocument;
    final status = frameStatus ?? ReceiptFrameStatus.of(doc);
    final hasDocument = liveDetection && status != ReceiptFrameStatus.searching;
    final isStable = liveDetection && status == ReceiptFrameStatus.ready;
    final corners = hasDocument ? doc!.corners : _rectCorners(fallbackFrame);
    final statusText = !liveDetection
        ? 'Belgeyi ortala ve çek'
        : switch (status) {
            ReceiptFrameStatus.searching => 'Belgenin dört köşesini kadraja al',
            ReceiptFrameStatus.clipped =>
              'Biraz uzaklaş · Dört köşe de görünsün',
            ReceiptFrameStatus.tooFar => 'Biraz yaklaş · Yazılar küçük',
            ReceiptFrameStatus.dark => 'Işığı artır veya flaşı aç',
            ReceiptFrameStatus.blurry =>
              canFocus
                  ? 'Netlemek için belgeye dokun'
                  : 'Görüntü bulanık · Sabit tut',
            ReceiptFrameStatus.weakEdges =>
              'Kenarları belirginleştir · Koyu zemin dene',
            ReceiptFrameStatus.moving => 'Sabit tut',
            ReceiptFrameStatus.ready =>
              autoCaptureEnabled
                  ? 'Sabit tut · Otomatik çekim'
                  : 'Hazır · Çekmek için dokun',
          };
    final stroke = isStable
        ? AppColors.scannerReady
        : hasDocument
        ? AppColors.scannerAccent
        : AppColors.scannerOnSurface;

    return Semantics(
      liveRegion: true,
      label: statusText,
      excludeSemantics: true,
      child: Stack(
        children: [
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(
                painter: _ScanFramePainter(
                  corners: corners,
                  stroke: stroke,
                  isLocked: isStable,
                ),
              ),
            ),
          ),
          Positioned(
            left: 10,
            right: 10,
            top: 10,
            child: Center(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: AppColors.scannerBackdrop.withValues(alpha: .90),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  child: Text(
                    statusText,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.footnote(
                      color: stroke,
                    ).copyWith(fontWeight: FontWeight.w600),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  static List<Offset> _rectCorners(Rect rect) => [
    rect.topLeft,
    rect.topRight,
    rect.bottomRight,
    rect.bottomLeft,
  ];
}

class _ScanFramePainter extends CustomPainter {
  final List<Offset> corners;
  final Color stroke;
  final bool isLocked;

  _ScanFramePainter({
    required this.corners,
    required this.stroke,
    required this.isLocked,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (corners.length != 4) return;

    final hole = Path()
      ..moveTo(corners[0].dx, corners[0].dy)
      ..lineTo(corners[1].dx, corners[1].dy)
      ..lineTo(corners[2].dx, corners[2].dy)
      ..lineTo(corners[3].dx, corners[3].dy)
      ..close();

    final dim = Path()
      ..addRect(Offset.zero & size)
      ..addPath(hole, Offset.zero)
      ..fillType = PathFillType.evenOdd;

    canvas.drawPath(
      dim,
      Paint()
        ..color = const Color(0x99000000)
        ..style = PaintingStyle.fill,
    );

    canvas.drawPath(
      hole,
      Paint()
        ..color = stroke.withValues(alpha: isLocked ? 0.95 : 0.55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = isLocked ? 2.0 : 1.25
        ..strokeJoin = StrokeJoin.miter,
    );

    final bracket = Paint()
      ..color = stroke
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.0
      ..strokeCap = StrokeCap.square
      ..strokeJoin = StrokeJoin.miter;

    _bracket(canvas, corners[0], corners[1], corners[3], bracket);
    _bracket(canvas, corners[1], corners[0], corners[2], bracket);
    _bracket(canvas, corners[2], corners[1], corners[3], bracket);
    _bracket(canvas, corners[3], corners[0], corners[2], bracket);
  }

  void _bracket(
    Canvas canvas,
    Offset corner,
    Offset alongA,
    Offset alongB,
    Paint paint,
  ) {
    final a = alongA - corner;
    final b = alongB - corner;
    final la = a.distance;
    final lb = b.distance;
    if (la < 1 || lb < 1) return;
    final len = min(28.0, min(la, lb) * 0.18);
    canvas.drawLine(corner, corner + a * (len / la), paint);
    canvas.drawLine(corner, corner + b * (len / lb), paint);
  }

  @override
  bool shouldRepaint(covariant _ScanFramePainter old) {
    if (old.isLocked != isLocked || old.stroke != stroke) return true;
    if (old.corners.length != corners.length) return true;
    for (var i = 0; i < corners.length; i++) {
      if ((old.corners[i] - corners[i]).distanceSquared > 0.4) return true;
    }
    return false;
  }
}
