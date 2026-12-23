import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/constants/category_icons.dart';
import '../../../data/repositories/transaction_repository.dart';
import '../../../widgets/ui/app_motion.dart';
import '../../settings/controllers/settings_controller.dart';
import '../models/year_summary.dart';
import '../widgets/wrapped_motion.dart';
import '../widgets/wrapped_stories.dart';

/// Tam ekran, hikâye biçiminde yıllık özet.
///
/// Sağa dokun veya sola kaydır: ileri. Sol kenar / sağa kaydır: geri.
/// Basılı tut: durdur. Aşağı kaydır: kapat.
/// Hareket azaltma veya ekran okuyucu açıkken kartlar kendiliğinden geçmez.
class WrappedView extends StatefulWidget {
  const WrappedView({super.key, this.year});

  /// Boşsa rota argümanı, o da yoksa içinde bulunulan yıl.
  final int? year;

  @override
  State<WrappedView> createState() => _WrappedViewState();
}

class _WrappedViewState extends State<WrappedView>
    with SingleTickerProviderStateMixin {
  static const _cardDuration = Duration(seconds: 7);
  static const _afterAnswer = Duration(seconds: 3);

  late final YearSummary _summary;
  late final String _symbol;
  late final AnimationController _timer =
      AnimationController(vsync: this, duration: _cardDuration)
        ..addStatusListener((status) {
          if (status == AnimationStatus.completed) _go(_index + 1);
        });

  /// Paylaşmadan önce giriş animasyonunu tamamlatmak için.
  final _finish = ValueNotifier<int>(0);
  final _capture = GlobalKey();
  List<WrappedStory> _stories = const [];
  int _index = 0;

  /// Baştan izlerken kartların yeniden oynaması için.
  int _run = 0;
  bool _forward = true;
  bool _auto = true;
  bool _holding = false;
  bool _hidden = false;
  bool _sharing = false;
  String? _answer;

  @override
  void initState() {
    super.initState();
    final argument = Get.arguments;
    final year =
        widget.year ?? (argument is int ? argument : DateTime.now().year);
    _summary = YearSummary.from(
      Get.find<TransactionRepository>().getAll(),
      year: year,
    );
    _symbol = Get.find<SettingsController>().currencySymbol.value;
    _buildStories();
  }

  void _buildStories() {
    if (_summary.isEmpty) return;
    _stories = buildWrappedStories(
      _summary,
      money: (v) => wrappedMoney(v, _symbol, hidden: _hidden),
      answer: _answer,
      onAnswer: _onAnswer,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _auto =
        !AppMotion.reduced(context) &&
        !MediaQuery.accessibleNavigationOf(context);
    if (_auto) {
      _play();
    } else {
      _timer.stop();
    }
  }

  @override
  void dispose() {
    _timer.dispose();
    _finish.dispose();
    super.dispose();
  }

  bool get _isLast => _index == _stories.length - 1;

  /// Son kartta ve yanıtlanmamış tahmin kartında süre işlemez.
  bool get _timed =>
      _auto && !_isLast && !(_stories[_index].id == 'quiz' && _answer == null);

  void _play() {
    if (_stories.isNotEmpty && _timed && !_holding && !_sharing) {
      _timer.forward();
    }
  }

  void _go(int index) {
    if (index < 0 || index >= _stories.length || index == _index) return;
    setState(() {
      _forward = index > _index;
      _index = index;
    });
    _timer
      ..duration = _cardDuration
      ..reset();
    _play();
  }

  void _onAnswer(String categoryId) {
    HapticFeedback.mediumImpact();
    setState(() {
      _answer = categoryId;
      _buildStories();
    });
    _timer
      ..duration = _afterAnswer
      ..reset();
    _play();
  }

  void _replay() {
    setState(() {
      _run++;
      _answer = null;
      _forward = false;
      _index = 0;
      _buildStories();
    });
    _timer
      ..duration = _cardDuration
      ..reset();
    _play();
  }

  void _hold(bool value) {
    setState(() => _holding = value);
    value ? _timer.stop() : _play();
  }

  void _toggleHidden() {
    setState(() {
      _hidden = !_hidden;
      _buildStories();
    });
  }

  /// Açık olan kartı zemin rengi ve başlığıyla PNG yapıp paylaşır.
  Future<void> _share() async {
    if (_sharing) return;
    setState(() => _sharing = true);
    _timer.stop();
    final story = _stories[_index];
    try {
      _finish.value++;
      await WidgetsBinding.instance.endOfFrame;
      final boundary =
          _capture.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      const ratio = 3.0;
      final content = await boundary.toImage(pixelRatio: ratio);
      const header = 56.0 * ratio;
      final width = content.width.toDouble();
      final height = content.height + header;
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder)
        ..drawRect(
          Rect.fromLTWH(0, 0, width, height),
          Paint()..color = story.background,
        )
        ..drawImage(content, const Offset(0, header), Paint());
      TextPainter(
          text: TextSpan(
            text: 'Tally • ${_summary.year}',
            style: wrappedText(story.ink, 17 * ratio),
          ),
          textDirection: TextDirection.ltr,
        )
        ..layout()
        ..paint(canvas, const Offset(24 * ratio, 20 * ratio));
      final picture = recorder.endRecording();
      final image = await picture.toImage(width.round(), height.round());
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      content.dispose();
      image.dispose();
      picture.dispose();
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/tally_${_summary.year}_${story.id}.png');
      await file.writeAsBytes(data!.buffer.asUint8List(), flush: true);
      await Share.shareXFiles([XFile(file.path, mimeType: 'image/png')]);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Kart paylaşılamadı. Tekrar dene.')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _sharing = false);
        _play();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_stories.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: Text('${_summary.year} Özeti')),
        body: const Center(child: Text('Bu yıl için henüz kayıt yok.')),
      );
    }

    final story = _stories[_index];
    final onDark = story.ink == AppColors.darkPrimary;
    // Basılı tutunca düğmeler çekilir, yalnız kart kalır.
    Widget chrome(Widget child) => AnimatedOpacity(
      opacity: _holding ? 0 : 1,
      duration: AppMotion.durationOf(context, AppMotion.fast),
      child: child,
    );

    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.3,
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: onDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
        child: Scaffold(
          backgroundColor: story.background,
          body: Stack(
            fit: StackFit.expand,
            children: [
              WipeBackground(color: story.background, forward: _forward),
              ShapeBackdrop(color: story.ink, variant: _index),
              SafeArea(
                child: Column(
                  children: [
                    chrome(
                      _Progress(
                        count: _stories.length,
                        index: _index,
                        timer: _timer,
                        color: story.ink,
                        timed: _timed,
                      ),
                    ),
                    chrome(_header(story)),
                    Expanded(child: _card(story)),
                    if (_isLast)
                      _actions(story)
                    else
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Visibility(
                          visible: _index == 0,
                          maintainSize: true,
                          maintainAnimation: true,
                          maintainState: true,
                          child: Text(
                            'Devam etmek için dokun',
                            style: AppTypography.subhead(color: story.ink),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _header(WrappedStory story) {
    Widget button(String tooltip, IconData icon, VoidCallback? onPressed) =>
        IconButton(
          tooltip: tooltip,
          iconSize: 22,
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          icon: Icon(icon, color: story.ink),
          onPressed: onPressed,
        );
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 4, 8, 0),
      child: Row(
        children: [
          Expanded(
            child: Text(
              'Tally • ${_summary.year}',
              style: AppTypography.headline(color: story.ink),
            ),
          ),
          button(
            _hidden ? 'Tutarları göster' : 'Tutarları gizle',
            _hidden ? CupertinoIcons.eye_slash_fill : CupertinoIcons.eye,
            _toggleHidden,
          ),
          button(
            'Bu kartı paylaş',
            CupertinoIcons.share,
            _sharing ? null : _share,
          ),
          button(
            'Kapat',
            CupertinoIcons.xmark,
            () => Navigator.of(context).maybePop(),
          ),
        ],
      ),
    );
  }

  Widget _card(WrappedStory story) {
    return LayoutBuilder(
      builder: (context, box) => Semantics(
        customSemanticsActions: {
          const CustomSemanticsAction(label: 'Sonraki kart'): () =>
              _go(_index + 1),
          const CustomSemanticsAction(label: 'Önceki kart'): () =>
              _go(_index - 1),
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: (details) => _go(
            details.localPosition.dx < box.maxWidth * 0.3
                ? _index - 1
                : _index + 1,
          ),
          onLongPressStart: (_) => _hold(true),
          onLongPressEnd: (_) => _hold(false),
          onLongPressCancel: () {
            if (_holding) _hold(false);
          },
          onHorizontalDragEnd: (details) {
            final speed = details.primaryVelocity ?? 0;
            if (speed.abs() > 200) _go(_index + (speed < 0 ? 1 : -1));
          },
          onVerticalDragEnd: (details) {
            if ((details.primaryVelocity ?? 0) > 600) {
              Navigator.of(context).maybePop();
            }
          },
          child: Stack(
            fit: StackFit.expand,
            children: [
              RepaintBoundary(
                key: _capture,
                child: AnimatedSwitcher(
                  duration: AppMotion.durationOf(context, AppMotion.base),
                  reverseDuration: AppMotion.durationOf(
                    context,
                    const Duration(milliseconds: 140),
                  ),
                  transitionBuilder: (child, animation) => FadeTransition(
                    opacity: animation,
                    child: ScaleTransition(
                      scale: Tween<double>(begin: 0.93, end: 1).animate(
                        CurvedAnimation(parent: animation, curve: wrappedCurve),
                      ),
                      child: child,
                    ),
                  ),
                  child: _StoryCard(
                    key: ValueKey('wrapped-$_run-${story.id}'),
                    story: story,
                    finish: _finish,
                  ),
                ),
              ),
              if (_celebrates(story))
                Confetti(
                  key: ValueKey('confetti-$_run-${story.id}'),
                  colors: [
                    for (final preset in AppColors.accentPresets) preset.dark,
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// Konfeti: doğru tahmin ve artıda kapanan yıl.
  bool _celebrates(WrappedStory story) => switch (story.id) {
    'quiz' =>
      _summary.categories.isNotEmpty &&
          _answer ==
              CategoryConstants.findById(_summary.categories.first.key).id,
    'balance' => _summary.net > 0,
    _ => false,
  };

  Widget _actions(WrappedStory story) {
    ButtonStyle size(ButtonStyle style) => style.copyWith(
      minimumSize: const WidgetStatePropertyAll(Size.fromHeight(52)),
    );
    Widget label(String text) =>
        FittedBox(fit: BoxFit.scaleDown, child: Text(text, maxLines: 1));
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
      child: Row(
        children: [
          Expanded(
            child: OutlinedButton.icon(
              style: size(
                OutlinedButton.styleFrom(
                  foregroundColor: story.ink,
                  side: BorderSide(color: story.ink),
                ),
              ),
              onPressed: _replay,
              icon: const Icon(CupertinoIcons.arrow_counterclockwise, size: 18),
              label: label('Baştan izle'),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: FilledButton.icon(
              style: size(
                FilledButton.styleFrom(
                  backgroundColor: story.ink,
                  foregroundColor: story.background,
                ),
              ),
              onPressed: _sharing ? null : _share,
              icon: const Icon(CupertinoIcons.share, size: 18),
              label: label('Paylaş'),
            ),
          ),
        ],
      ),
    );
  }
}

/// Üstteki parçalı ilerleme çubuğu.
class _Progress extends StatelessWidget {
  const _Progress({
    required this.count,
    required this.index,
    required this.timer,
    required this.color,
    required this.timed,
  });

  final int count;
  final int index;
  final Animation<double> timer;
  final Color color;
  final bool timed;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Kart ${index + 1} / $count',
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
        child: Row(
          children: [
            for (var i = 0; i < count; i++)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(2),
                    child: AnimatedBuilder(
                      animation: timer,
                      builder: (context, _) => LinearProgressIndicator(
                        minHeight: 4,
                        color: color,
                        backgroundColor: color.withValues(alpha: 0.25),
                        value: i < index
                            ? 1
                            : i > index
                            ? 0
                            : timed
                            ? timer.value
                            : 1,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Bir kartın içeriği; her açılışta giriş animasyonunu baştan oynatır.
class _StoryCard extends StatefulWidget {
  const _StoryCard({super.key, required this.story, required this.finish});

  final WrappedStory story;
  final ValueNotifier<int> finish;

  @override
  State<_StoryCard> createState() => _StoryCardState();
}

class _StoryCardState extends State<_StoryCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _entrance = AnimationController(
    vsync: this,
    duration: wrappedEntrance,
  );
  bool _started = false;

  @override
  void initState() {
    super.initState();
    widget.finish.addListener(_complete);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (AppMotion.reduced(context)) {
      _entrance.value = 1;
    } else {
      _entrance.forward();
    }
  }

  @override
  void dispose() {
    widget.finish.removeListener(_complete);
    _entrance.dispose();
    super.dispose();
  }

  void _complete() => _entrance.value = 1;

  @override
  Widget build(BuildContext context) {
    // Uzun içerik veya büyük yazı ayarında kart taşmaz, küçülür.
    return LayoutBuilder(
      builder: (context, box) => Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: SizedBox(
              width: box.maxWidth - 48,
              child: widget.story.builder(context, _entrance),
            ),
          ),
        ),
      ),
    );
  }
}
