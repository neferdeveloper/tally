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
import '../../../data/repositories/transaction_repository.dart';
import '../../../widgets/ui/app_motion.dart';
import '../../settings/controllers/settings_controller.dart';
import '../models/year_summary.dart';
import '../widgets/wrapped_motion.dart';
import '../widgets/wrapped_stories.dart';

/// Tam ekran, hikâye biçiminde yıllık özet.
///
/// Sağa dokun: ileri. Sol kenara dokun: geri. Basılı tut: durdur.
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

  late final YearSummary _summary;
  late final List<WrappedStory> _stories;
  final _pages = PageController();
  late final AnimationController _timer =
      AnimationController(vsync: this, duration: _cardDuration)
        ..addStatusListener((status) {
          if (status == AnimationStatus.completed) _go(_index + 1);
        });
  int _index = 0;
  bool _auto = true;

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
    _stories = _summary.isEmpty
        ? const []
        : buildWrappedStories(
            _summary,
            Get.find<SettingsController>().currencySymbol.value,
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
    _pages.dispose();
    super.dispose();
  }

  /// Son kartta süre işlemez; paylaşmak için beklenir.
  void _play() {
    if (_auto && _index < _stories.length - 1) _timer.forward();
  }

  void _go(int index) {
    if (index < 0 || index >= _stories.length) return;
    if (AppMotion.reduced(context)) {
      _pages.jumpToPage(index);
    } else {
      _pages.animateToPage(
        index,
        duration: const Duration(milliseconds: 320),
        curve: wrappedCurve,
      );
    }
  }

  void _onPage(int index) {
    setState(() => _index = index);
    _timer.reset();
    _play();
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

    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.3,
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: onDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
        child: Scaffold(
          backgroundColor: story.background,
          body: AnimatedContainer(
            duration: AppMotion.durationOf(context, AppMotion.base),
            color: story.background,
            child: Stack(
              fit: StackFit.expand,
              children: [
                ShapeBackdrop(color: story.ink, variant: _index),
                SafeArea(
                  child: Column(
                    children: [
                      _Progress(
                        count: _stories.length,
                        index: _index,
                        timer: _timer,
                        color: story.ink,
                        timed: _auto,
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(24, 4, 8, 0),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Tally • ${_summary.year}',
                                style: AppTypography.headline(color: story.ink),
                              ),
                            ),
                            IconButton(
                              tooltip: 'Kapat',
                              iconSize: 22,
                              constraints: const BoxConstraints(
                                minWidth: 48,
                                minHeight: 48,
                              ),
                              icon: Icon(
                                CupertinoIcons.xmark,
                                color: story.ink,
                              ),
                              onPressed: () => Navigator.of(context).maybePop(),
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: LayoutBuilder(
                          builder: (context, box) => Semantics(
                            customSemanticsActions: {
                              const CustomSemanticsAction(
                                label: 'Sonraki kart',
                              ): () =>
                                  _go(_index + 1),
                              const CustomSemanticsAction(
                                label: 'Önceki kart',
                              ): () =>
                                  _go(_index - 1),
                            },
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTapUp: (details) => _go(
                                details.localPosition.dx < box.maxWidth * 0.3
                                    ? _index - 1
                                    : _index + 1,
                              ),
                              onLongPressStart: (_) => _timer.stop(),
                              onLongPressEnd: (_) => _play(),
                              child: PageView.builder(
                                controller: _pages,
                                onPageChanged: _onPage,
                                itemCount: _stories.length,
                                itemBuilder: (context, i) => _StoryPage(
                                  key: ValueKey(i),
                                  story: _stories[i],
                                  summary: _summary,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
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
                            : timed && i < count - 1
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

/// Bir kartın sayfası; her açılışta giriş animasyonunu baştan oynatır.
class _StoryPage extends StatefulWidget {
  const _StoryPage({super.key, required this.story, required this.summary});

  final WrappedStory story;
  final YearSummary summary;

  @override
  State<_StoryPage> createState() => _StoryPageState();
}

class _StoryPageState extends State<_StoryPage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _entrance = AnimationController(
    vsync: this,
    duration: wrappedEntrance,
  );
  final _capture = GlobalKey();
  bool _started = false;
  bool _hideAmounts = false;
  bool _sharing = false;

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
    _entrance.dispose();
    super.dispose();
  }

  Future<void> _share() async {
    if (_sharing) return;
    setState(() => _sharing = true);
    try {
      _entrance.value = 1;
      await WidgetsBinding.instance.endOfFrame;
      final boundary =
          _capture.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 3);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/tally_${widget.summary.year}_ozet.png');
      await file.writeAsBytes(data!.buffer.asUint8List(), flush: true);
      await Share.shareXFiles([XFile(file.path, mimeType: 'image/png')]);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Özet paylaşılamadı. Tekrar dene.')),
        );
      }
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final story = widget.story;
    final content = story.isSummary
        ? WrappedSummaryCard(
            summary: widget.summary,
            symbol: Get.find<SettingsController>().currencySymbol.value,
            animation: _entrance,
            hideAmounts: _hideAmounts,
          )
        : story.builder(context, _entrance);

    // Uzun içerik veya büyük yazı ayarında kart taşmaz, küçülür.
    Widget body = LayoutBuilder(
      builder: (context, box) => Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: SizedBox(width: box.maxWidth - 48, child: content),
          ),
        ),
      ),
    );

    if (story.isSummary) {
      body = Column(
        children: [
          Expanded(
            child: RepaintBoundary(
              key: _capture,
              child: ColoredBox(color: story.background, child: body),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 4),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: story.ink,
                      side: BorderSide(color: story.ink),
                      minimumSize: const Size.fromHeight(52),
                    ),
                    onPressed: () =>
                        setState(() => _hideAmounts = !_hideAmounts),
                    icon: Icon(
                      _hideAmounts
                          ? CupertinoIcons.eye
                          : CupertinoIcons.eye_slash,
                      size: 18,
                    ),
                    label: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        _hideAmounts ? 'Tutarı göster' : 'Tutarı gizle',
                        maxLines: 1,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: story.ink,
                      foregroundColor: story.background,
                      minimumSize: const Size.fromHeight(52),
                    ),
                    onPressed: _sharing ? null : _share,
                    icon: const Icon(CupertinoIcons.share, size: 18),
                    label: const FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text('Paylaş', maxLines: 1),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    }

    return body;
  }
}
