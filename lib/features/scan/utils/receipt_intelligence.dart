import 'dart:math';

import 'ocr_text_utils.dart';
import 'receipt_line.dart';
import 'receipt_parser.dart';

/// Tutar çıkarımının sonucu ve güven skoru.
class ReceiptAnalysis {
  final double? total;
  final double? vat;
  final double? subtotal;

  /// 0-1 arası ayrıştırma güveni. Tutarın etiket, aritmetik ve kalem
  /// toplamıyla ne kadar doğrulandığını gösterir.
  final double confidence;

  /// Kalem toplamı ile belge toplamı aritmetik olarak tutuyor mu?
  final bool totalsMatch;

  /// Yapılan düzeltmeler (kullanıcıya bilgi olarak gösterilebilir).
  final List<String> corrections;

  /// Aritmetik çelişkiler (kullanıcıya uyarı olarak gösterilebilir).
  final List<String> warnings;

  const ReceiptAnalysis({
    required this.total,
    required this.vat,
    required this.subtotal,
    required this.confidence,
    required this.totalsMatch,
    this.corrections = const [],
    this.warnings = const [],
  });
}

/// Fiş/fatura tutarlarını aritmetik olarak çapraz doğrulayan katman.
///
/// Tek bir "TOPLAM" etiketine güvenmek yerine üç bağımsız sinyali birleştirir:
///
/// 1. **Etiket kanıtı** — ödenecek tutar > genel toplam > toplam; KDV, matrah,
///    iskonto, para üstü ve provizyon satırları negatif kanıttır.
/// 2. **Konum kanıtı** — son kalemden sonra gelen tutar toplam olma eğilimindedir.
/// 3. **Aritmetik kanıt** — kalem toplamı, ara toplam + KDV ve toplam - KDV
///    ilişkilerinden en az biri tutuyorsa aday güç kazanır.
///
/// Adaylar bu üç sinyalle puanlanır; mevcut sonuç yalnızca belirgin biçimde
/// daha güçlü bir aday varsa değiştirilir. Böylece iyi çalışan mevcut
/// ayrıştırma korunurken buruşuk fişlerdeki yanlış toplamlar düzeltilir.
abstract final class ReceiptIntelligence {
  static final RegExp _percent = RegExp(r'%\s*\d{1,2}(?:[.,]\d{1,2})?');
  static final RegExp _digits = RegExp(r'\d+');
  static final RegExp _currency = RegExp(r'\b(?:tl|try)\b');
  static final RegExp _punctuation = RegExp(r'[*:#₺]+');
  static final RegExp _metaNoise = RegExp(
    r'\b(?:tarih|saat|tel|telefon|vkn|tckn|ettn|kart|provizyon|onay|'
    r'taksit|islem|fis no|belge no|fatura no|seri|z no)\b',
  );

  static const Set<String> _payable = {
    'odenecek',
    'odenmesi',
    'tahsil',
    'net odenecek',
  };
  static const Set<String> _negative = {
    'matrah',
    'ara',
    'kdv',
    'topkdv',
    'vergi',
    'indirim',
    'iskonto',
    'para',
    'ustu',
    'degisim',
    'puan',
    'provizyon',
    'komisyon',
    'onceki',
    'bakiye',
    'avans',
  };

  static ReceiptAnalysis analyze({
    required List<ReceiptLine> lines,
    required double? total,
    required double? vat,
    required double? subtotal,
    required List<ReceiptItem> items,
    required ReceiptDocumentType documentType,
    bool hasDate = true,
    bool keepLabeledTotal = false,
  }) {
    // A clearly printed zero must not be replaced with an item or tax amount.
    if (total == 0) {
      return ReceiptAnalysis(
        total: null,
        vat: vat,
        subtotal: subtotal,
        confidence: 0.08,
        totalsMatch: false,
      );
    }
    final corrections = <String>[];
    final warnings = <String>[];

    final itemSum = items.fold<double>(0, (sum, item) => sum + item.price);
    final hasItems = items.isNotEmpty && itemSum > 0;

    // Hesaplanan bir alanı aynı toplamı doğrulamak için tekrar kullanma.
    // Fatura farkı indirim, yuvarlama veya başka bir vergi de olabilir.
    final consistency = _consistency(
      total: total,
      vat: vat,
      subtotal: subtotal,
      itemSum: hasItems ? itemSum : null,
    );
    final best = _bestCandidate(
      lines: lines,
      itemSum: hasItems ? itemSum : null,
      vat: vat,
      subtotal: subtotal,
      documentType: documentType,
    );

    var resolvedTotal = total;
    if (resolvedTotal == null) {
      if (best != null && best.score >= 34) {
        resolvedTotal = best.value;
        corrections.add('Toplam, belgedeki en güçlü tutar satırından alındı.');
      } else if (subtotal != null && vat != null) {
        resolvedTotal = double.parse((subtotal + vat).toStringAsFixed(2));
        corrections.add('Toplam, ara toplam ve KDV üzerinden hesaplandı.');
      } else if (hasItems) {
        resolvedTotal = double.parse(itemSum.toStringAsFixed(2));
        corrections.add('Toplam okunamadı; kalem toplamı kullanıldı.');
      }
    } else if (!keepLabeledTotal &&
        best != null &&
        best.value != resolvedTotal &&
        best.score >= 78 &&
        !consistency.anyMatch) {
      resolvedTotal = best.value;
      corrections.add('Toplam, ödenecek tutar satırından doğrulandı.');
    }

    final finalConsistency = _consistency(
      total: resolvedTotal,
      vat: vat,
      subtotal: subtotal,
      itemSum: hasItems ? itemSum : null,
    );

    if (resolvedTotal != null &&
        hasItems &&
        !finalConsistency.itemMatch &&
        !(finalConsistency.subtotalMatch &&
            subtotal != null &&
            _near(itemSum, subtotal))) {
      warnings.add(
        'Kalem toplamı (${_fmt(itemSum)}) belge toplamıyla '
        '(${_fmt(resolvedTotal)}) eşleşmiyor.',
      );
    }

    final confidence = _confidence(
      total: resolvedTotal,
      best: best,
      consistency: finalConsistency,
      hasItems: hasItems,
      hasVat: vat != null,
      hasDate: hasDate,
    );

    return ReceiptAnalysis(
      total: resolvedTotal,
      vat: vat,
      subtotal: subtotal,
      confidence: confidence,
      totalsMatch: finalConsistency.anyMatch,
      corrections: corrections,
      warnings: warnings,
    );
  }

  static _Candidate? _bestCandidate({
    required List<ReceiptLine> lines,
    required double? itemSum,
    required double? vat,
    required double? subtotal,
    required ReceiptDocumentType documentType,
  }) {
    var lastItemIndex = -1;
    for (final line in lines) {
      if (line.kind == ReceiptLineKind.item) lastItemIndex = line.index;
    }

    _Candidate? best;
    for (final line in lines) {
      if (line.kind != ReceiptLineKind.total || line.amounts.isEmpty) continue;
      final label = _label(line);
      if (_metaNoise.hasMatch(line.phrase)) continue;

      for (final value in line.amounts) {
        if (!value.isFinite || value <= 0 || value >= 10000000) continue;
        var score = 0.0;

        // Etiket kanıtı
        final tokens = label.split(' ').where((t) => t.isNotEmpty).toSet();
        if (_payable.any(tokens.contains) ||
            label.contains('kdv dahil tutar')) {
          score += 55;
        } else if (tokens.contains('toplam') ||
            label.contains('genel toplam')) {
          score += 40;
        } else if (tokens.contains('total') || tokens.contains('tutar')) {
          score += 24;
        }
        if (_negative.any(tokens.contains) &&
            !label.contains('kdv dahil tutar')) {
          score -= tokens.contains('kdv') || tokens.contains('vergi') ? 60 : 38;
        }
        if (label.contains('para ustu') || label.contains('degisim')) {
          score -= 80;
        }

        // Satır rolü
        score += switch (line.kind) {
          ReceiptLineKind.total => 30,
          _ => 0,
        };

        // Konum
        if (lastItemIndex >= 0 && line.index > lastItemIndex) score += 8;
        if (line.index == lines.last.index) score += 3;

        // Aritmetik
        if (itemSum != null && _near(value, itemSum)) score += 42;
        if (subtotal != null && vat != null && _near(value, subtotal + vat)) {
          score += 48;
        }
        if (subtotal != null && _near(value, subtotal)) score -= 20;
        if (vat != null && _near(value, vat)) score -= 35;

        if (documentType == ReceiptDocumentType.invoice ||
            documentType == ReceiptDocumentType.eInvoice ||
            documentType == ReceiptDocumentType.eArchiveInvoice) {
          if (value >= 1) score += 3;
        }

        final candidate = _Candidate(value: value, score: score);
        if (best == null || candidate.score > best.score) best = candidate;
      }
    }
    return best;
  }

  static _Consistency _consistency({
    required double? total,
    required double? vat,
    required double? subtotal,
    required double? itemSum,
  }) {
    if (total == null) return const _Consistency();
    final itemMatch = itemSum != null && _near(total, itemSum);
    final subtotalMatch =
        subtotal != null && vat != null && _near(total, subtotal + vat);
    final reverseMatch =
        subtotal != null && vat != null && _near(total - vat, subtotal);
    return _Consistency(
      itemMatch: itemMatch,
      subtotalMatch: subtotalMatch,
      reverseMatch: reverseMatch,
    );
  }

  static double _confidence({
    required double? total,
    required _Candidate? best,
    required _Consistency consistency,
    required bool hasItems,
    required bool hasVat,
    required bool hasDate,
  }) {
    if (total == null) return 0.08;
    var score = 0.30;
    if (best != null) {
      score += (best.score.clamp(0, 100) / 100) * 0.28;
    }
    if (consistency.anyMatch) score += 0.20;
    if (consistency.itemMatch || consistency.subtotalMatch) score += 0.06;
    if (hasItems) score += 0.06;
    if (hasVat) score += 0.04;
    if (hasDate) score += 0.04;
    return min(1.0, double.parse(score.toStringAsFixed(2)));
  }

  static String _label(ReceiptLine line) {
    final stripped = line.folded
        .replaceAll(_percent, ' ')
        .replaceAll(_digits, ' ')
        .replaceAll(_currency, ' ')
        .replaceAll(_punctuation, ' ');
    return OcrTextUtils.phrase(stripped);
  }

  static bool _near(double a, double b) => (a - b).abs() <= 0.05;

  static String _fmt(double value) => value.toStringAsFixed(2);
}

class _Candidate {
  final double value;
  final double score;

  const _Candidate({required this.value, required this.score});
}

class _Consistency {
  final bool itemMatch;
  final bool subtotalMatch;
  final bool reverseMatch;

  const _Consistency({
    this.itemMatch = false,
    this.subtotalMatch = false,
    this.reverseMatch = false,
  });

  bool get anyMatch => itemMatch || subtotalMatch || reverseMatch;
}
