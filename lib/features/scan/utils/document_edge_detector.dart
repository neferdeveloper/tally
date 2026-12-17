import 'dart:math';
import 'dart:typed_data';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';

class DetectedDocument {
  /// Clockwise preview coordinates, starting at the top left corner.
  final List<Offset> corners;
  final bool isStable;
  final double confidence;
  final double aspect;
  final bool isFullyVisible;

  /// Measured *inside* the sheet, independently of the outer contour.
  final bool isSharp;
  final bool isBrightEnough;

  const DetectedDocument({
    required this.corners,
    required this.isStable,
    required this.confidence,
    this.aspect = 1.6,
    this.isFullyVisible = true,
    this.isSharp = true,
    this.isBrightEnough = true,
  });
}

/// The same rotation and centered BoxFit.cover transform as CameraPreview.
/// Coordinates are not clamped: a cut-off receipt must not appear ready.
abstract final class DocumentPreviewGeometry {
  static Size rotatedSize(Size sensor, int rotationDegrees) =>
      rotationDegrees % 180 == 0 ? sensor : Size(sensor.height, sensor.width);

  static Offset project(
    Offset point,
    Size sensor,
    Size viewport, {
    int rotationDegrees = 90,
    bool mirror = false,
  }) {
    final rotated = switch (rotationDegrees % 360) {
      90 => Offset(sensor.height - point.dy, point.dx),
      180 => Offset(sensor.width - point.dx, sensor.height - point.dy),
      270 => Offset(point.dy, sensor.width - point.dx),
      _ => point,
    };
    final size = rotatedSize(sensor, rotationDegrees);
    final scale = max(
      viewport.width / size.width,
      viewport.height / size.height,
    );
    final x = mirror ? size.width - rotated.dx : rotated.dx;
    return Offset(
      x * scale + (viewport.width - size.width * scale) / 2,
      rotated.dy * scale + (viewport.height - size.height * scale) / 2,
    );
  }
}

/// Adaptive segmentation, connected components, a convex paper outline and a
/// paper-vs-background verification step.
///
/// This is geometric detection, not a newly trained ML model. The verification
/// step is what keeps a white table, a window or a notebook page from being
/// reported as a receipt: the candidate outline must be measurably brighter
/// than the ring of pixels directly outside it, and that brightness step must
/// sit on the outline itself.
class DocumentEdgeDetector {
  List<Offset>? _smoothed;
  List<Offset>? _previous;
  List<Offset>? _anchor;
  (Size, int, int, int, bool)? _geometry;
  int _stableFrames = 0;

  void reset() {
    _smoothed = null;
    _previous = null;
    _anchor = null;
    _stableFrames = 0;
  }

  DetectedDocument? detect(
    CameraImage image,
    Size viewport, {
    int rotationDegrees = 90,
    bool mirror = false,
  }) {
    if (image.planes.isEmpty) return _reject();
    final plane = image.planes.first;
    return detectLuminance(
      bytes: plane.bytes,
      width: image.width,
      height: image.height,
      rowStride: plane.bytesPerRow,
      pixelStride:
          plane.bytesPerPixel ??
          (image.format.group == ImageFormatGroup.bgra8888 ? 4 : 1),
      isBgra: image.format.group == ImageFormatGroup.bgra8888,
      viewport: viewport,
      rotationDegrees: rotationDegrees,
      mirror: mirror,
    );
  }

  /// Accepts a strided Y plane or BGRA buffer for camera-independent tests.
  DetectedDocument? detectLuminance({
    required Uint8List bytes,
    required int width,
    required int height,
    required int rowStride,
    required Size viewport,
    int pixelStride = 1,
    bool isBgra = false,
    int rotationDegrees = 90,
    bool mirror = false,
  }) {
    if (!viewport.isFinite || viewport.isEmpty || rotationDegrees % 90 != 0) {
      return _reject();
    }
    final geometry = (viewport, width, height, rotationDegrees, mirror);
    if (_geometry != geometry) {
      reset();
      _geometry = geometry;
    }

    final grid = _segment(
      bytes: bytes,
      width: width,
      height: height,
      rowStride: rowStride,
      pixelStride: pixelStride,
      isBgra: isBgra,
    );
    if (grid == null) {
      return _reject();
    }
    final best = grid.best;
    if (best == null) {
      return _reject();
    }

    final sensor = Size(width.toDouble(), height.toDouble());
    final projected = best.quad
        .map(
          (point) => DocumentPreviewGeometry.project(
            grid.toSensor(point),
            sensor,
            viewport,
            rotationDegrees: rotationDegrees,
            mirror: mirror,
          ),
        )
        .toList();
    final ordered = _order(projected);
    final top = (ordered[1] - ordered[0]).distance;
    final bottom = (ordered[2] - ordered[3]).distance;
    final left = (ordered[3] - ordered[0]).distance;
    final right = (ordered[2] - ordered[1]).distance;
    if (min(top, bottom) < viewport.width * 0.12 ||
        min(left, right) < viewport.height * 0.08 ||
        min(top, bottom) / max(top, bottom) < 0.45 ||
        min(left, right) / max(left, right) < 0.45) {
      return _reject();
    }
    final visible = (Offset.zero & viewport).deflate(8);
    final fullyVisible = grid.hasBorder && ordered.every(visible.contains);
    final movement = _drift(ordered, _previous);
    final tolerance = viewport.shortestSide * 0.018;
    final good = fullyVisible && grid.confidence >= .75;
    // Bound drift across the entire run, not just between neighbors.
    if (!good ||
        movement >= tolerance ||
        _drift(ordered, _anchor) > tolerance * 1.4) {
      _anchor = good ? ordered : null;
      _stableFrames = 0;
    } else {
      _stableFrames++;
    }
    _smoothed = _smoothed == null || movement > viewport.shortestSide * 0.16
        ? ordered
        : [
            for (var i = 0; i < 4; i++)
              Offset.lerp(_smoothed![i], ordered[i], 0.45)!,
          ];
    _previous = ordered;
    return DetectedDocument(
      corners: List.unmodifiable(_smoothed!),
      isStable: _stableFrames >= 4,
      confidence: grid.confidence,
      isSharp: grid.isSharp,
      isBrightEnough: grid.isBrightEnough,
      aspect: (left + right) / max(top + bottom, 1),
      isFullyVisible: fullyVisible,
    );
  }

  static double _drift(List<Offset> current, List<Offset>? previous) {
    if (previous == null) return double.infinity;
    var furthest = 0.0;
    for (var i = 0; i < 4; i++) {
      furthest = max(furthest, (current[i] - previous[i]).distance);
    }
    return furthest;
  }

  /// Single-frame detection in **source pixel coordinates**.
  ///
  /// Used after the shutter fires: the captured still is analysed on its own,
  /// so no preview projection, smoothing or stability gating is involved. A
  /// `null` result means "no confident document", and the caller must fall back
  /// to the full frame.
  static DetectedDocument? detectStatic({
    required Uint8List bytes,
    required int width,
    required int height,
    required int rowStride,
    int pixelStride = 1,
    bool isBgra = false,
  }) {
    final grid = _segment(
      bytes: bytes,
      width: width,
      height: height,
      rowStride: rowStride,
      pixelStride: pixelStride,
      isBgra: isBgra,
    );
    final best = grid?.best;
    if (grid == null ||
        best == null ||
        !grid.hasBorder ||
        grid.confidence < .75) {
      return null;
    }
    final ordered = _order(best.quad.map(grid.toSensor).toList());
    final top = (ordered[1] - ordered[0]).distance;
    final bottom = (ordered[2] - ordered[3]).distance;
    final left = (ordered[3] - ordered[0]).distance;
    final right = (ordered[2] - ordered[1]).distance;
    if (min(top, bottom) < width * 0.10 ||
        min(left, right) < height * 0.06 ||
        min(top, bottom) / max(top, bottom) < 0.40 ||
        min(left, right) / max(left, right) < 0.40) {
      return null;
    }
    final area = _area(ordered) / (width * height);
    // Accept long till rolls when they span most of the image.
    final coverage = max(left + right, top + bottom) / (2 * max(width, height));
    if (area < 0.09 || (area < .18 && coverage < .68)) return null;
    final bounds = Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble());
    return DetectedDocument(
      corners: List.unmodifiable(ordered),
      isStable: true,
      confidence: grid.confidence,
      aspect: (left + right) / max(top + bottom, 1),
      isFullyVisible: ordered.every((p) => bounds.deflate(2).contains(p)),
    );
  }

  DetectedDocument? _reject() {
    reset();
    return null;
  }

  // ---------------------------------------------------------------------
  // Segmentation
  // ---------------------------------------------------------------------

  static _Grid? _segment({
    required Uint8List bytes,
    required int width,
    required int height,
    required int rowStride,
    required int pixelStride,
    required bool isBgra,
  }) {
    final channels = isBgra ? 3 : 1;
    if (width < 8 ||
        height < 8 ||
        pixelStride < channels ||
        rowStride < (width - 1) * pixelStride + channels ||
        bytes.length <
            (height - 1) * rowStride + (width - 1) * pixelStride + channels) {
      return null;
    }
    int luma(int index) => isBgra
        ? (29 * bytes[index] +
                  150 * bytes[index + 1] +
                  77 * bytes[index + 2]) >>
              8
        : bytes[index];

    final cols = max(24, (120 * width / max(width, height)).round());
    final rows = max(24, (120 * height / max(width, height)).round());
    final luminance = Uint8List(cols * rows);
    final histogram = List<int>.filled(256, 0);
    for (var y = 0; y < rows; y++) {
      final sy = min(height - 1, ((y + 0.5) * height / rows).floor());
      for (var x = 0; x < cols; x++) {
        final sx = min(width - 1, ((x + 0.5) * width / cols).floor());
        final index = sy * rowStride + sx * pixelStride;
        final value = luma(index);
        luminance[y * cols + x] = value;
        histogram[value]++;
      }
    }
    var threshold = _threshold(histogram, luminance.length);
    // On a pale desk Otsu may separate only the dark print. Exclude that
    // low tail and try to separate the paper from the desk instead.
    if (threshold != null) {
      final background = histogram
          .take(threshold + 1)
          .fold<int>(0, (a, b) => a + b);
      if (background < luminance.length * .15) {
        histogram.fillRange(0, threshold + 1, 0);
        threshold =
            _threshold(histogram, luminance.length - background) ?? threshold;
      }
    }
    if (threshold == null) {
      return null;
    }

    final grid = _Grid(
      luminance: luminance,
      cols: cols,
      rows: rows,
      width: width,
      height: height,
    );

    final visited = Uint8List(luminance.length);
    final candidates = <_PaperCandidate>[];
    for (var start = 0; start < luminance.length; start++) {
      if (visited[start] != 0 || luminance[start] <= threshold) continue;
      final queue = <int>[start];
      visited[start] = 1;
      final boundary = <Offset>[];
      for (var cursor = 0; cursor < queue.length; cursor++) {
        final index = queue[cursor];
        final x = index % cols;
        final y = index ~/ cols;
        var edge = x == 0 || y == 0 || x == cols - 1 || y == rows - 1;
        for (final delta in const [(-1, 0), (1, 0), (0, -1), (0, 1)]) {
          final nx = x + delta.$1;
          final ny = y + delta.$2;
          if (nx < 0 || ny < 0 || nx >= cols || ny >= rows) continue;
          final next = ny * cols + nx;
          if (luminance[next] <= threshold) {
            edge = true;
          } else if (visited[next] == 0) {
            visited[next] = 1;
            queue.add(next);
          }
        }
        if (edge) boundary.add(Offset(x + 0.5, y + 0.5));
      }
      if (queue.length < luminance.length * 0.035) continue;
      final hull = _hull(boundary);
      if (hull.length < 4) continue;
      final area = _area(hull);
      final fill = area / luminance.length;
      final solidity = (queue.length / max(area, 1)).clamp(0.0, 1.0);
      if (fill < 0.04 || fill > 0.93 || solidity < 0.65) continue;
      final quad = List<Offset>.of(hull);
      while (quad.length > 4) {
        var remove = 0;
        var smallest = double.infinity;
        for (var i = 0; i < quad.length; i++) {
          final triangle = _cross(
            quad[(i + quad.length - 1) % quad.length],
            quad[i],
            quad[(i + 1) % quad.length],
          ).abs();
          if (triangle < smallest) {
            smallest = triangle;
            remove = i;
          }
        }
        quad.removeAt(remove);
      }
      if (_area(quad) / area < 0.86) continue;
      // Acute wedges and severely foreshortened corners are unsafe to warp.
      var unsafe = false;
      for (var i = 0; i < 4; i++) {
        final a = quad[(i + 3) % 4] - quad[i];
        final b = quad[(i + 1) % 4] - quad[i];
        if ((a.dx * b.dx + a.dy * b.dy).abs() > .76 * a.distance * b.distance) {
          unsafe = true;
          break;
        }
      }
      if (unsafe) continue;
      final ordered = _order(quad);
      final center = ordered.reduce((a, b) => a + b) / 4;
      final distance =
          (center - Offset(cols / 2, rows / 2)).distance / max(cols, rows);
      final score = fill * solidity * max(0.2, 1 - distance);
      candidates.add(
        _PaperCandidate(quad: ordered, score: score, solidity: solidity),
      );
    }
    if (candidates.isEmpty) {
      return null;
    }
    candidates.sort((a, b) => b.score.compareTo(a.score));

    // Ambiguity guard: two nearly equal, similarly sized candidates mean the
    // frame does not contain one clear sheet. Staying silent is better than
    // locking onto the wrong rectangle.
    if (candidates.length > 1) {
      final second = candidates[1];
      final firstArea = _area(candidates.first.quad);
      final secondArea = _area(second.quad);
      if (secondArea >= firstArea * 0.25 &&
          second.score >= candidates.first.score * 0.6) {
        return null;
      }
    }

    for (final candidate in candidates) {
      if (grid.verifyPaper(candidate.quad)) {
        grid.best = candidate;
        grid.measurePrint(luma, rowStride, pixelStride);
        return grid;
      }
    }
    return null;
  }

  static int? _threshold(List<int> histogram, int total) {
    final low = histogram.indexWhere((n) => n > 0);
    final high = histogram.lastIndexWhere((n) => n > 0);
    if (high < 80 || high - low < 28) return null;
    final sum = [
      for (var i = 0; i < 256; i++) i * histogram[i],
    ].reduce((a, b) => a + b);
    var count = 0;
    var partial = 0;
    var bestVariance = -1.0;
    var threshold = low;
    for (var i = low; i < high; i++) {
      count += histogram[i];
      partial += i * histogram[i];
      if (count == 0 || count == total) continue;
      final difference = partial / count - (sum - partial) / (total - count);
      final variance = count * (total - count) * difference * difference;
      if (variance > bestVariance) {
        bestVariance = variance;
        threshold = i;
      }
    }
    return threshold;
  }

  static double _cross(Offset a, Offset b, Offset c) =>
      (b.dx - a.dx) * (c.dy - a.dy) - (b.dy - a.dy) * (c.dx - a.dx);

  static List<Offset> _hull(List<Offset> points) {
    points.sort(
      (a, b) => a.dx == b.dx ? a.dy.compareTo(b.dy) : a.dx.compareTo(b.dx),
    );
    final lower = <Offset>[];
    final upper = <Offset>[];
    for (final point in points) {
      while (lower.length >= 2 &&
          _cross(lower[lower.length - 2], lower.last, point) <= 0) {
        lower.removeLast();
      }
      lower.add(point);
    }
    for (final point in points.reversed) {
      while (upper.length >= 2 &&
          _cross(upper[upper.length - 2], upper.last, point) <= 0) {
        upper.removeLast();
      }
      upper.add(point);
    }
    return [
      ...lower.take(max(0, lower.length - 1)),
      ...upper.take(max(0, upper.length - 1)),
    ];
  }

  static double _area(List<Offset> points) {
    var twice = 0.0;
    for (var i = 0; i < points.length; i++) {
      final next = points[(i + 1) % points.length];
      twice += points[i].dx * next.dy - next.dx * points[i].dy;
    }
    return twice.abs() / 2;
  }

  static List<Offset> _order(List<Offset> points) {
    final center = points.reduce((a, b) => a + b) / 4;
    points.sort(
      (a, b) => atan2(
        a.dy - center.dy,
        a.dx - center.dx,
      ).compareTo(atan2(b.dy - center.dy, b.dx - center.dx)),
    );
    var start = 0;
    for (var i = 1; i < 4; i++) {
      if (points[i].dx + points[i].dy < points[start].dx + points[start].dy) {
        start = i;
      }
    }
    return [for (var i = 0; i < 4; i++) points[(start + i) % 4]];
  }
}

class _PaperCandidate {
  const _PaperCandidate({
    required this.quad,
    required this.score,
    required this.solidity,
  });

  final List<Offset> quad;
  final double score;
  final double solidity;
}

class _Grid {
  _Grid({
    required this.luminance,
    required this.cols,
    required this.rows,
    required this.width,
    required this.height,
  });

  final Uint8List luminance;
  final int cols;
  final int rows;
  final int width;
  final int height;
  _PaperCandidate? best;

  Offset toSensor(Offset gridPoint) =>
      Offset(gridPoint.dx * width / cols, gridPoint.dy * height / rows);

  int at(Offset p) =>
      luminance[p.dy.floor().clamp(0, rows - 1) * cols +
          p.dx.floor().clamp(0, cols - 1)];

  bool hasBorder = false;
  bool isSharp = false;
  bool isBrightEnough = false;
  double edgeSupport = 0;

  double get confidence {
    final shape = best!.solidity * .45 + edgeSupport * .55;
    return hasBorder && isBrightEnough && isSharp ? shape : min(.60, shape);
  }

  /// Probe *perpendicular* to each side. Center-directed probes hit
  /// the same side of the paper near the ends of long narrow receipts.
  bool verifyPaper(List<Offset> quad) {
    final frame = Rect.fromLTWH(0, 0, cols.toDouble(), rows.toDouble());
    hasBorder = quad.every(frame.deflate(1.0).contains);
    var strongEdges = 0;
    var support = 0.0;
    for (var i = 0; i < 4; i++) {
      final a = quad[i];
      final b = quad[(i + 1) % 4];
      final edge = b - a;
      final normal = Offset(-edge.dy, edge.dx) / edge.distance;
      var tested = 0;
      var hits = 0;
      for (var j = 1; j <= 11; j++) {
        final p = a + edge * (j / 12);
        final outside = p - normal * 2;
        if (!frame.contains(outside)) continue;
        tested++;
        // Allow some ink to cross the inner sample, but not an inverted edge.
        final inner = max(at(p + normal), at(p + normal * 2));
        if (inner - at(outside) >= 14) hits++;
      }
      if (tested < 6) {
        hasBorder = false;
        continue;
      }
      if (hits / tested < .55) return false;
      strongEdges++;
      support += hits / tested;
    }
    edgeSupport = support / 4;
    // Keep a clipped sheet for the move-back hint, never for auto capture.
    return strongEdges >= 3;
  }

  /// At most 2,701 samples at source resolution. Sampling the tiny contour
  /// grid instead would mistake a blurred line for a sharp one after decimation.
  /// Leave an inner margin so a crisp white rectangle alone cannot trigger.
  void measurePrint(int Function(int) luma, int rowStride, int pixelStride) {
    final quad = best!.quad.map(toSensor).toList();
    const columns = 37;
    const rows = 73;
    var sum = 0;
    var strokes = 0;
    var bands = 0;
    for (var j = 0; j < rows; j++) {
      final v = .07 + .86 * (j + .5) / rows;
      final left = Offset.lerp(quad[0], quad[3], v)!;
      final right = Offset.lerp(quad[1], quad[2], v)!;
      for (var i = 0; i < columns; i++) {
        final u = .07 + .86 * (i + .5) / columns;
        final x = (left.dx + (right.dx - left.dx) * u).floor().clamp(
          1,
          width - 2,
        );
        final y = (left.dy + (right.dy - left.dy) * u).floor().clamp(
          1,
          height - 2,
        );
        final pos = y * rowStride + x * pixelStride;
        final value = luma(pos);
        sum += value;
        final dx = (value - luma(pos + pixelStride)).abs();
        final dy = (value - luma(pos + rowStride)).abs();
        if (max(dx, dy) >= 32) {
          strokes++;
          bands |= 1 << (j * 6 ~/ rows);
        }
      }
    }
    isBrightEnough = sum / (columns * rows) >= 108;
    // Require detail in more than one band, not just a lone fold or shadow.
    isSharp = strokes >= 12 && (bands & (bands - 1)) != 0;
  }
}
