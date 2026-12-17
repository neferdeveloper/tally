import 'package:flutter/material.dart';

/// Ortak hareket dili.
///
/// Kurallar:
/// * Süre 180-600 ms aralığında; hiçbir giriş 600 ms'yi geçmez.
/// * Yalnızca `opacity` ve `transform` animasyonu yapılır (layout tetiklenmez).
/// * `MediaQuery.disableAnimations` veya erişilebilirlik ayarı açıksa tüm
///   hareketler anında sonlanır.
abstract final class AppMotion {
  static const Duration fast = Duration(milliseconds: 180);
  static const Duration base = Duration(milliseconds: 240);
  static const Duration slow = Duration(milliseconds: 600);
  static const Curve curve = Curves.easeOutCubic;
  static const double pressScale = 0.97;

  /// Hareketlerin kapalı olup olmadığı (erişilebilirlik).
  static bool reduced(BuildContext context) {
    final media = MediaQuery.maybeOf(context);
    return media?.disableAnimations ?? false;
  }

  static Duration durationOf(BuildContext context, Duration duration) =>
      reduced(context) ? Duration.zero : duration;
}

/// Kart/liste girişi: hafif yukarı kayma + saydamlık.
///
/// `index` verilirse 40 ms'lik kademeli gecikme uygulanır (en fazla 6 öğe).
class AppEntrance extends StatefulWidget {
  const AppEntrance({
    super.key,
    required this.child,
    this.index = 0,
    this.duration = AppMotion.base,
  });

  final Widget child;
  final int index;
  final Duration duration;

  @override
  State<AppEntrance> createState() => _AppEntranceState();
}

class _AppEntranceState extends State<AppEntrance>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: widget.duration,
  );
  late final Animation<double> _t = CurvedAnimation(
    parent: _controller,
    curve: AppMotion.curve,
  );
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (AppMotion.reduced(context)) {
      _controller.value = 1;
      return;
    }
    final delayMs = (widget.index.clamp(0, 6)) * 40;
    if (delayMs == 0) {
      _controller.forward();
    } else {
      Future<void>.delayed(Duration(milliseconds: delayMs), () {
        if (mounted) _controller.forward();
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _t,
      builder: (context, child) => Opacity(
        opacity: _t.value,
        child: Transform.translate(
          offset: Offset(0, 6 * (1 - _t.value)),
          child: child,
        ),
      ),
      child: widget.child,
    );
  }
}

/// Basınca hafif küçülen dokunma sarmalayıcısı.
class AppPressable extends StatefulWidget {
  const AppPressable({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.scale = AppMotion.pressScale,
    this.behavior = HitTestBehavior.opaque,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double scale;
  final HitTestBehavior behavior;

  @override
  State<AppPressable> createState() => _AppPressableState();
}

class _AppPressableState extends State<AppPressable> {
  bool _pressed = false;

  void _set(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null || widget.onLongPress != null;
    final reduced = AppMotion.reduced(context);
    return GestureDetector(
      behavior: widget.behavior,
      onTap: widget.onTap,
      onLongPress: widget.onLongPress,
      onTapDown: enabled && !reduced ? (_) => _set(true) : null,
      onTapUp: enabled && !reduced ? (_) => _set(false) : null,
      onTapCancel: enabled && !reduced ? () => _set(false) : null,
      child: AnimatedScale(
        scale: _pressed ? widget.scale : 1,
        duration: AppMotion.fast,
        curve: AppMotion.curve,
        child: widget.child,
      ),
    );
  }
}

/// Tutar sayacı: 0'dan hedefe yumuşak geçiş.
///
/// Para metni `TextStyle`'ı dışarıdan verilir; tabular figürler korunur.
class AppCountUp extends StatelessWidget {
  const AppCountUp({
    super.key,
    required this.value,
    required this.builder,
    this.duration = AppMotion.slow,
  });

  final double value;
  final Widget Function(BuildContext context, double value) builder;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    if (AppMotion.reduced(context)) {
      return builder(context, value);
    }

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: value),
      duration: duration,
      curve: Curves.easeOutCubic,
      builder: (context, animated, _) => builder(context, animated),
    );
  }
}
