import 'dart:math' as math;
import 'dart:ui' show Size;

import 'document_edge_detector.dart';

/// A single quality decision drives both the frame colour and the shutter.
enum ReceiptFrameStatus {
  searching,
  clipped,
  tooFar,
  dark,
  blurry,
  weakEdges,
  moving,
  ready;

  static ReceiptFrameStatus of(DetectedDocument? doc, {Size? viewport}) {
    if (doc == null ||
        doc.corners.length != 4 ||
        doc.corners.any((p) => !p.isFinite)) {
      return searching;
    }
    if (!doc.isFullyVisible) return clipped;
    if (viewport != null && !_fillsEnoughOfPreview(doc, viewport)) {
      return tooFar;
    }
    if (!doc.isBrightEnough) return dark;
    if (!doc.isSharp) return blurry;
    if (!doc.confidence.isFinite || doc.confidence < .75) return weakEdges;
    return doc.isStable ? ready : moving;
  }

  static bool _fillsEnoughOfPreview(DetectedDocument doc, Size viewport) {
    if (!viewport.isFinite || viewport.isEmpty) return false;
    final p = doc.corners;
    final a = (p[0] - p[1]).distance;
    final b = (p[1] - p[2]).distance;
    final c = (p[2] - p[3]).distance;
    final d = (p[3] - p[0]).distance;
    final wide = a + c >= b + d;
    final shortEdge = wide ? math.min(b, d) : math.min(a, c);
    final longEdge = wide ? math.min(a, c) : math.min(b, d);
    if (shortEdge < viewport.shortestSide * .14) return false;

    // Compare to the best fit of this document's shape, not to total
    // image area: a long, skinny till roll should still auto-capture.
    // Average opposite sides for the aspect, but require the narrower
    // end of a perspective-skewed sheet to be large enough.
    final aspect = wide ? (a + c) / (b + d) : (b + d) / (a + c);
    final fittedLongEdge = math.min(
      viewport.longestSide,
      viewport.shortestSide * aspect,
    );
    return longEdge >= fittedLongEdge * .48;
  }
}

/// Elapsed time alone must never trigger a photograph. Only a *new* usable
/// frame can finish the countdown. Callers use monotonic time (Stopwatch).
class ReceiptCaptureGuard {
  static const maxGapMs = 350;
  static const _holdMs = 600;
  static const _minimumFrames = 4;

  int? _first;
  int? _last;
  int _count = 0;
  bool _fired = false;

  double get progress {
    if (_count == 0) return 0;
    if (_fired) return 1;
    return ((_last! - _first!) / _holdMs).clamp(0.0, .95);
  }

  void reset() {
    _first = _last = null;
    _count = 0;
    _fired = false;
  }

  bool submit(ReceiptFrameStatus status, int nowMs, {required bool enabled}) {
    if (!enabled || status != ReceiptFrameStatus.ready) {
      reset();
      return false;
    }
    if (_fired) return false;
    final last = _last;
    if (last != null) {
      if (last == nowMs) return false;
      if (nowMs < last || nowMs - last > maxGapMs) reset();
    }
    _first ??= nowMs;
    _last = nowMs;
    _count++;
    _fired = _count >= _minimumFrames && nowMs - _first! >= _holdMs;
    return _fired;
  }
}
