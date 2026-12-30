import 'dart:math' as math;

import 'package:flutter/material.dart';

/// The illustration is isolated from the interactive foreground.
class StoryValley extends StatefulWidget {
  const StoryValley({super.key});

  @override
  State<StoryValley> createState() => _StoryValleyState();
}

class _StoryValleyState extends State<StoryValley>
    with SingleTickerProviderStateMixin {
  late final AnimationController trip = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 16),
    value: .42,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.of(context).disableAnimations || !TickerMode.of(context)) {
      trip.stop();
    } else if (!trip.isAnimating) {
      trip.repeat();
    }
  }

  @override
  void dispose() {
    trip.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
        child: CustomPaint(
          painter: _ValleyPainter(trip, Theme.of(context).brightness == Brightness.dark),
        ),
      );
}

class _ValleyPainter extends CustomPainter {
  _ValleyPainter(this.trip, this.night) : super(repaint: trip);
  final Animation<double> trip;
  final bool night;

  @override
  void paint(Canvas canvas, Size size) {
    final t = trip.value;
    final w = size.width;
    final h = size.height;
    final phase = t * 2 * math.pi;
    final brush = Paint();
    void dot(double x, double y, double radius, int color) {
      canvas.drawCircle(Offset(x, y), radius, brush..color = Color(color));
    }

    void box(double x, double y, double width, double height, int color,
        [double radius = 2]) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(x, y, width, height), Radius.circular(radius)),
        brush..color = Color(color),
      );
    }

    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, Paint()..shader = LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: night
          ? const [Color(0xff191943), Color(0xff38297c), Color(0xff166384)]
          : const [Color(0xff34216e), Color(0xff5135a3), Color(0xff147997)],
    ).createShader(Offset.zero & size));
    for (var i = 0; i < 24; i++) {
      final x = ((i * 73 + 14) % 211) / 211 * w;
      final y = (i * 39 + 5) % 77 / 100 * h;
      final r = 1.25 + .75 * math.sin(phase * 3 + i);
      dot(x, y, r, 0x85fff5d5);
      if (i % 5 == 0) {
        box(x - .55, y - 2.4 * r, 1.1, 4.8 * r, 0xbafff3b4);
        box(x - 2 * r, y - .55, 4 * r, 1.1, 0xbafff3b4);
      }
    }
    final moon = w - 47;
    dot(moon, 44, 44, 0x22fff1ac);
    dot(moon, 44, 37, 0x44fff1ac);
    dot(moon, 44, 32, night ? 0xffc7e9ff : 0xffffda8a);
    for (var layer = 0; layer < 2; layer++) {
      final ridge = Path()..moveTo(-60, h);
      final drift = (layer + 1) * 5 * math.sin(phase);
      final base = h - 24 + layer * 9;
      ridge.lineTo(-60, base);
      for (double x = -60; x < w + 110; x += 94) {
        ridge.quadraticBezierTo(x + 47 + drift, base - 34 + layer * 12,
            x + 94, base);
      }
      ridge.lineTo(w + 110, h);
      canvas.drawPath(ridge..close(), brush..color = Color(layer == 0 ? 0xff217e9d : 0xff17537f));
    }

    // Arched viaduct and carriage lights.
    box(0, h - 10, w, 10, 0xff161940, 0);
    for (double x = 10; x < w; x += 25) {
      dot(x, h + 1, 8, 0xff4284a2);
    }
    box(0, h - 12, w, 2, 0xffffba67, 0);
    canvas.translate(w + 12 - (w + 138) * t, h - 15);
    for (var i = 0; i < 4; i++) {
      final x = i * 27.0;
      box(x, -10, 25, 10, i == 0 ? 0xffff6948 : 0xffffb446);
      box(x - 1, -12, 27, 3, 0xffb83c68);
      for (var j = 0; j < 3; j++) {
        box(x + 3 + j * 7, -8, 5, 5, 0xfffff0b0, 1);
      }
      for (final dx in [5.0, 20.0]) {
        dot(x + dx, 0, 3, 0xff241a49);
        dot(x + dx, 0, 1, 0xffb2ddfb);
      }
    }
    box(1, -17, 5, 6, 0xff241a49);
    dot(0, -4, 2, 0xfffff1a0);
    for (var i = 0; i < 5; i++) {
      final u = (t * 12 + i / 5) % 1;
      dot(4 + 22 * u, -19 - 10 * u, 1 + 3 * u,
          Colors.white.withOpacity(.55 * (1 - u)).value);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ValleyPainter oldDelegate) =>
      oldDelegate.trip != trip || oldDelegate.night != night;
}

/// Twin velvet panels lift apart on the existing splash clock.
class CinemaCurtain extends CustomPainter {
  CinemaCurtain(this.opening) : super(repaint: opening);
  final Animation<double> opening;

  @override
  void paint(Canvas canvas, Size size) {
    final t = Curves.easeInOutCubic.transform((opening.value / .86).clamp(0.0, 1.0));
    if (t >= 1) return;
    final w = size.width * .51;
    final h = size.height;
    final panel = Path()
      ..lineTo(w * (1 - t), 0)
      ..quadraticBezierTo(w * (1 - t) * (1 - 1.45 * t), h * .55, w * (1 - t), h)
      ..lineTo(0, h)
      ..close();
    final velvet = Paint()..shader = const LinearGradient(
      colors: [Color(0xff370e46), Color(0xff981248), Color(0xffd83359), Color(0xff370e46)],
      tileMode: TileMode.repeated,
    ).createShader(Rect.fromLTWH(-w * t, 0, w / 6, h));
    final braid = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..color = const Color(0xffffce72);
    canvas.save();
    for (var i = 0; i < 2; i++) {
      canvas.drawPath(panel, velvet);
      canvas.drawPath(panel, braid);
      canvas.translate(size.width, 0);
      canvas.scale(-1, 1);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(CinemaCurtain oldDelegate) => oldDelegate.opening != opening;
}
