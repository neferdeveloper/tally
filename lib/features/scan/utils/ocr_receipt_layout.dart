import 'dart:math' as math;

import 'package:flutter/painting.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

import 'ocr_text_utils.dart';

/// Tek bir görsel satır: solda ürün adı, sağda tutarlar.
class OcrReceiptRow {
  const OcrReceiptRow({
    required this.name,
    required this.amounts,
    required this.raw,
    required this.amountColumnLeft,
  });

  /// Ad sütunu (tutarlar çıkarılmış, ham yazım korunur).
  final String name;

  /// Sağ sütundaki tutarlar, soldan sağa.
  final List<double> amounts;

  /// Ayrıştırıcıya verilen satır: `"BURGER KING 129,00"`.
  final String raw;

  /// Tutar hücresinin sol kenarı (fiyat sütununu doğrulamak için).
  final double amountColumnLeft;

  bool get hasAmount => amounts.isNotEmpty;
}

/// ML Kit'in kelime kutularından çıkarılmış fiş ızgarası.
///
/// Neden gerekli: OCR metni satır satır birleştirildiğinde iki sütunlu bir fişte
/// ad ve tutar eşleşmesi sırayla tahmin edilir; "BURGER KING" satırındaki
/// tutar aslında bir üstteki satıra ait olabilir. Kutuları kullanarak tutar
/// sütununun sol kenarını bulup adı ve tutarı geometriyle eşleştiriyoruz.
class OcrReceiptLayout {
  const OcrReceiptLayout({
    required this.rows,
    required this.priceColumnLeft,
    required this.text,
    required this.width,
  });

  final List<OcrReceiptRow> rows;

  /// Fişin tutar sütununun sol kenarı (piksel). Güvenilir örnek yoksa null.
  final double? priceColumnLeft;

  /// Satır sonlarıyla birleştirilmiş, ayrıştırıcıya verilecek metin.
  final String text;

  /// Görüntü genişliği (kutu koordinatları bu uzayda).
  final double width;

  static final RegExp _amountOnly = RegExp(
    r'^\*?\d{1,3}(?:[.,]\d{3})*(?:[.,]\d{1,2})?(?:\s*(?:tl|try|₺))?$',
    caseSensitive: false,
  );

  /// Kutuları satırlara böler, tutar sütununu bulur ve metni yeniden kurar.
  ///
  /// Kutular yoksa (bazı cihazlarda element kutuları boş gelir) `null` döner;
  /// çağıran taraf mevcut `OcrLineAssembler` çıktısıyla devam eder.
  static OcrReceiptLayout? fromRecognizedText(RecognizedText recognized) {
    final cells = <_Cell>[];
    for (final block in recognized.blocks) {
      for (final line in block.lines) {
        for (final element in line.elements) {
          final box = element.boundingBox;
          final text = element.text.trim();
          if (text.isEmpty) continue;
          if (box.width <= 0 || box.height <= 0) continue;
          cells.add(_Cell(text: text, box: box));
        }
        // Element kutuları boş gelen satırları satır kutusuyla kurtar.
        if (line.elements.isEmpty) {
          final box = line.boundingBox;
          final text = line.text.trim();
          if (text.isNotEmpty && box.width > 0 && box.height > 0) {
            cells.add(_Cell(text: text, box: box));
          }
        }
      }
    }
    if (cells.length < 4) return null;

    final groups = _groupIntoRows(cells);
    if (groups.length < 3) return null;

    final medianHeight = _median([
      for (final group in groups)
        group.map((cell) => cell.box.height).reduce(math.max),
    ]);
    if (medianHeight <= 0) return null;

    // Tutar sütunu: yalnızca tutardan oluşan hücrelerin sol kenar medyanı.
    final amountLefts = <double>[];
    for (final group in groups) {
      group.sort((a, b) => a.box.left.compareTo(b.box.left));
      if (group.length < 2) continue;
      final last = group.last;
      if (!_amountOnly.hasMatch(last.text)) continue;
      if (!_looksRightAligned(group)) continue;
      amountLefts.add(last.box.left);
    }
    final priceColumnLeft = amountLefts.length >= 2
        ? _median(amountLefts)
        : null;

    final rows = <OcrReceiptRow>[];
    final tolerance = math.max(6.0, medianHeight * 0.35);

    for (final group in groups) {
      group.sort((a, b) => a.box.left.compareTo(b.box.left));
      final amounts = <double>[];
      final amountCells = <_Cell>[];
      var nameEnd = group.length;

      if (priceColumnLeft != null) {
        for (var i = group.length - 1; i >= 1; i--) {
          final cell = group[i];
          if (!_amountOnly.hasMatch(cell.text)) break;
          if (cell.box.left < priceColumnLeft - tolerance) break;
          amountCells.insert(0, cell);
          nameEnd = i;
        }
      }

      final name = group
          .take(nameEnd)
          .map((cell) => cell.text)
          .join(' ')
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();

      for (final cell in amountCells) {
        final value = OcrTextUtils.parseAmount(
          cell.text.replaceAll(RegExp(r'(?:tl|try|₺)', caseSensitive: false), ''),
        );
        if (value != null) amounts.add(value);
      }

      if (name.isEmpty && amounts.isEmpty) continue;
      final raw = amounts.isEmpty ? name : '$name ${_amountText(group, amountCells)}';
      rows.add(
        OcrReceiptRow(
          name: name,
          amounts: amounts,
          raw: raw.trim(),
          amountColumnLeft: amountCells.isEmpty
              ? 0
              : amountCells.first.box.left,
        ),
      );
    }

    if (rows.length < 3) return null;
    final width = cells
        .map((cell) => cell.box.right)
        .reduce(math.max);

    final merged = _mergeDanglingAmounts(rows);
    if (merged.length < 3) return null;

    return OcrReceiptLayout(
      rows: merged,
      priceColumnLeft: priceColumnLeft,
      text: merged.map((row) => row.raw).join('\n'),
      width: width,
    );
  }

  /// Tutar hücresi gerçekten satırın sağında mı? Ad sütununun ortalamasının
  /// sağında değilse bu bir "iki sütunlu ad" olabilir; yanlış eşleştirme
  /// yapmamak için o satırı atlarız.
  static bool _looksRightAligned(List<_Cell> group) {
    if (group.length < 2) return false;
    final last = group.last;
    final previous = group[group.length - 2];
    if (last.box.left < previous.box.left) return false;
    // Tutar hücresi, kendinden önceki hücrenin sağ kenarından en az 2px
    // sonra başlamalı; aksi hâlde "12,50 TL" gibi tek bir ifadenin parçasıdır.
    return last.box.left >= previous.box.right - 2;
  }

  /// Ad satırı ile altındaki yalnız-tutar satırını birleştirir.
  ///
  /// Termal fişlerde ürün adı sığmadığında tutar bir alt satıra taşar; kutu
  /// tabanlı ayrıştırmada bu iki ayrı satır olarak görünür.
  static List<OcrReceiptRow> _mergeDanglingAmounts(List<OcrReceiptRow> rows) {
    final out = <OcrReceiptRow>[];
    for (var i = 0; i < rows.length; i++) {
      final row = rows[i];
      if (row.hasAmount) {
        out.add(row);
        continue;
      }
      if (i + 1 < rows.length) {
        final next = rows[i + 1];
        if (next.hasAmount && next.name.isEmpty) {
          out.add(
            OcrReceiptRow(
              name: row.name,
              amounts: next.amounts,
              raw: '${row.name} ${next.amounts.map(_format).join(' ')}',
              amountColumnLeft: next.amountColumnLeft,
            ),
          );
          i++;
          continue;
        }
      }
      out.add(row);
    }
    return out;
  }

  static String _amountText(List<_Cell> group, List<_Cell> amountCells) {
    if (amountCells.isEmpty) return '';
    // Ham yazımı koru (virgül/binlik ayracı ayrıştırıcının kendi kurallarına
    // kalsın), yalnızca para birimi işaretlerini düşür.
    return amountCells
        .map(
          (cell) => cell.text
              .replaceAll(RegExp(r'(?:tl|try|₺)', caseSensitive: false), '')
              .trim(),
        )
        .where((value) => value.isNotEmpty)
        .join(' ');
  }

  static String _format(double value) =>
      value.toStringAsFixed(2).replaceAll('.', ',');

  /// Hücreleri görsel satırlara böler.
  ///
  /// Merkez farkı, satır yüksekliğinin yarısından küçük olan hücreler aynı
  /// satırdadır. Eşik medyan yükseklikten türetilir; farklı fiş genişliklerinde
  /// sabit piksel varsayımı yapmaz.
  static List<List<_Cell>> _groupIntoRows(List<_Cell> cells) {
    final heights = cells.map((cell) => cell.box.height).toList()..sort();
    final median = heights[heights.length ~/ 2];
    final threshold = math.max(4.0, median * 0.55);

    final sorted = List<_Cell>.of(cells)
      ..sort((a, b) => a.box.center.dy.compareTo(b.box.center.dy));
    final groups = <List<_Cell>>[];
    final centers = <double>[];

    for (final cell in sorted) {
      var placed = false;
      for (var i = groups.length - 1; i >= 0 && i >= groups.length - 4; i--) {
        if ((centers[i] - cell.box.center.dy).abs() <= threshold) {
          groups[i].add(cell);
          placed = true;
          break;
        }
      }
      if (!placed) {
        groups.add([cell]);
        centers.add(cell.box.center.dy);
      }
    }

    groups.sort((a, b) {
      final ay = a.map((c) => c.box.top).reduce(math.min);
      final by = b.map((c) => c.box.top).reduce(math.min);
      return ay.compareTo(by);
    });
    return groups;
  }

  static double _median(List<double> values) {
    final sorted = List<double>.of(values)..sort();
    if (sorted.isEmpty) return 0;
    final middle = sorted.length ~/ 2;
    if (sorted.length.isOdd) return sorted[middle];
    return (sorted[middle - 1] + sorted[middle]) / 2;
  }
}

class _Cell {
  const _Cell({required this.text, required this.box});

  final String text;
  final Rect box;
}
