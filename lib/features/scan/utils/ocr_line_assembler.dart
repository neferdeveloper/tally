import 'dart:math';
import 'dart:ui';

import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

/// ML Kit'ten gelen tek bir metin parçası (satır veya kelime grubu).
class OcrTextSpan {
  const OcrTextSpan({required this.text, required this.box});

  final String text;
  final Rect box;
}

/// ML Kit bloğunun okuma sırasını fiş düzenine çevirir.
///
/// Ham [RecognizedText.text] sütunlu fişlerde sıkça şunu üretir:
///
/// ```
/// SÜT 1L
/// EKMEK
/// 24,50
/// 10,00
/// TOPLAM
/// 34,50
/// ```
///
/// Fiyatlar ürün adından kopunca kalem ve toplam kaybolur. Bu sınıf her
/// parçayı Y ekseninde kümeleyip aynı görsel satırdaki metinleri soldan
/// sağa birleştirir:
///
/// ```
/// SÜT 1L 24,50
/// EKMEK 10,00
/// TOPLAM 34,50
/// ```
abstract final class OcrLineAssembler {
  /// [RecognizedText] blok/satır kutularından fiş metnini üretir.
  static String fromRecognizedText(RecognizedText recognized) {
    final spans = <OcrTextSpan>[
      for (final block in recognized.blocks)
        for (final line in block.lines)
          if (line.text.trim().isNotEmpty)
            OcrTextSpan(text: line.text.trim(), box: line.boundingBox),
    ];

    if (spans.isEmpty) return recognized.text.trim();
    return fromSpans(spans);
  }

  /// Test edilebilir çekirdek: kutulu metin parçalarını satırlara dizer.
  static String fromSpans(List<OcrTextSpan> spans) {
    final cleaned = _dedupe(_usable(spans));
    if (cleaned.isEmpty) return '';

    cleaned.sort((a, b) {
      final byY = a.box.center.dy.compareTo(b.box.center.dy);
      if (byY != 0) return byY;
      return a.box.left.compareTo(b.box.left);
    });

    final clusters = <List<OcrTextSpan>>[];
    for (final span in cleaned) {
      if (clusters.isEmpty) {
        clusters.add([span]);
        continue;
      }

      final cluster = clusters.last;
      if (_belongsTo(cluster, span)) {
        cluster.add(span);
      } else {
        clusters.add([span]);
      }
    }

    final buffer = StringBuffer();
    for (var i = 0; i < clusters.length; i++) {
      final row = clusters[i]..sort((a, b) => a.box.left.compareTo(b.box.left));
      final line = _joinRow(row);
      if (line.isEmpty) continue;
      if (buffer.isNotEmpty) buffer.writeln();
      buffer.write(line);
    }
    return buffer.toString();
  }

  static List<OcrTextSpan> _usable(List<OcrTextSpan> spans) {
    return [
      for (final span in spans)
        if (span.text.trim().isNotEmpty && !span.box.isEmpty) span,
    ];
  }

  /// Üst üste basılmış aynı metin tekrarlarını eler.
  static List<OcrTextSpan> _dedupe(List<OcrTextSpan> spans) {
    final result = <OcrTextSpan>[];
    for (final span in spans) {
      final duplicate = result.any((existing) {
        if (existing.text != span.text) return false;
        final dx = existing.box.center.dx - span.box.center.dx;
        final dy = existing.box.center.dy - span.box.center.dy;
        return sqrt(dx * dx + dy * dy) < 12;
      });
      if (!duplicate) result.add(span);
    }
    return result;
  }

  static bool _belongsTo(List<OcrTextSpan> cluster, OcrTextSpan span) {
    var sumY = 0.0;
    var maxHeight = span.box.height;
    for (final item in cluster) {
      sumY += item.box.center.dy;
      if (item.box.height > maxHeight) maxHeight = item.box.height;
    }
    final avgY = sumY / cluster.length;
    final tolerance = max(10.0, maxHeight * 0.55);
    return (span.box.center.dy - avgY).abs() <= tolerance;
  }

  static String _joinRow(List<OcrTextSpan> row) {
    if (row.isEmpty) return '';
    if (row.length == 1) return row.first.text.trim();

    final buffer = StringBuffer(row.first.text.trim());
    for (var i = 1; i < row.length; i++) {
      final previous = row[i - 1];
      final current = row[i];
      final gap = current.box.left - previous.box.right;
      final typicalWidth = max(8.0, previous.box.width / max(1, previous.text.length));
      // Çok dar boşluk: kırık kelime (`TOP` + `LAM`); geniş boşluk: sütun.
      buffer.write(gap < typicalWidth * 0.35 ? '' : ' ');
      buffer.write(current.text.trim());
    }
    return buffer.toString().replaceAll(RegExp(r'\s{2,}'), ' ').trim();
  }
}
