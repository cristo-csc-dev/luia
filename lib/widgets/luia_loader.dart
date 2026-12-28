import 'package:flutter/material.dart';

/// Indicador de carga indeterminada con el trazo de Luia.
class LuiaLoader extends StatefulWidget {
  const LuiaLoader({super.key, this.size = 36, this.label = 'Cargando'})
    : assert(size > 0);

  final double size;
  final String label;

  @override
  State<LuiaLoader> createState() => _LuiaLoaderState();
}

class _LuiaLoaderState extends State<LuiaLoader>
    with SingleTickerProviderStateMixin {
  late final _animation = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _animation.value = .8;
    } else if (!_animation.isAnimating) {
      _animation.repeat();
    }
  }

  @override
  void dispose() {
    _animation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label: widget.label,
    child: RepaintBoundary(
      child: CustomPaint(
        size: Size.square(widget.size),
        painter: _LogoPainter(_animation),
      ),
    ),
  );
}

class _LogoPainter extends CustomPainter {
  _LogoPainter(this.animation) : super(repaint: animation);

  final Animation<double> animation;
  static const top = Offset(59, 13);
  static const bend = Offset(36, 73);
  static const inside = Offset(48, 57);
  static const end = Offset(77, 48);
  static const background = RadialGradient(
    center: Alignment(0, -.35),
    radius: .68,
    colors: [Color(0xFF6500DC), Color(0xFF4000AB), Color(0xFF240065)],
    stops: [0, .61, 1],
  );

  @override
  void paint(Canvas canvas, Size size) {
    final side = size.shortestSide;
    canvas.save();
    canvas.translate((size.width - side) / 2, (size.height - side) / 2);
    canvas.scale(side / 100);
    const bounds = Rect.fromLTWH(0, 0, 100, 100);
    canvas.drawCircle(
      const Offset(50, 50),
      50,
      Paint()..shader = background.createShader(bounds),
    );

    final t = animation.value;
    final down = const Interval(0, .44, curve: Curves.easeInOut).transform(t);
    final up = const Interval(.44, .7, curve: Curves.easeOut).transform(t);
    final opacity = 1 - const Interval(.87, 1).transform(t);
    final left = Offset.lerp(top, bend, down)!;
    final right = Offset.lerp(top, inside, down)!;
    final tip = Offset.lerp(bend, end, up)!;
    final innerTip = Offset.lerp(inside, end, up)!;
    final mark = Path()
      ..moveTo(top.dx, top.dy)
      ..lineTo(left.dx, left.dy);
    if (down == 1) {
      mark.lineTo(tip.dx, tip.dy);
      mark.lineTo(innerTip.dx, innerTip.dy);
    }
    mark.lineTo(right.dx, right.dy);
    mark.close();
    canvas.drawPath(
      mark,
      Paint()..color = Colors.white.withValues(alpha: opacity),
    );

    final glow =
        const Interval(0, .06).transform(t) *
        (1 - const Interval(.68, .77).transform(t));
    if (glow > 0) {
      final point = down < 1
          ? Offset.lerp(left, right, .5)!
          : Offset.lerp(tip, innerTip, .5)!;
      final radius = side < 26 ? 6.0 : 4.0;
      canvas.drawCircle(
        point,
        radius * 2.4,
        Paint()
          ..shader = RadialGradient(
            colors: [
              const Color(0xFFFFB533).withValues(alpha: glow),
              const Color(0x00FFB533),
            ],
          ).createShader(Rect.fromCircle(center: point, radius: radius * 2.4)),
      );
      canvas.drawCircle(
        point,
        radius * .7,
        Paint()..color = const Color(0xFFFFEEAA).withValues(alpha: glow),
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_LogoPainter oldDelegate) =>
      oldDelegate.animation != animation;
}
