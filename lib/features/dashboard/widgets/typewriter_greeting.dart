import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';

/// Klavye daktilo efektiyle saate göre selamlama yazan bileşen.
/// - Uygulamaya tam girildiğinde (ekran geçişi tamamlandıktan sonra) daktilo yazma efekti başlar.
/// - Selamlama kelimesi ("Günaydın, ", "Tünaydın, " vb.): **Bold (w700)**
/// - İsim ve ünlem ("Merhaba!"): **Thin (w200)**
/// - Yazma sırasında mavi imleç (|) harfleri takip eder.
/// - Yazı tamamlandıktan sonra mavi daktilo imleci zarifçe kaldırılarak temiz başlık bırakılır.
/// - Dokunulduğunda hafif haptik titreşimle efekti yeniden başlatır.
class TypewriterGreeting extends StatefulWidget {
  final String name;
  final double fontSize;
  final Color? color;

  const TypewriterGreeting({
    super.key,
    required this.name,
    this.fontSize = 28,
    this.color,
  });

  @override
  State<TypewriterGreeting> createState() => _TypewriterGreetingState();
}

class _TypewriterGreetingState extends State<TypewriterGreeting>
    with TickerProviderStateMixin {
  AnimationController? _typeController;
  late Animation<int> _characterCountAnimation;
  late AnimationController _cursorBlinkController;
  late AnimationController _cursorFadeController;

  Timer? _initialDelayTimer;
  Timer? _postTypingTimer;

  String _currentPrefix = '';
  String _currentNamePart = '';

  bool _isTyping = false;
  bool _showCursor = true;
  bool _reducedMotion = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduced = MediaQuery.disableAnimationsOf(context);
    if (_reducedMotion == reduced) return;
    _reducedMotion = reduced;
    if (reduced) {
      _cancelTimers();
      _typeController?.stop();
      _cursorBlinkController.stop();
      _cursorFadeController.stop();
    } else {
      _startAnimationSequence(delayMs: 0);
    }
  }

  @override
  void initState() {
    super.initState();
    _cursorBlinkController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    )..repeat(reverse: true);

    _cursorFadeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    );

    _setupGreeting();

    // Uygulamaya tam girildiğinde (sayfa ve geçişler oturduğunda) daktilo efektini başlat
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _startAnimationSequence(delayMs: 400);
    });
  }

  void _setupGreeting() {
    _cancelTimers();
    final cleanName = widget.name.trim();
    _currentPrefix = cleanName.isEmpty
        ? _getGreetingPrefix().replaceFirst(', ', '!')
        : _getGreetingPrefix();
    _currentNamePart = cleanName.isEmpty
        ? ''
        : (cleanName.endsWith('!') ? cleanName : '$cleanName!');

    final totalChars = _currentPrefix.length + _currentNamePart.length;
    // Karakter başına ~60ms akıcı, ritmik klavye daktilo hissi
    final totalDuration = Duration(
      milliseconds: (totalChars * 60).clamp(600, 2200),
    );

    _typeController?.dispose();
    final controller = AnimationController(
      vsync: this,
      duration: totalDuration,
    );

    _characterCountAnimation = IntTween(
      begin: 0,
      end: totalChars,
    ).animate(CurvedAnimation(parent: controller, curve: Curves.linear));

    controller.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        if (!mounted) return;
        setState(() {
          _isTyping = false;
        });

        // Yazı bittikten sonra mavi imleci zarifçe kaldır
        _postTypingTimer = Timer(const Duration(milliseconds: 180), () {
          if (!mounted) return;
          _cursorFadeController.forward().then((_) {
            if (!mounted) return;
            setState(() {
              _showCursor = false;
            });
            _cursorBlinkController.stop();
          });
        });
      }
    });

    _typeController = controller;
  }

  void _startAnimationSequence({int delayMs = 400}) {
    if (_reducedMotion) return;
    _cancelTimers();
    _cursorFadeController.reset();
    _cursorBlinkController.repeat(reverse: true);
    _typeController?.reset();

    setState(() {
      _showCursor = true;
      _isTyping = false;
    });

    _initialDelayTimer = Timer(Duration(milliseconds: delayMs), () {
      if (!mounted) return;
      setState(() {
        _isTyping = true;
      });
      _typeController?.forward(from: 0.0);
    });
  }

  String _getGreetingPrefix() {
    final hour = DateTime.now().hour;
    if (hour >= 6 && hour < 12) {
      return 'Günaydın, ';
    } else if (hour >= 12 && hour < 18) {
      return 'Tünaydın, ';
    } else if (hour >= 18 && hour < 22) {
      return 'İyi akşamlar, ';
    } else {
      return 'İyi geceler, ';
    }
  }

  void _restartAnimation() {
    HapticFeedback.lightImpact();
    _setupGreeting();
    _startAnimationSequence(delayMs: 100);
  }

  void _cancelTimers() {
    _initialDelayTimer?.cancel();
    _postTypingTimer?.cancel();
    _initialDelayTimer = null;
    _postTypingTimer = null;
  }

  @override
  void didUpdateWidget(covariant TypewriterGreeting oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.name != widget.name) {
      _setupGreeting();
      _startAnimationSequence(delayMs: 150);
    }
  }

  @override
  void dispose() {
    _cancelTimers();
    _typeController?.dispose();
    _cursorBlinkController.dispose();
    _cursorFadeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final defaultColor =
        widget.color ??
        (isDark ? AppColors.darkPrimary : AppColors.lightPrimary);
    final accentColor = isDark ? AppColors.darkAccent : AppColors.lightAccent;

    if (_reducedMotion) {
      return Text(
        '$_currentPrefix$_currentNamePart',
        style: AppTypography.title1(
          color: defaultColor,
        ).copyWith(fontSize: widget.fontSize),
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      );
    }
    final typeController = _typeController;
    final animationList = <Listenable>[
      _cursorBlinkController,
      _cursorFadeController,
    ];
    if (typeController != null) {
      animationList.add(_characterCountAnimation);
    }

    return GestureDetector(
      onTap: _restartAnimation,
      behavior: HitTestBehavior.opaque,
      child: Semantics(
        label: '$_currentPrefix$_currentNamePart',
        excludeSemantics: true,
        child: AnimatedBuilder(
          animation: Listenable.merge(animationList),
          builder: (context, _) {
            final count = _characterCountAnimation.value;
            final prefixLen = _currentPrefix.length;

            // Selamlama kelimesi (Bold)
            final displayedPrefix = count <= prefixLen
                ? _currentPrefix.substring(0, count)
                : _currentPrefix;

            // İsim kısmı (Thin)
            final displayedName = count > prefixLen
                ? _currentNamePart.substring(0, count - prefixLen)
                : '';

            // İmleç opaklığı:
            // - Yazarken tam görünür (1.0)
            // - Bekleme anında yanıp söner (blink)
            // - Yazı bittiğinde sıfıra söner (fade out)
            final fadeFactor = (1.0 - _cursorFadeController.value).clamp(
              0.0,
              1.0,
            );
            final blinkValue = _isTyping ? 1.0 : _cursorBlinkController.value;
            final cursorOpacity = (blinkValue * fadeFactor).clamp(0.0, 1.0);

            return FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text.rich(
                TextSpan(
                  style: TextStyle(
                    fontFamily: AppTypography.fontFamily,
                    fontSize: widget.fontSize,
                    letterSpacing: -0.4,
                    height: 1.15,
                  ),
                  children: [
                    // Bold Selamlama (Günaydın, Tünaydın, vb.)
                    TextSpan(
                      text: displayedPrefix,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: defaultColor,
                      ),
                    ),
                    // Thin İsim (Merhaba!)
                    TextSpan(
                      text: displayedName,
                      style: TextStyle(
                        fontWeight: FontWeight.w200,
                        color: defaultColor.withValues(alpha: 0.92),
                      ),
                    ),
                    // Mavi daktilo imleci (|) - Yazı tamamlandığında tamamen kaldırılır
                    if (_showCursor && cursorOpacity > 0.01)
                      TextSpan(
                        text: count == 0 ? '|' : ' |',
                        style: TextStyle(
                          fontWeight: FontWeight.w300,
                          fontSize: widget.fontSize * 0.92,
                          color: accentColor.withValues(alpha: cursorOpacity),
                        ),
                      ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
