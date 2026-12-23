import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../app/theme/app_typography.dart';
import '../../../widgets/ui/app_motion.dart';

/// Güçlü "ease-out": hareket hemen başlar, yumuşak durur.
const Curve wrappedCurve = Cubic(0.23, 1, 0.32, 1);

/// Kart giriş denetleyicisinin süresi; her öğe en fazla ~600 ms sürer.
const Duration wrappedEntrance = Duration(milliseconds: 1400);
const double _span = 0.4;

/// [delay] (0-0.6) anından başlayan 0→1 ilerleme.
double revealAt(double t, double delay, [Curve curve = wrappedCurve]) =>
    curve.transform(((t - delay) / _span).clamp(0.0, 1.0));

TextStyle wrappedText(Color color, double size, {bool bold = true}) =>
    TextStyle(
      fontFamily: AppTypography.fontFamily,
      fontSize: size,
      fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
      height: 1.12,
      letterSpacing: size >= 30 ? -0.8 : 0,
      color: color,
    );

/// Gecikmeli giriş: aşağıdan kayarak ve hafif büyüyerek belirir.
class Reveal extends StatelessWidget {
  const Reveal({
    super.key,
    required this.animation,
    required this.child,
    this.delay = 0,
    this.offset = const Offset(0, 28),
    this.scale = 0.96,
    this.alignment = Alignment.centerLeft,
  });

  final Animation<double> animation;
  final Widget child;
  final double delay;
  final Offset offset;
  final double scale;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: animation,
      child: child,
      builder: (context, child) {
        final p = revealAt(animation.value, delay);
        return Opacity(
          opacity: p,
          child: Transform.translate(
            offset: offset * (1 - p),
            child: Transform.scale(
              scale: scale + (1 - scale) * p,
              alignment: alignment,
              child: child,
            ),
          ),
        );
      },
    );
  }
}

/// Başlık: kelimeler sırayla alttan yukarı "perde" arkasından çıkar.
class KineticText extends StatelessWidget {
  const KineticText(
    this.text, {
    super.key,
    required this.animation,
    required this.style,
    this.delay = 0,
  });

  final String text;
  final Animation<double> animation;
  final TextStyle style;
  final double delay;

  @override
  Widget build(BuildContext context) {
    final words = text.split(' ');
    final step = math.min(0.07, 0.25 / words.length);
    return Semantics(
      label: text,
      excludeSemantics: true,
      child: AnimatedBuilder(
        animation: animation,
        builder: (context, _) => Wrap(
          spacing: style.fontSize! * 0.24,
          children: [
            for (final (i, word) in words.indexed)
              ClipRect(
                child: FractionalTranslation(
                  translation: Offset(
                    0,
                    1 - revealAt(animation.value, delay + i * step),
                  ),
                  // Satıra sığmayan uzun kelime bölünmez, küçülür.
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(word, style: style),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Sayaç gibi dönen rakamlar (kilometre saati etkisi).
class Odometer extends StatelessWidget {
  const Odometer({
    super.key,
    required this.text,
    required this.animation,
    required this.color,
    this.size = 68,
    this.delay = 0.15,
    this.alignment = Alignment.centerLeft,
  });

  /// Gösterilecek biçimlenmiş son değer.
  final String text;
  final Animation<double> animation;
  final Color color;
  final double size;
  final double delay;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) {
    final style = wrappedText(
      color,
      size,
    ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]);
    final scaler = MediaQuery.textScalerOf(context);
    final glyphs = <String, TextPainter>{
      for (final char in {...text.split(''), ...'0123456789'.split('')})
        char: TextPainter(
          text: TextSpan(text: char, style: style),
          textDirection: TextDirection.ltr,
          textScaler: scaler,
        )..layout(),
    };
    var width = 0.0;
    for (final char in text.split('')) {
      width += glyphs[char]!.width;
    }
    final height = glyphs['0']!.height;

    return Semantics(
      label: text,
      excludeSemantics: true,
      child: SizedBox(
        width: double.infinity,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: alignment,
          child: CustomPaint(
            size: Size(width, height),
            painter: _OdometerPainter(text, glyphs, animation, delay),
          ),
        ),
      ),
    );
  }
}

class _OdometerPainter extends CustomPainter {
  _OdometerPainter(this.text, this.glyphs, this.animation, this.delay)
    : super(repaint: animation);

  final String text;
  final Map<String, TextPainter> glyphs;
  final Animation<double> animation;
  final double delay;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..clipRect(Offset.zero & size);
    var x = 0.0;
    var index = 0;
    for (final char in text.split('')) {
      // Her hane bir öncekinden biraz sonra durur.
      final p = revealAt(animation.value, delay + math.min(index, 8) * 0.025);
      final digit = int.tryParse(char);
      if (digit == null) {
        if (p > 0) {
          glyphs[char]!.paint(canvas, Offset(x, size.height * (1 - p)));
        }
      } else {
        final position = (digit + 10) * p;
        final base = position.floor();
        final shift = (position - base) * size.height;
        glyphs['${base % 10}']!.paint(canvas, Offset(x, -shift));
        if (shift > 0) {
          glyphs['${(base + 1) % 10}']!.paint(
            canvas,
            Offset(x, size.height - shift),
          );
        }
      }
      x += glyphs[char]!.width;
      index++;
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_OdometerPainter old) => old.text != text;
}

/// Üst üste düşüp yığılan bozuk paralar.
class CoinStack extends StatelessWidget {
  const CoinStack({super.key, required this.animation, required this.colors});

  final Animation<double> animation;

  /// Alttan üste para renkleri.
  final List<Color> colors;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: CustomPaint(
        size: const Size(double.infinity, 190),
        painter: _CoinPainter(animation, colors),
      ),
    );
  }
}

class _CoinPainter extends CustomPainter {
  _CoinPainter(this.animation, this.colors) : super(repaint: animation);

  final Animation<double> animation;
  final List<Color> colors;

  static const _ink = Color(0xFF14110F);

  @override
  void paint(Canvas canvas, Size size) {
    const width = 112.0;
    const depth = 34.0;
    const thickness = 17.0;
    canvas.clipRect(Offset.zero & size);
    void stack(double centerX, int count, double start) {
      for (var i = 0; i < count; i++) {
        final p = revealAt(animation.value, start + i * 0.07, Curves.bounceOut);
        if (p <= 0) continue;
        final y =
            size.height - depth - i * (thickness + 3) - (1 - p) * size.height;
        final x = centerX + (i.isEven ? -3 : 3);
        final top = Rect.fromCenter(
          center: Offset(x, y),
          width: width,
          height: depth,
        );
        final color = colors[(i + count) % colors.length];
        final side = Path()
          ..addOval(top.translate(0, thickness))
          ..addRect(Rect.fromLTRB(top.left, y, top.right, y + thickness));
        canvas
          ..drawPath(side, Paint()..color = _ink)
          ..drawOval(top, Paint()..color = color)
          ..drawOval(
            top.deflate(7),
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 3
              ..color = _ink,
          );
      }
    }

    stack(size.width * 0.2, 3, 0.18);
    stack(size.width * 0.52, 6, 0.1);
    stack(size.width * 0.83, 4, 0.24);
  }

  @override
  bool shouldRepaint(_CoinPainter old) => false;
}

/// Kart, arka yüzünden ön yüzüne üç boyutlu döner.
class FlipReveal extends StatelessWidget {
  const FlipReveal({
    super.key,
    required this.animation,
    required this.front,
    required this.back,
    this.delay = 0.2,
  });

  final Animation<double> animation;
  final Widget front;
  final Widget back;
  final double delay;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: animation,
      builder: (context, _) {
        final p = ((animation.value - delay) / 0.45).clamp(0.0, 1.0);
        final angle = math.pi * (1 - Curves.easeInOutCubic.transform(p));
        final showBack = angle > math.pi / 2;
        return Transform(
          alignment: Alignment.center,
          transform: Matrix4.identity()
            ..setEntry(3, 2, 0.0012)
            ..rotateY(showBack ? angle - math.pi : angle),
          child: showBack ? back : front,
        );
      },
    );
  }
}

/// Bir kez patlayan konfeti. Hareket azaltma açıkken çizilmez.
class Confetti extends StatelessWidget {
  const Confetti({super.key, required this.colors});

  final List<Color> colors;

  @override
  Widget build(BuildContext context) {
    if (AppMotion.reduced(context)) return const SizedBox.shrink();
    return IgnorePointer(
      child: ExcludeSemantics(
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: const Duration(milliseconds: 1600),
          builder: (context, t, _) => CustomPaint(
            size: Size.infinite,
            painter: _ConfettiPainter(t, colors),
          ),
        ),
      ),
    );
  }
}

class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter(this.t, this.colors);

  final double t;
  final List<Color> colors;

  @override
  void paint(Canvas canvas, Size size) {
    if (t >= 1) return;
    final random = math.Random(7);
    final origin = Offset(size.width / 2, size.height * 0.28);
    final fade = t < 0.7 ? 1.0 : (1 - t) / 0.3;
    for (var i = 0; i < 70; i++) {
      final angle = -math.pi / 2 + (random.nextDouble() - 0.5) * math.pi * 1.5;
      final speed = 0.35 + random.nextDouble() * 0.75;
      final burst = Curves.easeOutCubic.transform(t);
      final position =
          origin +
          Offset(math.cos(angle), math.sin(angle)) *
              (burst * speed * size.width * 0.8) +
          Offset(0, t * t * size.height * 0.55);
      canvas
        ..save()
        ..translate(position.dx, position.dy)
        ..rotate(random.nextDouble() * 6 + t * 9 * (i.isEven ? 1 : -1))
        ..drawRect(
          Rect.fromCenter(center: Offset.zero, width: 9, height: 5),
          Paint()..color = colors[i % colors.length].withValues(alpha: fade),
        )
        ..restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter old) => old.t != t;
}

/// Köşelerde yavaşça dönen düz renkli şekiller. Metnin arkasını kaplamaz.
class ShapeBackdrop extends StatefulWidget {
  const ShapeBackdrop({super.key, required this.color, required this.variant});

  final Color color;
  final int variant;

  @override
  State<ShapeBackdrop> createState() => _ShapeBackdropState();
}

class _ShapeBackdropState extends State<ShapeBackdrop>
    with SingleTickerProviderStateMixin {
  late final AnimationController _spin = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 24),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (AppMotion.reduced(context)) {
      _spin.stop();
    } else if (!_spin.isAnimating) {
      _spin.repeat();
    }
  }

  @override
  void dispose() {
    _spin.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: _spin,
          builder: (context, _) => CustomPaint(
            size: Size.infinite,
            painter: _ShapePainter(widget.color, widget.variant, _spin.value),
          ),
        ),
      ),
    );
  }
}

class _ShapePainter extends CustomPainter {
  _ShapePainter(this.color, this.variant, this.t);

  final Color color;
  final int variant;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final turn = t * 2 * math.pi;
    final flip = variant.isOdd;
    final top = Offset(flip ? 0 : size.width, size.height * 0.13);
    final bottom = Offset(flip ? size.width : 0, size.height * 0.91);
    final r = size.width * 0.27;

    // Yıldız biçimli köşe rozeti.
    final star = Path();
    const points = 12;
    for (var i = 0; i <= points * 2; i++) {
      final angle = turn + i * math.pi / points;
      final radius = i.isEven ? r : r * 0.74;
      final p = top + Offset(math.cos(angle), math.sin(angle)) * radius;
      i == 0 ? star.moveTo(p.dx, p.dy) : star.lineTo(p.dx, p.dy);
    }
    canvas.drawPath(star, Paint()..color = color.withValues(alpha: 0.11));

    // İç içe halkalar.
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 14
      ..color = color.withValues(alpha: 0.1);
    final breathe = math.sin(turn * 3) * 8;
    canvas
      ..drawCircle(bottom, r * 0.75 + breathe, ring)
      ..drawCircle(bottom, r * 1.15 - breathe, ring);

    // Küçük dönen kare.
    canvas
      ..save()
      ..translate(size.width * (flip ? 0.12 : 0.88), size.height * 0.74)
      ..rotate(-turn * 2)
      ..drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCircle(center: Offset.zero, radius: 17),
          const Radius.circular(7),
        ),
        Paint()..color = color.withValues(alpha: 0.16),
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_ShapePainter old) =>
      old.t != t || old.color != color || old.variant != variant;
}

/// Yeni kartın zemin rengi, dokunulan kenardan daire olarak yayılır.
class WipeBackground extends StatefulWidget {
  const WipeBackground({super.key, required this.color, required this.forward});

  final Color color;

  /// true: sağdan (ileri), false: soldan (geri).
  final bool forward;

  @override
  State<WipeBackground> createState() => _WipeBackgroundState();
}

class _WipeBackgroundState extends State<WipeBackground>
    with SingleTickerProviderStateMixin {
  late final AnimationController _wipe = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 520),
    value: 1,
  );
  late Color _from = widget.color;

  @override
  void didUpdateWidget(WipeBackground old) {
    super.didUpdateWidget(old);
    if (old.color == widget.color) return;
    _from = old.color;
    if (AppMotion.reduced(context)) {
      _wipe.value = 1;
    } else {
      _wipe.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _wipe.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.infinite,
      painter: _WipePainter(_wipe, _from, widget.color, widget.forward),
    );
  }
}

class _WipePainter extends CustomPainter {
  _WipePainter(this.wipe, this.from, this.to, this.forward)
    : super(repaint: wipe);

  final Animation<double> wipe;
  final Color from;
  final Color to;
  final bool forward;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Curves.easeInOutCubic.transform(wipe.value);
    canvas
      ..save()
      ..clipRect(Offset.zero & size)
      ..drawRect(Offset.zero & size, Paint()..color = p >= 1 ? to : from);
    if (p < 1) {
      final origin = Offset(forward ? size.width : 0, size.height * 0.6);
      final reach = math.sqrt(
        size.width * size.width + size.height * size.height,
      );
      canvas.drawCircle(origin, reach * p, Paint()..color = to);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_WipePainter old) =>
      old.from != from || old.to != to || old.forward != forward;
}
