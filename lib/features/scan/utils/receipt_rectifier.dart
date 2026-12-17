import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

import 'document_edge_detector.dart';

/// Perspektif düzeltilmiş fiş görüntüsü.
class RectifiedReceipt {
  /// Düzeltilmiş görüntünün geçici dosya yolu.
  final String path;

  /// Kaynak (orijinal fotoğraf) piksel koordinatlarında, sol üstten saat
  /// yönünde dört köşe. Arayüzde "nereden kırpıldı" önizlemesi için.
  final List<Offset> corners;

  final int width;
  final int height;

  const RectifiedReceipt({
    required this.path,
    required this.corners,
    required this.width,
    required this.height,
  });
}

/// Fiş fotoğrafını dört köşesinden düzleştirir.
///
/// Neden gerekli: OCR'a eğik bir fiş verildiğinde satırlar perspektif yüzünden
/// birbirine girer, sütunlar kayar ve model "burger" yerine komşu satırın
/// parçasını okur. Kırpma + düzleştirme, satır/sütun ızgarasını geri getirir.
///
/// Tüm ağır iş `compute()` isolate'inde yapılır; kamera önizlemesi donmaz.
/// Dörtgen bulunamazsa `null` döner ve çağıran taraf orijinal görüntüyle
/// devam eder (akış asla bozulmaz).
abstract final class ReceiptRectifier {
  /// Hedef genişlik. Termal fişlerde karakter başına ~28 px düşer; ML Kit için
  /// 1400 px fazlasıyla yeterli, 2600 px gereksiz yavaş.
  static const int targetWidth = 1400;

  static const int maxHeight = 8000;
  static const int maxOutputPixels = 5000000;
  static const int _maxBytes = 24 * 1024 * 1024;

  static Future<RectifiedReceipt?> rectify(String path) async {
    try {
      final source = File(path);
      if (!await source.exists() || await source.length() > _maxBytes) {
        return null;
      }
      final input = await source.readAsBytes();
      final output = await compute(rectifyBytes, input);
      if (output == null) return null;

      final tempDir = await getTemporaryDirectory();
      final outPath = '${tempDir.path}/rectified_${const Uuid().v4()}.jpg';
      await File(outPath).writeAsBytes(output.bytes, flush: true);
      return RectifiedReceipt(
        path: outPath,
        corners: [
          for (var i = 0; i < output.corners.length; i += 2)
            Offset(output.corners[i], output.corners[i + 1]),
        ],
        width: output.width,
        height: output.height,
      );
    } catch (error) {
      debugPrint('Perspektif düzeltme atlandı: $error');
      return null;
    }
  }

  /// Isolate girişi: JPEG/PNG baytları → düzeltilmiş JPEG baytları.
  ///
  /// Doğrudan test edilebilir olması için public; platform kanalı kullanmaz.
  @visibleForTesting
  static RectifyOutput? rectifyBytes(Uint8List input) => _rectifySync(input);
}

/// Düzeltme çıktısı. Alanlar düz veri tutar; isolate sınırından güvenle geçer.
class RectifyOutput {
  const RectifyOutput({
    required this.bytes,
    required this.corners,
    required this.width,
    required this.height,
  });

  final Uint8List bytes;

  /// Düz liste: [x0, y0, x1, y1, ...] — kaynak piksel koordinatları.
  final List<double> corners;
  final int width;
  final int height;
}

RectifyOutput? _rectifySync(Uint8List input) {
  try {
    // Avoid allocating full-resolution frames for oversized or animated inputs.
    if (input.length < 8 || input.length > ReceiptRectifier._maxBytes) {
      return null;
    }
    final decoder = img.findDecoderForData(input);
    if (decoder == null) return null;
    final info = decoder.startDecode(input);
    if (info == null ||
        info.numFrames > 1 ||
        info.width * info.height > 16000000) {
      return null;
    }
    var image = decoder.decodeFrame(0);
    if (image == null) return null;
    if ((image.exif.imageIfd.orientation ?? 1) != 1) {
      image = img.bakeOrientation(image);
    }
    if (image.hasPalette ||
        image.numChannels < 3 ||
        image.format != img.Format.uint8) {
      image = image.convert(format: img.Format.uint8, numChannels: 3);
    }

    final fullWidth = image.width;
    final fullHeight = image.height;
    if (fullWidth < 200 || fullHeight < 200) return null;

    final detectImage = _downscaleForDetection(image);
    final gray = _luminance(detectImage);
    final detected = DocumentEdgeDetector.detectStatic(
      bytes: gray,
      width: detectImage.width,
      height: detectImage.height,
      rowStride: detectImage.width,
    );
    if (detected == null ||
        !detected.isFullyVisible ||
        detected.confidence < .75) {
      return null;
    }

    final scaleX = fullWidth / detectImage.width;
    final scaleY = fullHeight / detectImage.height;
    final outline = [
      for (final point in detected.corners)
        Offset(point.dx * scaleX, point.dy * scaleY),
    ];
    if (!RectifyGeometry.isUsable(outline, fullWidth, fullHeight)) return null;

    // Segmentation finds pixel centers on the inside. Include a small paper
    // margin so edge text (especially the total) survives grid quantization.
    final margin = math.max(fullWidth, fullHeight) / 100;
    final corners = <Offset>[];
    for (var i = 0; i < 4; i++) {
      final p = outline[i];
      final a = p - outline[(i + 3) % 4];
      final b = p - outline[(i + 1) % 4];
      corners.add(p + a * (margin / a.distance) + b * (margin / b.distance));
    }
    if (!RectifyGeometry.isUsable(corners, fullWidth, fullHeight)) return null;
    // Rotate a sideways receipt as part of the same inverse resampling pass.
    final portrait = detected.aspect < 1 / 1.2
        ? [corners.last, ...corners.take(3)]
        : corners;
    final size = RectifyGeometry.targetSize(portrait, allowUpscale: false);
    if (size == null) return null;
    var rectified = _warp(image, portrait, size.$1, size.$2);
    if (rectified == null) return null;

    // Gölge ve buruşma kontrastı düşürür; ılımlı bir artış OCR'ı besler.
    rectified = img.adjustColor(
      rectified,
      contrast: 1.12,
      saturation: 0.95,
      brightness: 1.01,
    );

    return RectifyOutput(
      bytes: img.encodeJpg(rectified, quality: 92),
      corners: [
        for (final point in corners) ...[point.dx, point.dy],
      ],
      width: rectified.width,
      height: rectified.height,
    );
  } catch (error) {
    debugPrint('Perspektif düzeltme hatası: $error');
    return null;
  }
}

/// Inverse homography: map each destination pixel from the unit square to
/// its source. Bilinear corner blending alone bends oblique lines of print.
img.Image? _warp(img.Image source, List<Offset> q, int width, int height) {
  final a = q[1] - q[2];
  final b = q[3] - q[2];
  final d = q[0] - q[1] + q[2] - q[3];
  double cross(Offset u, Offset v) => u.dx * v.dy - u.dy * v.dx;
  final det = cross(a, b);
  if (det.abs() < 1e-8) return null;
  final g = cross(d, b) / det;
  final h = cross(a, d) / det;
  // The denominator is affine, so checking its extrema at the corners
  // excludes horizons/singularities anywhere inside the target rectangle.
  if (math.min(0.0, g) + math.min(0.0, h) < -.8) return null;
  final du = q[1] * (1 + g) - q[0];
  final dv = q[3] * (1 + h) - q[0];
  final output = img.Image(width: width, height: height);
  for (var y = 0; y < height; y++) {
    final v = y / (height - 1);
    final row = q[0] + dv * v;
    final base = 1 + h * v;
    for (var x = 0; x < width; x++) {
      final u = x / (width - 1);
      final k = 1 / (base + g * u);
      final sx = (row.dx + du.dx * u) * k;
      final sy = (row.dy + du.dy * u) * k;
      output.setPixel(x, y, source.getPixelInterpolate(sx, sy));
    }
  }
  return output;
}

img.Image _downscaleForDetection(img.Image image) {
  final longest = math.max(image.width, image.height);
  if (longest <= 1000) return image;
  final scale = 1000 / longest;
  return img.copyResize(
    image,
    width: math.max(1, (image.width * scale).round()),
    height: math.max(1, (image.height * scale).round()),
    interpolation: img.Interpolation.average,
  );
}

Uint8List _luminance(img.Image image) {
  final bytes = Uint8List(image.width * image.height);
  var index = 0;
  for (var y = 0; y < image.height; y++) {
    for (var x = 0; x < image.width; x++) {
      bytes[index++] = image.getPixel(x, y).luminance.clamp(0, 255).round();
    }
  }
  return bytes;
}

/// Geometri kararları — saf fonksiyonlar, test edilebilir.
abstract final class RectifyGeometry {
  /// Dörtgen kullanılabilir mi? Alan, yön ve en-boy oranı kapıları.
  static bool isUsable(List<Offset> quad, int width, int height) {
    if (quad.length != 4 || width <= 0 || height <= 0) return false;
    final area = polygonArea(quad);
    for (var i = 0; i < 4; i++) {
      final p = quad[i];
      if (!p.isFinite ||
          p.dx < 0 ||
          p.dy < 0 ||
          p.dx > width - 1 ||
          p.dy > height - 1) {
        return false;
      }
      final a = quad[(i + 1) % 4] - p;
      final b = quad[(i + 3) % 4] - p;
      // Reject crossed, concave, reversed and nearly collapsed outlines.
      if (a.dx * b.dy - a.dy * b.dx < .60 * a.distance * b.distance) {
        return false;
      }
    }

    final top = (quad[1] - quad[0]).distance;
    final bottom = (quad[2] - quad[3]).distance;
    final left = (quad[3] - quad[0]).distance;
    final right = (quad[2] - quad[1]).distance;
    if (min4(top, bottom, left, right) < 40) return false;

    final horizontal = (top + bottom) / 2;
    final vertical = (left + right) / 2;
    final coverage = math.max(horizontal, vertical) / math.max(width, height);
    final fraction = area / (width * height);
    if (fraction < .09 || (fraction < .18 && coverage < .68)) return false;
    final ratio = vertical / horizontal;
    // Fiş ~1.5-6, A4 fatura ~1.4. Neredeyse kare bir dörtgen belge değil,
    // yanlış segmentasyondur; aşırı ince şeritler de güvenilmez.
    if (ratio > 0.85 && ratio < 1.15) return false;
    if (ratio < 0.1 || ratio > 10) return false;
    return true;
  }

  /// Düzeltilmiş görüntünün hedef boyutu (genişlik, yükseklik).
  static (int, int)? targetSize(List<Offset> quad, {bool allowUpscale = true}) {
    if (quad.length != 4 || quad.any((p) => !p.isFinite)) return null;
    final top = (quad[1] - quad[0]).distance;
    final bottom = (quad[2] - quad[3]).distance;
    final left = (quad[3] - quad[0]).distance;
    final right = (quad[2] - quad[1]).distance;
    final horizontal = (top + bottom) / 2;
    final vertical = (left + right) / 2;
    if (!horizontal.isFinite ||
        !vertical.isFinite ||
        horizontal < 1 ||
        vertical < 1) {
      return null;
    }
    // One scale for both axes: avoid stretching long receipts at the limit.
    var scale = math.min(
      ReceiptRectifier.targetWidth / horizontal,
      ReceiptRectifier.maxHeight / vertical,
    );
    scale = math.min(
      scale,
      math.sqrt(ReceiptRectifier.maxOutputPixels / (horizontal * vertical)),
    );
    if (!allowUpscale) scale = math.min(scale, 1.0);
    final w = (horizontal * scale).round();
    if (w < 2) return null;
    final h = math.min(
      (vertical * scale).round(),
      ReceiptRectifier.maxOutputPixels ~/ w,
    );
    return h < 2 ? null : (w, h);
  }

  static double polygonArea(List<Offset> quad) {
    var twice = 0.0;
    for (var i = 0; i < quad.length; i++) {
      final next = quad[(i + 1) % quad.length];
      twice += quad[i].dx * next.dy - next.dx * quad[i].dy;
    }
    return twice.abs() / 2;
  }

  static double min4(double a, double b, double c, double d) =>
      math.min(math.min(a, b), math.min(c, d));
}
