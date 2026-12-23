import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../widgets/ui/app_motion.dart';

/// Güçlü "ease-out": hareket hemen başlar, yumuşak durur.
const Curve wrappedCurve = Cubic(0.23, 1, 0.32, 1);

/// Sayfa giriş denetleyicisinin süresi; her öğe bunun %45'i (~500 ms) sürer.
const Duration wrappedEntrance = Duration(milliseconds: 1100);
const double _span = 0.45;

/// [delay] (0-0.55) anından başlayan 0→1 ilerleme.
double revealAt(double t, double delay) =>
    wrappedCurve.transform(((t - delay) / _span).clamp(0.0, 1.0));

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
    canvas.drawPath(star, Paint()..color = color.withValues(alpha: 0.13));

    // İç içe halkalar.
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 14
      ..color = color.withValues(alpha: 0.11);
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
        Paint()..color = color.withValues(alpha: 0.18),
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_ShapePainter old) =>
      old.t != t || old.color != color || old.variant != variant;
}
