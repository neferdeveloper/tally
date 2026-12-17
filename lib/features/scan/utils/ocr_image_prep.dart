import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

/// OCR öncesi görüntü hazırlığı.
///
/// ML Kit, uzun kenarı ~2600 px olan ve yüksek JPEG kalitesindeki görüntüde
/// daha az karakter karıştırır. Termal fiş ve uzun fatura eninden 5-7 kat
/// uzundur; her iki kenarı 1920'ye sıkıştırmak satırları birbirine yapıştırır.
/// Buruşuk kâğıtta gölge kontrastı düşürür, o yüzden kalite 92'de tutulur.
abstract final class OcrImagePrep {
  /// Girdiyi OCR için uygun boyuta getirir; başarısız olursa orijinal yolu döner.
  static Future<String> prepare(String path) async {
    final source = File(path);
    if (!source.existsSync()) return path;

    try {
      final tempDir = await getTemporaryDirectory();
      final outPath = '${tempDir.path}/ocr_${const Uuid().v4()}.jpg';
      final compressed = await FlutterImageCompress.compressAndGetFile(
        path,
        outPath,
        quality: 92,
        minWidth: 2600,
        minHeight: 2600,
        keepExif: true,
        format: CompressFormat.jpeg,
      );
      if (compressed == null) return path;
      if (!File(compressed.path).existsSync()) return path;
      return compressed.path;
    } catch (_) {
      return path;
    }
  }

  /// İlk OCR geçişi zayıf kaldığında kullanılan ikinci geçiş.
  ///
  /// Termal fişlerde en sık iki sorun görülür: düşük kontrast (gölge, buruşuk
  /// kâğıt) ve yan/ters çekilmiş kare. Bu yöntem kontrastı yükseltir, görüntü
  /// yatay ise 90°, değilse 180° döndürür ve uzun kenarı 2600 px'te tutar.
  static Future<String?> prepareRecovery(String path) async {
    final source = File(path);
    try {
      if (!await source.exists()) return null;
      // Yüksek çözünürlüklü fişlerin piksel işlemleri animasyonu durdurmasın.
      final output = await compute(
        recoverBytes,
        await source.readAsBytes(),
        debugLabel: 'receipt-recovery',
      );
      if (output == null) return null;
      final tempDir = await getTemporaryDirectory();
      final outPath = '${tempDir.path}/ocr_recovery_${const Uuid().v4()}.jpg';
      await File(outPath).writeAsBytes(output, flush: true);
      return outPath;
    } catch (_) {
      return null;
    }
  }

  /// Platform kanalı kullanmadan çalışan ikinci OCR geçişi.
  @visibleForTesting
  static Uint8List? recoverBytes(Uint8List bytes) {
    var decoded = img.decodeImage(bytes);
    if (decoded == null) return null;
    // Büyük renk/döndürme tamponlarını oluşturmadan önce küçült.
    final longest = math.max(decoded.width, decoded.height);
    if (longest > 2600) {
      final scale = 2600 / longest;
      decoded = img.copyResize(
        decoded,
        width: math.max(1, (decoded.width * scale).round()),
        height: math.max(1, (decoded.height * scale).round()),
        interpolation: img.Interpolation.average,
      );
    }
    final landscape = decoded.width > decoded.height;
    final rotated = img.copyRotate(decoded, angle: landscape ? 90 : 180);
    final adjusted = img.adjustColor(
      rotated,
      contrast: 1.18,
      saturation: 0.82,
      brightness: 1.02,
    );
    return img.encodeJpg(adjusted, quality: 92);
  }
}
