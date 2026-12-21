import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_motion.dart';

/// Six illustrated, scalable navigation marks, drawn locally: no emoji/font
/// dependency, no oversized bitmaps and no extra network requests.
enum CartoonNavKind { home, popular, categories, favorite, search, buy }

extension CartoonNavPalette on CartoonNavKind {
  Color get accent => switch (this) {
        CartoonNavKind.home => AppColors.sky,
        CartoonNavKind.popular => AppColors.coral,
        CartoonNavKind.categories => AppColors.violet,
        CartoonNavKind.favorite => AppColors.pink,
        CartoonNavKind.search => AppColors.teal,
        CartoonNavKind.buy => AppColors.gold,
      };
}

/// Repaint only the tiny purchase crown when its gentle sheen is active.
/// No flashing, countdown or purchase urgency, and motion settings are honored.
class CartoonNavIcon extends StatefulWidget {
  const CartoonNavIcon({
    required this.kind,
    required this.size,
    this.selected = false,
    super.key,
  });

  final CartoonNavKind kind;
  final double size;
  final bool selected;

  @override
  State<CartoonNavIcon> createState() => _CartoonNavIconState();
}

class _CartoonNavIconState extends State<CartoonNavIcon>
    with SingleTickerProviderStateMixin {
  late final AnimationController _shine = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3200),
  );

  void _sync() {
    final animate = widget.kind == CartoonNavKind.buy &&
        context.motion.enabled &&
        TickerMode.of(context);
    if (animate) {
      if (!_shine.isAnimating) _shine.repeat();
    } else {
      _shine.stop(canceled: false);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(CartoonNavIcon oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.kind != widget.kind) _sync();
  }

  @override
  void dispose() {
    _shine.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox.square(
        dimension: widget.size,
        child: RepaintBoundary(
          child: AnimatedBuilder(
            animation: _shine,
            builder: (_, __) => CustomPaint(
              painter: _NavIllustration(
                kind: widget.kind,
                selected: widget.selected,
                phase: context.motion.enabled ? _shine.value : .32,
              ),
            ),
          ),
        ),
      );
}

class _NavIllustration extends CustomPainter {
  const _NavIllustration({
    required this.kind,
    required this.selected,
    required this.phase,
  });

  final CartoonNavKind kind;
  final bool selected;
  final double phase;

  static const _outline = Color(0xFF33406B);
  static const _goldEdge = Color(0xFF925012);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    final s = size.shortestSide / 48;
    canvas.translate((size.width - s * 48) / 2, (size.height - s * 48) / 2);
    canvas.scale(s, s);

    // Soft pedestal visually anchors each mini illustration.
    canvas.drawOval(
      const Rect.fromLTWH(7, 42, 34, 3.8),
      Paint()..color = kind.accent.withOpacity(selected ? .25 : .16),
    );

    switch (kind) {
      case CartoonNavKind.home:
        _house(canvas);
      case CartoonNavKind.popular:
        _flame(canvas);
      case CartoonNavKind.categories:
        _tiles(canvas);
      case CartoonNavKind.favorite:
        _heart(canvas);
      case CartoonNavKind.search:
        _lens(canvas);
      case CartoonNavKind.buy:
        _crown(canvas);
    }
    canvas.restore();
  }

  void _fill(Canvas c, Path path, List<Color> colors,
      {Color edge = _outline, double stroke = 1.65, bool shadow = true}) {
    if (shadow) c.drawShadow(path, edge.withOpacity(.24), 1.8, false);
    c.drawPath(
      path,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: colors,
        ).createShader(path.getBounds()),
    );
    c.drawPath(
      path,
      Paint()
        ..color = edge
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round
        ..strokeWidth = stroke,
    );
  }

  Path _round(double x, double y, double w, double h, double r) => Path()
    ..addRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), Radius.circular(r)));

  void _shineLine(Canvas c, Path path, [double opacity = .6]) {
    c.drawPath(
      path,
      Paint()
        ..color = Colors.white.withOpacity(opacity)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  void _house(Canvas c) {
    _fill(c, _round(29, 6, 8, 15, 2),
        const [Color(0xFFF9B67F), Color(0xFFE56D5D)]);
    _fill(c, _round(9, 20, 30, 21, 6),
        const [Color(0xFFFFF2AE), Color(0xFFF5BD59)]);
    final roof = Path()
      ..moveTo(3.8, 23)
      ..quadraticBezierTo(1, 21.3, 5, 17.5)
      ..lineTo(21, 4)
      ..quadraticBezierTo(24, 1.7, 27, 4)
      ..lineTo(43, 17.5)
      ..quadraticBezierTo(47, 21.3, 44.2, 23)
      ..quadraticBezierTo(42.4, 25.2, 39.5, 22.8)
      ..lineTo(24, 10.1)
      ..lineTo(8.5, 22.8)
      ..quadraticBezierTo(5.3, 25.2, 3.8, 23)
      ..close();
    _fill(c, roof, const [Color(0xFFFFA18F), Color(0xFFE94F67)]);
    _fill(c, _round(18.5, 27.5, 11, 13, 4.5),
        const [Color(0xFF8F80FD), Color(0xFF5146C1)],
        stroke: 1.3);
    for (final x in [11.5, 31.0]) {
      _fill(c, _round(x, 24.7, 6, 7.5, 1.8),
          const [Color(0xFFBDFBFF), Color(0xFF58BDEB)],
          stroke: 1.1, shadow: false);
      c.drawLine(
          Offset(x + 3, 25.2),
          Offset(x + 3, 31.8),
          Paint()
            ..color = _outline
            ..strokeWidth = .75);
    }
    c.drawCircle(const Offset(26.5, 34), 1.25, Paint()..color = AppColors.gold);
    _shineLine(
        c,
        Path()
          ..moveTo(7, 19.5)
          ..lineTo(21, 7.2));
    _sparkle(c, const Offset(40, 8), 3.1, const Color(0xFFFFDA64));
  }

  void _flame(Canvas c) {
    final outer = Path()
      ..moveTo(23, 3)
      ..cubicTo(32, 13, 25, 16, 32, 21)
      ..quadraticBezierTo(36, 16, 37, 13)
      ..cubicTo(51, 32, 38, 42.2, 24, 43)
      ..cubicTo(7, 44, 1, 32, 11, 19)
      ..quadraticBezierTo(13.5, 29, 17.2, 21)
      ..quadraticBezierTo(22.7, 15, 23, 3)
      ..close();
    _fill(c, outer,
        const [Color(0xFFFFDD82), Color(0xFFFF873D), Color(0xFFEC4C60)],
        edge: const Color(0xFF9D4440));
    final inner = Path()
      ..moveTo(24, 20)
      ..cubicTo(27, 27, 34, 32, 29, 38)
      ..quadraticBezierTo(24, 42, 18, 38)
      ..cubicTo(13.5, 32, 23, 28, 24, 20)
      ..close();
    _fill(c, inner, const [Color(0xFFFFFAC4), Color(0xFFFFC541)],
        edge: const Color(0xFFD66B35), stroke: 1.1, shadow: false);
    _shineLine(
        c,
        Path()
          ..moveTo(12, 31)
          ..quadraticBezierTo(11, 27, 14, 23),
        .8);
    _sparkle(c, const Offset(34, 5), 4, const Color(0xFFFFD15C));
    _sparkle(c, const Offset(6, 13), 2.8, const Color(0xFFFFAC64));
  }

  void _tiles(Canvas c) {
    const palettes = [
      [Color(0xFFB89CFF), Color(0xFF7662E3)],
      [Color(0xFFFFDD78), Color(0xFFF5A646)],
      [Color(0xFF7BE8D3), Color(0xFF2CBEB0)],
      [Color(0xFFFFB1D0), Color(0xFFF26F99)],
    ];
    for (var i = 0; i < 4; i++) {
      final x = i.isEven ? 5.0 : 25.0;
      final y = i < 2 ? 5.0 : 25.0;
      _fill(c, _round(x, y, 18, 18, 5.5), palettes[i], stroke: 1.4);
      _shineLine(
          c,
          Path()
            ..moveTo(x + 4, y + 3)
            ..lineTo(x + 10, y + 3),
          .7);
      final center = Offset(x + 9, y + 9.2);
      final white = Paint()..color = const Color(0xFFFFF9FD);
      if (i == 0) {
        c.drawPath(_star(center, 5.3, 2.7), white);
      } else if (i == 1) {
        c.drawCircle(center, 4.0, white);
      } else if (i == 2) {
        c.drawPath(
            Path()
              ..moveTo(center.dx, center.dy - 4.7)
              ..lineTo(center.dx + 5.1, center.dy + 3.6)
              ..lineTo(center.dx - 5.1, center.dy + 3.6)
              ..close(),
            white);
      } else {
        c.drawRRect(
            RRect.fromRectAndRadius(
                Rect.fromCenter(center: center, width: 7.2, height: 7.2),
                const Radius.circular(2)),
            white);
      }
    }
  }

  void _heart(Canvas c) {
    final heart = Path()
      ..moveTo(24, 41)
      ..cubicTo(19, 38, 3.2, 27, 3.3, 16.4)
      ..cubicTo(3.4, 4.8, 16.8, 2.4, 24, 11)
      ..cubicTo(31.5, 2.4, 44.8, 4.8, 44.7, 16.4)
      ..cubicTo(44.6, 27, 29, 38, 24, 41)
      ..close();
    _fill(c, heart,
        const [Color(0xFFFFBAD6), Color(0xFFFF729F), Color(0xFFDA3C74)],
        edge: const Color(0xFF9A385E), stroke: 1.8);
    _shineLine(
        c,
        Path()
          ..moveTo(8.5, 16.8)
          ..quadraticBezierTo(8.3, 11.6, 13.9, 10.7),
        .86);
    _sparkle(c, const Offset(37, 12.5), 4.3, const Color(0xFFFFF6F9));
    _sparkle(c, const Offset(42.5, 5), 2.7, const Color(0xFFFFD265));
  }

  void _lens(Canvas c) {
    c.save();
    c.translate(29, 29);
    c.rotate(-math.pi / 4);
    _fill(c, _round(-5.4, -1.5, 10.8, 21, 4.9),
        const [Color(0xFF8B84FF), Color(0xFF5146BD)],
        stroke: 1.6);
    c.restore();
    final bezel = Path()..addOval(const Rect.fromLTWH(4, 3.5, 33, 33));
    _fill(c, bezel, const [Color(0xFFB2F3EC), Color(0xFF2CBCCB)],
        edge: const Color(0xFF245567), stroke: 1.8);
    final lens = Path()..addOval(const Rect.fromLTWH(10, 9.5, 21, 21));
    _fill(c, lens, const [Color(0xFFE7FCFF), Color(0xFF9EDFFF)],
        edge: const Color(0xFF3286AB), stroke: 1.4, shadow: false);
    _shineLine(
        c,
        Path()
          ..moveTo(14.5, 20)
          ..quadraticBezierTo(14.2, 15.2, 19, 14),
        .9);
    _sparkle(c, const Offset(25, 16), 3.8, Colors.white);
    _sparkle(c, const Offset(40, 7), 3.3, AppColors.gold);
  }

  void _crown(Canvas c) {
    final crown = Path()
      ..moveTo(4, 13)
      ..lineTo(14, 23)
      ..lineTo(24, 5)
      ..lineTo(34, 23)
      ..lineTo(44, 13)
      ..lineTo(39, 38)
      ..quadraticBezierTo(38.5, 41, 35, 41)
      ..lineTo(13, 41)
      ..quadraticBezierTo(9.5, 41, 9, 38)
      ..close();
    _fill(c, crown,
        const [Color(0xFFFFF9C6), Color(0xFFFFD359), Color(0xFFDD861B)],
        edge: _goldEdge, stroke: 1.85);
    for (final p in [
      const Offset(4.5, 12),
      const Offset(24, 5),
      const Offset(43.5, 12)
    ]) {
      _fill(c, Path()..addOval(Rect.fromCircle(center: p, radius: 3.5)),
          const [Color(0xFFFFFCD8), Color(0xFFFFBB36)],
          edge: _goldEdge, stroke: 1.35, shadow: false);
    }
    _fill(c, _round(9.5, 33.3, 29, 7.3, 3.4),
        const [Color(0xFFFEE993), Color(0xFFEC9D25)],
        edge: _goldEdge, stroke: 1.3, shadow: false);
    final jewel = Path()
      ..moveTo(24, 18)
      ..lineTo(29.3, 24.7)
      ..lineTo(24, 31.3)
      ..lineTo(18.7, 24.7)
      ..close();
    _fill(c, jewel, const [Color(0xFFB0FFF5), Color(0xFF32C6C9)],
        edge: const Color(0xFF347F88), stroke: 1.15, shadow: false);
    c.drawCircle(const Offset(14.5, 28.5), 2.4,
        Paint()..color = const Color(0xFFFFF0BE));
    c.drawCircle(const Offset(33.5, 28.5), 2.4,
        Paint()..color = const Color(0xFFFFF0BE));
    _shineLine(
        c,
        Path()
          ..moveTo(10, 23)
          ..lineTo(12.2, 32),
        .85);
    // Metallic ribbon glides across the crown slowly, not a blinking CTA.
    c.save();
    c.clipPath(crown);
    final sx = -12 + phase * 72;
    final sheen = Path()
      ..moveTo(sx, 0)
      ..lineTo(sx + 9, 0)
      ..lineTo(sx - 5, 44)
      ..lineTo(sx - 14, 44)
      ..close();
    c.drawPath(sheen, Paint()..color = Colors.white.withOpacity(.26));
    c.restore();
    _sparkle(c, const Offset(36, 7), 3.8, const Color(0xFFFFDA61));
  }

  Path _star(Offset center, double radius, double inner) {
    final path = Path();
    for (var i = 0; i < 10; i++) {
      final angle = -math.pi / 2 + i * math.pi / 5;
      final r = i.isEven ? radius : inner;
      final p = center + Offset(math.cos(angle) * r, math.sin(angle) * r);
      if (i == 0) {
        path.moveTo(p.dx, p.dy);
      } else {
        path.lineTo(p.dx, p.dy);
      }
    }
    return path..close();
  }

  void _sparkle(Canvas c, Offset p, double r, Color color) {
    final path = Path()
      ..moveTo(p.dx, p.dy - r)
      ..quadraticBezierTo(p.dx + r * .24, p.dy - r * .24, p.dx + r, p.dy)
      ..quadraticBezierTo(p.dx + r * .24, p.dy + r * .24, p.dx, p.dy + r)
      ..quadraticBezierTo(p.dx - r * .24, p.dy + r * .24, p.dx - r, p.dy)
      ..quadraticBezierTo(p.dx - r * .24, p.dy - r * .24, p.dx, p.dy - r)
      ..close();
    c.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_NavIllustration oldDelegate) =>
      kind != oldDelegate.kind ||
      selected != oldDelegate.selected ||
      (kind == CartoonNavKind.buy && phase != oldDelegate.phase);
}
