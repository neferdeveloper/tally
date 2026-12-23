import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/constants/category_icons.dart';
import '../../../widgets/ui/company_logo_tile.dart';
import '../models/year_summary.dart';
import 'wrapped_motion.dart';

/// Tek bir hikâye kartı: düz zemin rengi, yazı rengi ve içeriği.
class WrappedStory {
  const WrappedStory({
    required this.background,
    required this.ink,
    required this.builder,
    this.isSummary = false,
  });

  final Color background;
  final Color ink;
  final Widget Function(BuildContext context, Animation<double> t) builder;

  /// Paylaşma düğmelerinin gösterildiği son kart.
  final bool isSummary;
}

const _dark = AppColors.darkBackground;
const _light = AppColors.darkPrimary;

Color _accent(String id) =>
    AppColors.accentPresets.firstWhere((p) => p.id == id).dark;

String wrappedMoney(double value, String symbol) => NumberFormat.currency(
  locale: 'tr_TR',
  symbol: symbol,
  decimalDigits: 0,
).format(value);

String _monthName(int month) =>
    DateFormat.MMMM('tr_TR').format(DateTime(2000, month));

String _weekdayName(int weekday) =>
    // 3 Ocak 2000 pazartesidir.
    DateFormat.EEEE('tr_TR').format(DateTime(2000, 1, 2 + weekday));

String wrappedRange(YearSummary s) {
  final format = DateFormat('d MMMM', 'tr_TR');
  return '${format.format(s.start)} – ${format.format(s.end)}';
}

/// Yargılamayan, en çok harcanan kategoriye göre unvan.
String wrappedPersona(String categoryId) => switch (categoryId) {
  'yemek' => 'Lezzet Avcısı',
  'kafe' => 'Kahve Tutkunu',
  'ulasim' => 'Yol İnsanı',
  'faturalar' => 'Düzen Ustası',
  'market' => 'Mutfak Şefi',
  'saglik' => 'Kendine İyi Bakan',
  'eglence' => 'Keyif Ustası',
  'giyim' => 'Stil Sahibi',
  'egitim' => 'Meraklı Zihin',
  'teknoloji' => 'Teknoloji Meraklısı',
  _ => 'Çok Yönlü',
};

TextStyle _text(Color color, double size, {bool bold = true}) => TextStyle(
  fontFamily: AppTypography.fontFamily,
  fontSize: size,
  fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
  height: 1.12,
  letterSpacing: size >= 30 ? -0.8 : 0,
  color: color,
);

/// 0'dan hedefe sayan, tek satıra sığan dev rakam.
class _BigNumber extends StatelessWidget {
  const _BigNumber({
    required this.t,
    required this.value,
    required this.format,
    required this.color,
    this.size = 68,
    this.delay = 0.15,
  });

  final Animation<double> t;
  final double value;
  final String Function(double) format;
  final Color color;
  final double size;
  final double delay;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: format(value),
      excludeSemantics: true,
      child: AnimatedBuilder(
        animation: t,
        builder: (context, _) {
          final p = revealAt(t.value, delay);
          return Opacity(
            opacity: p,
            child: SizedBox(
              width: double.infinity,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(format(value * p), style: _text(color, size)),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Düz renkli, yuvarlatılmış bilgi şeridi.
class _Chip extends StatelessWidget {
  const _Chip({
    required this.icon,
    required this.label,
    required this.background,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color background;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 10),
          Flexible(child: Text(label, style: _text(color, 15))),
        ],
      ),
    );
  }
}

List<WrappedStory> buildWrappedStories(YearSummary s, String symbol) {
  String money(double v) => wrappedMoney(v, symbol);
  final stories = <WrappedStory>[_intro(s)];

  if (s.expense > 0) stories.add(_total(s, money));
  if (s.categories.isNotEmpty) stories.add(_persona(s, money));
  if (s.categories.length >= 2) stories.add(_categories(s, money));
  if (s.places.isNotEmpty) stories.add(_places(s, money));
  if (s.biggest != null) stories.add(_biggest(s, money));
  if (s.activeMonths >= 2) stories.add(_months(s, money));
  if (s.expenseCount > 0) stories.add(_habits(s, money));
  if (s.income > 0) stories.add(_balance(s, money));
  stories.add(_summary(s, symbol));
  return stories;
}

WrappedStory _intro(YearSummary s) => WrappedStory(
  background: _accent('violet'),
  ink: _dark,
  builder: (context, t) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      Reveal(
        animation: t,
        child: Text('Bir yıl, kart kart', style: _text(_dark, 20)),
      ),
      const SizedBox(height: 8),
      Reveal(
        animation: t,
        delay: 0.12,
        scale: 0.85,
        child: FittedBox(child: Text('${s.year}', style: _text(_dark, 140))),
      ),
      Reveal(
        animation: t,
        delay: 0.24,
        child: Text('Senin özetin', style: _text(_dark, 40)),
      ),
      const SizedBox(height: 24),
      Reveal(
        animation: t,
        delay: 0.4,
        child: _Chip(
          icon: CupertinoIcons.doc_text_fill,
          label: '${s.recordCount} kayıt • ${wrappedRange(s)}',
          background: _dark,
          color: _light,
        ),
      ),
    ],
  ),
);

WrappedStory _total(YearSummary s, String Function(double) money) {
  final change = s.changePercent;
  return WrappedStory(
    background: _accent('terracotta'),
    ink: _dark,
    builder: (context, t) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Reveal(
          animation: t,
          child: Text(
            s.isPartial ? 'Şimdiye kadar harcadın' : 'Bu yıl harcadın',
            style: _text(_dark, 28),
          ),
        ),
        const SizedBox(height: 16),
        _BigNumber(t: t, value: s.expense, format: money, color: _dark),
        const SizedBox(height: 20),
        Reveal(
          animation: t,
          delay: 0.35,
          child: Text(
            'Günde ortalama ${money(s.dailyAverage)}',
            style: _text(_dark, 20),
          ),
        ),
        if (change != null) ...[
          const SizedBox(height: 24),
          Reveal(
            animation: t,
            delay: 0.5,
            child: _Chip(
              icon: change > 0
                  ? CupertinoIcons.arrow_up_right
                  : CupertinoIcons.arrow_down_right,
              label:
                  'Geçen yılın aynı dönemine göre %${change.abs().round()} '
                  '${change > 0 ? 'fazla' : 'az'}',
              background: _dark,
              color: _light,
            ),
          ),
        ],
      ],
    ),
  );
}

WrappedStory _persona(YearSummary s, String Function(double) money) {
  final top = s.categories.first;
  final category = CategoryConstants.findById(top.key);
  final share = s.expense <= 0 ? 0 : (top.total / s.expense * 100).round();
  return WrappedStory(
    background: _accent('amber'),
    ink: _dark,
    builder: (context, t) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Reveal(
          animation: t,
          child: Text('Bu yılki unvanın', style: _text(_dark, 22)),
        ),
        const SizedBox(height: 24),
        Reveal(
          animation: t,
          delay: 0.15,
          scale: 0.7,
          child: Container(
            width: 148,
            height: 148,
            decoration: const BoxDecoration(
              color: _dark,
              shape: BoxShape.circle,
            ),
            child: Icon(category.icon, size: 68, color: _accent('amber')),
          ),
        ),
        const SizedBox(height: 24),
        Reveal(
          animation: t,
          delay: 0.3,
          child: Text(wrappedPersona(top.key), style: _text(_dark, 52)),
        ),
        const SizedBox(height: 16),
        Reveal(
          animation: t,
          delay: 0.45,
          child: Text(
            'En çok ${category.name} için harcadın: ${money(top.total)}, '
            'toplamın %$share kadarı.',
            style: _text(_dark, 19, bold: false),
          ),
        ),
      ],
    ),
  );
}

/// Sıralama satırı: sıra numarası, ikon, ad, tutar ve büyüyen çubuk.
class _RankRow extends StatelessWidget {
  const _RankRow({
    required this.t,
    required this.index,
    required this.leading,
    required this.title,
    required this.value,
    required this.fraction,
    required this.color,
    required this.barColor,
  });

  final Animation<double> t;
  final int index;
  final Widget leading;
  final String title;
  final String value;
  final double fraction;
  final Color color;
  final Color barColor;

  @override
  Widget build(BuildContext context) {
    final delay = 0.1 + index * 0.1;
    return Reveal(
      animation: t,
      delay: delay,
      offset: const Offset(36, 0),
      child: Padding(
        padding: const EdgeInsets.only(bottom: 18),
        child: Row(
          children: [
            SizedBox(
              width: 26,
              child: Text('${index + 1}', style: _text(color, 22)),
            ),
            const SizedBox(width: 8),
            leading,
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: _text(color, 17),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(value, style: _text(color, 15)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  AnimatedBuilder(
                    animation: t,
                    builder: (context, _) => Transform.scale(
                      scaleX:
                          fraction.clamp(0.04, 1.0) * revealAt(t.value, delay),
                      alignment: Alignment.centerLeft,
                      child: Container(
                        height: 8,
                        decoration: BoxDecoration(
                          color: barColor,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

WrappedStory _categories(YearSummary s, String Function(double) money) {
  final top = s.categories.take(5).toList();
  return WrappedStory(
    background: _dark,
    ink: _light,
    builder: (context, t) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Reveal(
          animation: t,
          child: Text('Paran en çok\nnereye gitti?', style: _text(_light, 34)),
        ),
        const SizedBox(height: 32),
        for (final (i, item) in top.indexed)
          _RankRow(
            t: t,
            index: i,
            leading: Icon(
              CategoryConstants.findById(item.key).icon,
              size: 24,
              color: CategoryConstants.findById(item.key).color,
            ),
            title: CategoryConstants.findById(item.key).name,
            value: money(item.total),
            fraction: item.total / top.first.total,
            color: _light,
            barColor: CategoryConstants.findById(item.key).color,
          ),
      ],
    ),
  );
}

WrappedStory _places(YearSummary s, String Function(double) money) {
  final top = s.places.take(3).toList();
  final visited = s.mostVisited;
  return WrappedStory(
    background: _accent('teal'),
    ink: _dark,
    builder: (context, t) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Reveal(
          animation: t,
          child: Text('Favori adreslerin', style: _text(_dark, 34)),
        ),
        const SizedBox(height: 32),
        for (final (i, place) in top.indexed)
          _RankRow(
            t: t,
            index: i,
            leading: CompanyLogoTile(
              name: place.label,
              logoPath: place.logoPath,
              size: 48,
              categoryIcon: CupertinoIcons.bag_fill,
            ),
            title: place.label,
            value: money(place.total),
            fraction: place.total / top.first.total,
            color: _dark,
            barColor: _dark,
          ),
        if (visited != null) ...[
          const SizedBox(height: 8),
          Reveal(
            animation: t,
            delay: 0.5,
            child: _Chip(
              icon: CupertinoIcons.repeat,
              label: 'En sık: ${visited.label}, ${visited.count} kez',
              background: _dark,
              color: _light,
            ),
          ),
        ],
      ],
    ),
  );
}

WrappedStory _biggest(YearSummary s, String Function(double) money) {
  final tx = s.biggest!;
  final category = CategoryConstants.findById(tx.categoryId);
  Widget line(String left, String right) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(
      children: [
        Text(left, style: _text(_dark, 15, bold: false)),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            right,
            textAlign: TextAlign.end,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: _text(_dark, 15),
          ),
        ),
      ],
    ),
  );
  return WrappedStory(
    background: _accent('rose'),
    ink: _dark,
    builder: (context, t) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Reveal(
          animation: t,
          child: Text('Yılın en büyük\nharcaması', style: _text(_dark, 34)),
        ),
        const SizedBox(height: 32),
        // Yazıcıdan çıkar gibi aşağı süzülen fiş.
        Reveal(
          animation: t,
          delay: 0.2,
          offset: const Offset(0, -48),
          child: ClipPath(
            clipper: const _ReceiptClipper(),
            child: Container(
              width: double.infinity,
              color: _light,
              padding: const EdgeInsets.fromLTRB(22, 24, 22, 32),
              child: Column(
                children: [
                  Text('TALLY • FİŞ', style: _text(_dark, 13)),
                  const SizedBox(height: 16),
                  _BigNumber(
                    t: t,
                    value: tx.amount,
                    format: money,
                    color: _dark,
                    size: 52,
                    delay: 0.3,
                  ),
                  const Divider(color: _dark, height: 28),
                  line('Ne', tx.title),
                  line('Kategori', category.name),
                  line('Tarih', DateFormat('d MMMM', 'tr_TR').format(tx.date)),
                ],
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

class _ReceiptClipper extends CustomClipper<Path> {
  const _ReceiptClipper();

  @override
  Path getClip(Size size) {
    const tooth = 14.0;
    final path = Path()
      ..lineTo(size.width, 0)
      ..lineTo(size.width, size.height - tooth);
    final count = (size.width / tooth).floor();
    final step = size.width / count;
    for (var i = 0; i < count; i++) {
      final x = size.width - i * step;
      path
        ..lineTo(x - step / 2, size.height)
        ..lineTo(x - step, size.height - tooth);
    }
    return path..close();
  }

  @override
  bool shouldReclip(_ReceiptClipper oldClipper) => false;
}

WrappedStory _months(YearSummary s, String Function(double) money) {
  final peak = s.peakMonth!;
  final highest = s.months[peak - 1];
  final calm = s.calmMonth;
  final highlight = _accent('emerald');
  return WrappedStory(
    background: _dark,
    ink: _light,
    builder: (context, t) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Reveal(
          animation: t,
          child: Text('En hareketli ayın', style: _text(_light, 22)),
        ),
        const SizedBox(height: 6),
        Reveal(
          animation: t,
          delay: 0.1,
          child: Text(_monthName(peak), style: _text(highlight, 56)),
        ),
        Reveal(
          animation: t,
          delay: 0.2,
          child: Text(money(highest), style: _text(_light, 24)),
        ),
        const SizedBox(height: 32),
        Semantics(
          label: [
            for (var m = 1; m <= 12; m++)
              if (s.months[m - 1] > 0)
                '${_monthName(m)} ${money(s.months[m - 1])}',
          ].join(', '),
          excludeSemantics: true,
          child: SizedBox(
            height: 210,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (var m = 1; m <= 12; m++)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2.5),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          if (m == peak)
                            const Icon(
                              CupertinoIcons.star_fill,
                              size: 14,
                              color: _light,
                            ),
                          const SizedBox(height: 4),
                          AnimatedBuilder(
                            animation: t,
                            builder: (context, _) => Transform.scale(
                              scaleY: revealAt(t.value, 0.15 + m * 0.032),
                              alignment: Alignment.bottomCenter,
                              child: Container(
                                height: highest <= 0
                                    ? 4
                                    : 4 + 160 * s.months[m - 1] / highest,
                                decoration: BoxDecoration(
                                  color: m == peak
                                      ? highlight
                                      : _light.withValues(alpha: 0.32),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              _monthName(m).substring(0, 3),
                              style: _text(_light, 11, bold: m == peak),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        if (calm != null) ...[
          const SizedBox(height: 24),
          Reveal(
            animation: t,
            delay: 0.55,
            child: _Chip(
              icon: CupertinoIcons.leaf_arrow_circlepath,
              label:
                  'En sakin ay: ${_monthName(calm)}, ${money(s.months[calm - 1])}',
              background: _light,
              color: _dark,
            ),
          ),
        ],
      ],
    ),
  );
}

WrappedStory _habits(YearSummary s, String Function(double) money) {
  final rows = <(IconData, String, String)>[
    (
      CupertinoIcons.calendar_today,
      _weekdayName(s.busiestWeekday!),
      'en çok harcama yaptığın gün',
    ),
    (
      CupertinoIcons.moon_stars_fill,
      '${s.noSpendDays} gün',
      'hiç harcama kaydın yok',
    ),
    if (s.receipts > 0)
      (CupertinoIcons.camera_viewfinder, '${s.receipts} fiş', 'taradın'),
    if (s.recurring > 0)
      (
        CupertinoIcons.arrow_2_circlepath,
        money(s.recurring),
        'düzenli ödemelere gitti',
      ),
  ];
  return WrappedStory(
    background: _accent('emerald'),
    ink: _dark,
    builder: (context, t) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Reveal(
          animation: t,
          child: Text('Alışkanlıkların', style: _text(_dark, 34)),
        ),
        const SizedBox(height: 28),
        for (final (i, row) in rows.indexed)
          Reveal(
            animation: t,
            delay: 0.12 + i * 0.13,
            offset: Offset(i.isEven ? -40 : 40, 0),
            child: Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: _dark,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                children: [
                  Icon(row.$1, size: 30, color: _accent('emerald')),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(row.$2, style: _text(_light, 26)),
                        const SizedBox(height: 4),
                        Text(row.$3, style: _text(_light, 14, bold: false)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    ),
  );
}

WrappedStory _balance(YearSummary s, String Function(double) money) {
  final positive = s.net >= 0;
  return WrappedStory(
    background: _accent('ocean'),
    ink: _dark,
    builder: (context, t) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Reveal(
          animation: t,
          child: Text('Gelen ve giden', style: _text(_dark, 34)),
        ),
        const SizedBox(height: 28),
        Reveal(
          animation: t,
          delay: 0.1,
          child: Text('Gelir ${money(s.income)}', style: _text(_dark, 22)),
        ),
        const SizedBox(height: 8),
        Reveal(
          animation: t,
          delay: 0.2,
          child: Text('Gider ${money(s.expense)}', style: _text(_dark, 22)),
        ),
        const Divider(color: _dark, height: 40, thickness: 2),
        Reveal(
          animation: t,
          delay: 0.3,
          child: Text(
            positive ? 'Cebinde kalan' : 'Gelirini aşan kısım',
            style: _text(_dark, 20),
          ),
        ),
        const SizedBox(height: 8),
        _BigNumber(
          t: t,
          value: s.net.abs(),
          format: money,
          color: _dark,
          delay: 0.4,
        ),
        const SizedBox(height: 20),
        Reveal(
          animation: t,
          delay: 0.55,
          child: _Chip(
            icon: positive
                ? CupertinoIcons.checkmark_seal_fill
                : CupertinoIcons.flag_fill,
            label: positive
                ? 'Güzel iş, artıda kapatıyorsun.'
                : 'Yeni yıl için bütçe limiti deneyebilirsin.',
            background: _dark,
            color: _light,
          ),
        ),
      ],
    ),
  );
}

WrappedStory _summary(YearSummary s, String symbol) => WrappedStory(
  background: _dark,
  ink: _light,
  isSummary: true,
  builder: (context, t) =>
      WrappedSummaryCard(summary: s, symbol: symbol, animation: t),
);

/// Paylaşılabilir son kart. [hideAmounts] açıkken hiçbir tutar yazılmaz.
class WrappedSummaryCard extends StatelessWidget {
  const WrappedSummaryCard({
    super.key,
    required this.summary,
    required this.symbol,
    required this.animation,
    this.hideAmounts = false,
  });

  final YearSummary summary;
  final String symbol;
  final Animation<double> animation;
  final bool hideAmounts;

  @override
  Widget build(BuildContext context) {
    final s = summary;
    final top = s.categories.isEmpty ? null : s.categories.first;
    final tiles = <(String, String, String)>[
      if (!hideAmounts)
        ('violet', 'Toplam harcama', wrappedMoney(s.expense, symbol)),
      if (hideAmounts) ('violet', 'Kayıt sayısı', '${s.recordCount}'),
      if (top != null)
        ('amber', 'En çok', CategoryConstants.findById(top.key).name),
      if (s.places.isNotEmpty) ('teal', 'Favori adres', s.places.first.label),
      if (s.peakMonth != null)
        ('terracotta', 'Hareketli ay', _monthName(s.peakMonth!)),
      ('emerald', 'Harcamasız gün', '${s.noSpendDays}'),
      if (top != null) ('rose', 'Unvanın', wrappedPersona(top.key)),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Reveal(
          animation: animation,
          child: Text('${s.year} özetim', style: _text(_light, 40)),
        ),
        const SizedBox(height: 4),
        Reveal(
          animation: animation,
          delay: 0.05,
          child: Text(
            'Tally • ${wrappedRange(s)}',
            style: _text(_light, 14, bold: false),
          ),
        ),
        const SizedBox(height: 20),
        LayoutBuilder(
          builder: (context, box) => Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final (i, tile) in tiles.indexed)
                Reveal(
                  animation: animation,
                  delay: 0.1 + i * 0.08,
                  scale: 0.85,
                  child: Container(
                    width: (box.maxWidth - 10) / 2,
                    constraints: const BoxConstraints(minHeight: 112),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: _accent(tile.$1),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(tile.$2, style: _text(_dark, 13, bold: false)),
                        const SizedBox(height: 28),
                        SizedBox(
                          width: double.infinity,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(tile.$3, style: _text(_dark, 24)),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
