import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../app/theme/app_colors.dart';
import '../../../core/constants/category_icons.dart';
import '../../../data/models/category.dart';
import '../../../widgets/ui/app_motion.dart';
import '../../../widgets/ui/company_logo_tile.dart';
import '../models/year_summary.dart';
import 'wrapped_motion.dart';

/// Tek bir hikâye kartı: düz zemin rengi, yazı rengi ve içeriği.
class WrappedStory {
  const WrappedStory({
    required this.id,
    required this.background,
    required this.ink,
    required this.builder,
  });

  /// 'intro', 'quiz', 'summary' gibi sabit ad.
  final String id;
  final Color background;
  final Color ink;
  final Widget Function(BuildContext context, Animation<double> t) builder;
}

const _dark = AppColors.darkBackground;
const _light = AppColors.darkPrimary;

Color _accent(String id) =>
    AppColors.accentPresets.firstWhere((p) => p.id == id).dark;

/// Kuruşsuz tutar; [hidden] ise rakam yerine nokta gösterilir.
String wrappedMoney(double value, String symbol, {bool hidden = false}) {
  if (hidden) return '$symbol •••';
  return NumberFormat.currency(
    locale: 'tr_TR',
    symbol: symbol,
    decimalDigits: 0,
  ).format(value);
}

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

/// Tahmin oyununun üç seçeneği: doğru yanıt ve iki çeldirici.
List<CategoryItem> wrappedQuizOptions(YearSummary s) {
  final ids = [
    for (final c in s.categories.take(3)) CategoryConstants.findById(c.key).id,
  ];
  for (final c in CategoryConstants.expenseCategories) {
    if (ids.length >= 3) break;
    if (!ids.contains(c.id)) ids.add(c.id);
  }
  final options = [for (final id in ids) CategoryConstants.findById(id)]
    ..shuffle(math.Random(s.year));
  return options;
}

TextStyle _text(Color color, double size, {bool bold = true}) =>
    wrappedText(color, size, bold: bold);

/// Düz renkli, yuvarlatılmış bilgi şeridi.
class _Chip extends StatelessWidget {
  const _Chip({
    required this.icon,
    required this.label,
    this.background = _dark,
    this.color = _light,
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

Widget _column(List<Widget> children) => Column(
  crossAxisAlignment: CrossAxisAlignment.start,
  mainAxisSize: MainAxisSize.min,
  children: children,
);

/// Verisi olan kartları sırayla kurar.
///
/// [money] tutarları biçimler (gizleme burada yapılır). [answer] tahmin
/// kartında seçilen kategori, yoksa null.
List<WrappedStory> buildWrappedStories(
  YearSummary s, {
  required String Function(double) money,
  String? answer,
  void Function(String categoryId)? onAnswer,
}) => [
  _intro(s),
  if (s.expense > 0) _total(s, money),
  if (s.categories.isNotEmpty) _quiz(s, answer, onAnswer),
  if (s.categories.isNotEmpty) _persona(s, money),
  if (s.categories.length >= 2) _categories(s, money),
  if (s.places.isNotEmpty) _places(s, money),
  if (s.biggest != null) _biggest(s, money),
  if (s.activeMonths >= 2) _months(s, money),
  if (s.daily.isNotEmpty) _days(s),
  if (s.expenseCount > 0) _habits(s, money),
  if (s.income > 0) _balance(s, money),
  _summary(s, money),
];

WrappedStory _intro(YearSummary s) => WrappedStory(
  id: 'intro',
  background: _accent('violet'),
  ink: _dark,
  builder: (context, t) => _column([
    KineticText('Bir yıl, kart kart', animation: t, style: _text(_dark, 20)),
    const SizedBox(height: 4),
    Odometer(
      text: '${s.year}',
      animation: t,
      color: _dark,
      size: 140,
      delay: 0.05,
    ),
    KineticText(
      'Senin özetin',
      animation: t,
      style: _text(_dark, 40),
      delay: 0.2,
    ),
    const SizedBox(height: 16),
    CoinStack(
      animation: t,
      colors: [
        _accent('amber'),
        _accent('teal'),
        _accent('rose'),
        _accent('emerald'),
      ],
    ),
    const SizedBox(height: 20),
    Reveal(
      animation: t,
      delay: 0.55,
      child: _Chip(
        icon: CupertinoIcons.doc_text_fill,
        label: '${s.recordCount} kayıt • ${wrappedRange(s)}',
      ),
    ),
  ]),
);

WrappedStory _total(YearSummary s, String Function(double) money) {
  final change = s.changePercent;
  return WrappedStory(
    id: 'total',
    background: _accent('terracotta'),
    ink: _dark,
    builder: (context, t) => _column([
      KineticText(
        s.isPartial ? 'Şimdiye kadar harcadın' : 'Bu yıl harcadın',
        animation: t,
        style: _text(_dark, 32),
      ),
      const SizedBox(height: 16),
      Odometer(text: money(s.expense), animation: t, color: _dark, size: 76),
      const SizedBox(height: 24),
      Reveal(
        animation: t,
        delay: 0.45,
        child: Row(
          children: [
            Expanded(
              child: _Stat(value: money(s.dailyAverage), label: 'günde'),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _Stat(value: '${s.expenseCount}', label: 'harcama'),
            ),
          ],
        ),
      ),
      if (change != null) ...[
        const SizedBox(height: 12),
        Reveal(
          animation: t,
          delay: 0.55,
          child: _Chip(
            icon: change > 0
                ? CupertinoIcons.arrow_up_right
                : CupertinoIcons.arrow_down_right,
            label:
                'Geçen yılın aynı dönemine göre %${change.abs().round()} '
                '${change > 0 ? 'fazla' : 'az'}',
          ),
        ),
      ],
    ]),
  );
}

/// Koyu kutuda tek rakam ve açıklaması.
class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label, this.color = _dark});

  final String value;
  final String label;

  /// Kutu rengi; koyu kartta yüzey tonu verilir.
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: double.infinity,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(value, style: _text(_light, 28)),
            ),
          ),
          const SizedBox(height: 4),
          Text(label, style: _text(_light, 14, bold: false)),
        ],
      ),
    );
  }
}

WrappedStory _quiz(
  YearSummary s,
  String? answer,
  void Function(String)? onAnswer,
) {
  final correct = CategoryConstants.findById(s.categories.first.key).id;
  final options = wrappedQuizOptions(s);
  return WrappedStory(
    id: 'quiz',
    background: _dark,
    ink: _light,
    builder: (context, t) => _column([
      Reveal(
        animation: t,
        child: _Chip(
          icon: CupertinoIcons.question_circle_fill,
          label: 'Tahmin et',
          background: _accent('amber'),
          color: _dark,
        ),
      ),
      const SizedBox(height: 16),
      KineticText(
        'Sence en çok neye harcadın?',
        animation: t,
        style: _text(_light, 38),
      ),
      const SizedBox(height: 28),
      for (final (i, option) in options.indexed)
        Reveal(
          animation: t,
          delay: 0.25 + i * 0.1,
          offset: const Offset(0, 44),
          child: _QuizOption(
            option: option,
            answered: answer != null,
            picked: answer == option.id,
            correct: option.id == correct,
            onTap: () => onAnswer?.call(option.id),
          ),
        ),
      SizedBox(
        height: 56,
        child: answer == null
            ? null
            : Semantics(
                liveRegion: true,
                child: Text(
                  answer == correct
                      ? 'Bildin! Kendini iyi tanıyorsun.'
                      : 'Sürpriz! Doğrusu '
                            '${CategoryConstants.findById(correct).name}.',
                  style: _text(_light, 20),
                ),
              ),
      ),
    ]),
  );
}

class _QuizOption extends StatelessWidget {
  const _QuizOption({
    required this.option,
    required this.answered,
    required this.picked,
    required this.correct,
    required this.onTap,
  });

  final CategoryItem option;
  final bool answered;
  final bool picked;
  final bool correct;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final highlight = answered && correct;
    final background = highlight ? _accent('emerald') : AppColors.darkSurface;
    final ink = highlight ? _dark : _light;
    final wrong = answered && picked && !correct;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Semantics(
        button: true,
        enabled: !answered,
        selected: picked,
        child: AppPressable(
          onTap: answered ? null : onTap,
          child: AnimatedOpacity(
            duration: AppMotion.durationOf(context, AppMotion.base),
            opacity: answered && !correct && !picked ? 0.45 : 1,
            child: AnimatedContainer(
              duration: AppMotion.durationOf(context, AppMotion.base),
              constraints: const BoxConstraints(minHeight: 64),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
              decoration: BoxDecoration(
                color: background,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: wrong ? _light : Colors.transparent,
                  width: 2,
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    option.icon,
                    size: 26,
                    color: highlight ? _dark : option.color,
                  ),
                  const SizedBox(width: 14),
                  Expanded(child: Text(option.name, style: _text(ink, 20))),
                  // Renk tek başına anlam taşımaz: doğru/yanlış simgesi.
                  if (highlight)
                    Icon(
                      CupertinoIcons.checkmark_circle_fill,
                      color: ink,
                      semanticLabel: 'Doğru yanıt',
                    ),
                  if (wrong)
                    Icon(
                      CupertinoIcons.xmark_circle_fill,
                      color: ink,
                      semanticLabel: 'Yanlış',
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

WrappedStory _persona(YearSummary s, String Function(double) money) {
  final top = s.categories.first;
  final category = CategoryConstants.findById(top.key);
  final share = s.expense <= 0 ? 0 : (top.total / s.expense * 100).round();
  Widget face(Color color, List<Widget> children) => Container(
    width: double.infinity,
    height: 390,
    padding: const EdgeInsets.all(24),
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(32),
      border: Border.all(color: _dark, width: 4),
    ),
    child: FittedBox(
      fit: BoxFit.scaleDown,
      child: SizedBox(
        width: 260,
        child: Column(mainAxisSize: MainAxisSize.min, children: children),
      ),
    ),
  );
  return WrappedStory(
    id: 'persona',
    background: _accent('amber'),
    ink: _dark,
    builder: (context, t) => _column([
      KineticText('Bu yılki unvanın', animation: t, style: _text(_dark, 30)),
      const SizedBox(height: 20),
      FlipReveal(
        animation: t,
        back: face(_dark, [Text('?', style: _text(_accent('amber'), 150))]),
        front: face(_light, [
          Container(
            width: 128,
            height: 128,
            decoration: const BoxDecoration(
              color: _dark,
              shape: BoxShape.circle,
            ),
            child: Icon(category.icon, size: 60, color: _accent('amber')),
          ),
          const SizedBox(height: 20),
          Text(
            wrappedPersona(top.key),
            textAlign: TextAlign.center,
            style: _text(_dark, 38),
          ),
          const SizedBox(height: 14),
          Text(
            '${category.name}: ${money(top.total)}\nToplamın %$share kadarı',
            textAlign: TextAlign.center,
            style: _text(_dark, 17, bold: false),
          ),
        ]),
      ),
    ]),
  );
}

/// Sıralama satırı: sıra numarası, ikon, ad, tutar ve büyüyen çubuk.
class _RankRow extends StatelessWidget {
  const _RankRow({
    required this.t,
    required this.index,
    required this.item,
    required this.value,
    required this.fraction,
    required this.share,
  });

  final Animation<double> t;
  final int index;
  final CategoryItem item;
  final String value;
  final double fraction;
  final int share;

  @override
  Widget build(BuildContext context) {
    final delay = 0.15 + index * 0.09;
    return Reveal(
      animation: t,
      delay: delay,
      offset: const Offset(48, 0),
      child: Padding(
        padding: const EdgeInsets.only(bottom: 18),
        child: Row(
          children: [
            SizedBox(
              width: 30,
              child: Text(
                '${index + 1}',
                style: _text(index == 0 ? item.color : _light, 26),
              ),
            ),
            Icon(item.icon, size: 26, color: item.color),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: _text(_light, 18),
                  ),
                  const SizedBox(height: 2),
                  Text('$value  •  %$share', style: _text(_light, 14)),
                  const SizedBox(height: 6),
                  AnimatedBuilder(
                    animation: t,
                    builder: (context, _) => Transform.scale(
                      scaleX:
                          fraction.clamp(0.04, 1.0) * revealAt(t.value, delay),
                      alignment: Alignment.centerLeft,
                      child: Container(
                        height: 12,
                        decoration: BoxDecoration(
                          color: item.color,
                          borderRadius: BorderRadius.circular(6),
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
    id: 'categories',
    background: _dark,
    ink: _light,
    builder: (context, t) => _column([
      KineticText(
        'Paran en çok nereye gitti?',
        animation: t,
        style: _text(_light, 36),
      ),
      const SizedBox(height: 32),
      for (final (i, item) in top.indexed)
        _RankRow(
          t: t,
          index: i,
          item: CategoryConstants.findById(item.key),
          value: money(item.total),
          fraction: item.total / top.first.total,
          share: (item.total / s.expense * 100).round(),
        ),
    ]),
  );
}

WrappedStory _places(YearSummary s, String Function(double) money) {
  final top = s.places.take(3).toList();
  final visited = s.mostVisited;
  // Podyum dizilişi: ikinci, birinci, üçüncü.
  final order = [if (top.length > 1) 1, 0, if (top.length > 2) 2];
  const heights = [190.0, 140.0, 104.0];
  return WrappedStory(
    id: 'places',
    background: _accent('teal'),
    ink: _dark,
    builder: (context, t) => _column([
      KineticText('Favori adreslerin', animation: t, style: _text(_dark, 36)),
      const SizedBox(height: 32),
      Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (final rank in order)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 5),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Reveal(
                      animation: t,
                      delay: 0.55 - rank * 0.1,
                      scale: 0.6,
                      alignment: Alignment.center,
                      offset: const Offset(0, -36),
                      child: CompanyLogoTile(
                        name: top[rank].label,
                        logoPath: top[rank].logoPath,
                        size: rank == 0 ? 76 : 60,
                        categoryIcon: CupertinoIcons.bag_fill,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      top[rank].label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: _text(_dark, 15),
                    ),
                    const SizedBox(height: 8),
                    AnimatedBuilder(
                      animation: t,
                      builder: (context, child) => Transform.scale(
                        scaleY: revealAt(t.value, 0.4 - rank * 0.1),
                        alignment: Alignment.bottomCenter,
                        child: child,
                      ),
                      child: Container(
                        height: heights[rank],
                        width: double.infinity,
                        padding: const EdgeInsets.fromLTRB(6, 12, 6, 8),
                        decoration: const BoxDecoration(
                          color: _dark,
                          borderRadius: BorderRadius.vertical(
                            top: Radius.circular(18),
                          ),
                        ),
                        child: Column(
                          children: [
                            Text('${rank + 1}', style: _text(_light, 34)),
                            const Spacer(),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                money(top[rank].total),
                                style: _text(_light, 14),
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
        ],
      ),
      if (visited != null) ...[
        const SizedBox(height: 20),
        Reveal(
          animation: t,
          delay: 0.6,
          child: _Chip(
            icon: CupertinoIcons.repeat,
            label: 'En sık uğradığın: ${visited.label}, ${visited.count} kez',
          ),
        ),
      ],
    ]),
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
    id: 'biggest',
    background: _accent('rose'),
    ink: _dark,
    builder: (context, t) => _column([
      KineticText(
        'Yılın en büyük harcaması',
        animation: t,
        style: _text(_dark, 36),
      ),
      const SizedBox(height: 28),
      // Yazıcı ağzı ve satır satır çıkan fiş.
      Container(
        height: 12,
        decoration: BoxDecoration(
          color: _dark,
          borderRadius: BorderRadius.circular(6),
        ),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10),
        child: AnimatedBuilder(
          animation: t,
          builder: (context, child) {
            // Termal yazıcı gibi basamaklı ilerler.
            final p = ((t.value - 0.15) / 0.6).clamp(0.0, 1.0);
            return ClipRect(
              clipper: _PrintClipper((p * 14).ceil() / 14),
              child: child,
            );
          },
          child: ClipPath(
            clipper: const _ReceiptClipper(),
            child: Container(
              width: double.infinity,
              color: _light,
              padding: const EdgeInsets.fromLTRB(22, 20, 22, 32),
              child: Column(
                children: [
                  Text('TALLY • FİŞ', style: _text(_dark, 13)),
                  const SizedBox(height: 16),
                  Odometer(
                    text: money(tx.amount),
                    animation: t,
                    color: _dark,
                    size: 52,
                    delay: 0.35,
                    alignment: Alignment.center,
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
      ),
    ]),
  );
}

class _PrintClipper extends CustomClipper<Rect> {
  const _PrintClipper(this.fraction);

  final double fraction;

  @override
  Rect getClip(Size size) =>
      Rect.fromLTWH(0, 0, size.width, size.height * fraction);

  @override
  bool shouldReclip(_PrintClipper old) => old.fraction != fraction;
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
    id: 'months',
    background: _dark,
    ink: _light,
    builder: (context, t) => _column([
      KineticText('En hareketli ayın', animation: t, style: _text(_light, 24)),
      const SizedBox(height: 6),
      KineticText(
        _monthName(peak),
        animation: t,
        style: _text(highlight, 60),
        delay: 0.12,
      ),
      Odometer(
        text: money(highest),
        animation: t,
        color: _light,
        size: 30,
        delay: 0.25,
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
          height: 220,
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
                          Reveal(
                            animation: t,
                            delay: 0.6,
                            offset: const Offset(0, -14),
                            child: const Icon(
                              CupertinoIcons.star_fill,
                              size: 16,
                              color: _light,
                            ),
                          ),
                        const SizedBox(height: 4),
                        AnimatedBuilder(
                          animation: t,
                          builder: (context, _) => Transform.scale(
                            scaleY: revealAt(t.value, 0.15 + m * 0.03),
                            alignment: Alignment.bottomCenter,
                            child: Container(
                              height: highest <= 0
                                  ? 4
                                  : 4 + 170 * s.months[m - 1] / highest,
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
      const SizedBox(height: 24),
      Reveal(
        animation: t,
        delay: 0.55,
        child: Row(
          children: [
            Expanded(
              child: _Stat(
                value: money(s.expense / s.activeMonths),
                label: 'aylık ortalama',
                color: AppColors.darkSurface,
              ),
            ),
            if (calm != null) ...[
              const SizedBox(width: 10),
              Expanded(
                child: _Stat(
                  value: _monthName(calm),
                  label: 'en sakin ay',
                  color: AppColors.darkSurface,
                ),
              ),
            ],
          ],
        ),
      ),
    ]),
  );
}

/// Ay ay, gün gün harcama haritası.
WrappedStory _days(YearSummary s) => WrappedStory(
  id: 'days',
  background: _accent('ocean'),
  ink: _dark,
  builder: (context, t) => _column([
    KineticText('Yılın, gün gün', animation: t, style: _text(_dark, 36)),
    const SizedBox(height: 20),
    Semantics(
      label:
          'Gün haritası: ${s.daily.length} gün harcama var, '
          '${s.noSpendDays} gün yok.',
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 14, 12, 12),
        decoration: BoxDecoration(
          color: _dark,
          borderRadius: BorderRadius.circular(24),
        ),
        child: Column(
          children: [
            for (var m = 1; m <= 12; m++)
              Row(
                children: [
                  SizedBox(
                    width: 30,
                    child: ExcludeSemantics(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          _monthName(m).substring(0, 3),
                          style: _text(_light, 11, bold: false),
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: CustomPaint(
                      size: const Size(double.infinity, 17),
                      painter: _MonthDaysPainter(s, m, t),
                    ),
                  ),
                ],
              ),
            const SizedBox(height: 10),
            // Boyut da anlam taşır; yalnız renge bağlı değildir.
            ExcludeSemantics(
              child: Text(
                'nokta: harcama yok   •   büyük kare: çok harcama',
                style: _text(_light, 11, bold: false),
              ),
            ),
          ],
        ),
      ),
    ),
    const SizedBox(height: 16),
    Reveal(
      animation: t,
      delay: 0.55,
      child: Row(
        children: [
          Expanded(
            child: _Stat(
              value: '${s.noSpendDays} gün',
              label: 'harcama kaydı yok',
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _Stat(
              value: '${s.longestNoSpendStreak} gün',
              label: 'en uzun sakin seri',
            ),
          ),
        ],
      ),
    ),
  ]),
);

class _MonthDaysPainter extends CustomPainter {
  _MonthDaysPainter(this.summary, this.month, this.animation)
    : super(repaint: animation);

  final YearSummary summary;
  final int month;
  final Animation<double> animation;

  @override
  void paint(Canvas canvas, Size size) {
    final amounts = summary.daily.values.toList()..sort();
    final low = amounts[amounts.length ~/ 3];
    final high = amounts[amounts.length * 2 ~/ 3];
    final cell = size.width / 31;
    final first = DateTime.utc(
      summary.start.year,
      summary.start.month,
      summary.start.day,
    );
    final last = DateTime.utc(
      summary.end.year,
      summary.end.month,
      summary.end.day,
    );
    final days = DateTime.utc(summary.year, month + 1, 0).day;
    for (var d = 1; d <= days; d++) {
      final date = DateTime.utc(summary.year, month, d);
      // Soldan sağa, yukarıdan aşağıya akan dalga.
      final p = revealAt(animation.value, 0.1 + month * 0.018 + d * 0.008);
      if (p <= 0) continue;
      final center = Offset((d - 0.5) * cell, size.height / 2);
      final amount = summary.daily[date];
      if (amount == null) {
        final tracked = !date.isBefore(first) && !date.isAfter(last);
        canvas.drawCircle(
          center,
          1.6 * p,
          Paint()..color = _light.withValues(alpha: tracked ? 0.45 : 0.14),
        );
        continue;
      }
      final level = amount <= low
          ? 0.52
          : amount <= high
          ? 0.72
          : 0.94;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCircle(center: center, radius: cell * level / 2 * p),
          const Radius.circular(2),
        ),
        Paint()..color = _accent('amber'),
      );
    }
  }

  @override
  bool shouldRepaint(_MonthDaysPainter old) =>
      old.summary != summary || old.month != month;
}

WrappedStory _habits(YearSummary s, String Function(double) money) {
  final rows = <(IconData, String, String)>[
    (
      CupertinoIcons.calendar_today,
      _weekdayName(s.busiestWeekday!),
      'en çok harcama yaptığın gün',
    ),
    (
      CupertinoIcons.square_stack_3d_up_fill,
      '${s.recordCount} kayıt',
      'bu yıl Tally\'ye girdi',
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
    id: 'habits',
    background: _accent('emerald'),
    ink: _dark,
    builder: (context, t) => _column([
      KineticText('Alışkanlıkların', animation: t, style: _text(_dark, 36)),
      const SizedBox(height: 28),
      for (final (i, row) in rows.indexed)
        Reveal(
          animation: t,
          delay: 0.15 + i * 0.12,
          offset: Offset(i.isEven ? -56 : 56, 0),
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
    ]),
  );
}

WrappedStory _balance(YearSummary s, String Function(double) money) {
  final positive = s.net >= 0;
  final total = math.max(s.income, s.expense);
  Widget bar(Animation<double> t, String label, double value, double delay) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('$label ${money(value)}', style: _text(_dark, 20)),
            const SizedBox(height: 8),
            AnimatedBuilder(
              animation: t,
              builder: (context, _) => Transform.scale(
                scaleX:
                    (value / total).clamp(0.02, 1.0) * revealAt(t.value, delay),
                alignment: Alignment.centerLeft,
                child: Container(
                  height: 22,
                  decoration: BoxDecoration(
                    color: _dark,
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
  return WrappedStory(
    id: 'balance',
    background: _accent('violet'),
    ink: _dark,
    builder: (context, t) => _column([
      KineticText('Gelen ve giden', animation: t, style: _text(_dark, 36)),
      const SizedBox(height: 28),
      bar(t, 'Gelir', s.income, 0.15),
      bar(t, 'Gider', s.expense, 0.28),
      const SizedBox(height: 14),
      Reveal(
        animation: t,
        delay: 0.4,
        child: Text(
          positive ? 'Cebinde kalan' : 'Gelirini aşan kısım',
          style: _text(_dark, 20),
        ),
      ),
      const SizedBox(height: 8),
      Odometer(
        text: money(s.net.abs()),
        animation: t,
        color: _dark,
        size: 68,
        delay: 0.45,
      ),
      const SizedBox(height: 20),
      Reveal(
        animation: t,
        delay: 0.6,
        child: _Chip(
          icon: positive
              ? CupertinoIcons.checkmark_seal_fill
              : CupertinoIcons.flag_fill,
          label: positive
              ? 'Güzel iş, artıda kapatıyorsun.'
              : 'Yeni yıl için bütçe limiti deneyebilirsin.',
        ),
      ),
    ]),
  );
}

WrappedStory _summary(YearSummary s, String Function(double) money) {
  final top = s.categories.isEmpty ? null : s.categories.first;
  final tiles = <(String, String, String)>[
    ('violet', 'Toplam harcama', money(s.expense)),
    if (top != null)
      ('amber', 'En çok', CategoryConstants.findById(top.key).name),
    if (s.places.isNotEmpty) ('teal', 'Favori adres', s.places.first.label),
    if (s.peakMonth != null)
      ('terracotta', 'Hareketli ay', _monthName(s.peakMonth!)),
    ('emerald', 'Harcamasız gün', '${s.noSpendDays}'),
    // İki satırda daha büyük okunur.
    if (top != null)
      ('rose', 'Unvanın', wrappedPersona(top.key).replaceFirst(' ', '\n')),
  ];
  return WrappedStory(
    id: 'summary',
    background: _dark,
    ink: _light,
    builder: (context, t) => _column([
      KineticText('${s.year} özetim', animation: t, style: _text(_light, 42)),
      const SizedBox(height: 4),
      Reveal(
        animation: t,
        delay: 0.05,
        child: Text(wrappedRange(s), style: _text(_light, 14, bold: false)),
      ),
      const SizedBox(height: 20),
      LayoutBuilder(
        builder: (context, box) => Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final (i, tile) in tiles.indexed)
              Reveal(
                animation: t,
                delay: 0.1 + i * 0.08,
                scale: 0.8,
                offset: Offset(i.isEven ? -30 : 30, 20),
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
                      const SizedBox(height: 16),
                      // Uzun işletme adı küçülmek yerine iki satıra iner.
                      if (tile.$3.length > 14 && !tile.$3.contains('\n'))
                        Text(
                          tile.$3,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: _text(_dark, 18),
                        )
                      else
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
    ]),
  );
}
