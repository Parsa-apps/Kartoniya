import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/models/game_model.dart';
import '../../data/providers/games_provider.dart';
import 'game_scaffold.dart';

/// Guided handwriting practice: follow the visible path in order. Completion
/// requires the finger to visit each consecutive waypoint, not arbitrary taps.
class TracingGamePage extends ConsumerStatefulWidget {
  const TracingGamePage({required this.game, super.key});
  final GameModel game;
  @override
  ConsumerState<TracingGamePage> createState() => _TracingGameState();
}

class _TracingGameState extends ConsumerState<TracingGamePage> {
  static const _letters = [
    (
      'ا',
      [Offset(.55, .15), Offset(.55, .35), Offset(.55, .55), Offset(.55, .75)]
    ),
    (
      'ل',
      [
        Offset(.74, .12),
        Offset(.74, .35),
        Offset(.74, .58),
        Offset(.65, .77),
        Offset(.47, .82),
        Offset(.30, .76),
        Offset(.25, .60)
      ]
    ),
    (
      'د',
      [
        Offset(.62, .28),
        Offset(.74, .42),
        Offset(.75, .57),
        Offset(.62, .70),
        Offset(.45, .70),
        Offset(.31, .66)
      ]
    ),
    (
      'ر',
      [
        Offset(.67, .35),
        Offset(.72, .53),
        Offset(.63, .70),
        Offset(.45, .82),
        Offset(.28, .83)
      ]
    ),
    (
      'و',
      [
        Offset(.68, .28),
        Offset(.56, .21),
        Offset(.45, .29),
        Offset(.49, .42),
        Offset(.69, .42),
        Offset(.69, .58),
        Offset(.56, .75),
        Offset(.38, .82)
      ]
    ),
  ];
  final List<Offset?> _strokes = [];
  int _round = 0, _visited = 0, _score = 0;
  bool _done = false;
  List<Offset> get _guide => _letters[_round].$2;
  @override
  void dispose() {
    super.dispose();
  }

  void _draw(Offset point, Size size) {
    if (_done || _visited == _guide.length) return;
    final normalized = Offset(point.dx / size.width, point.dy / size.height);
    if (normalized.dx < 0 ||
        normalized.dx > 1 ||
        normalized.dy < 0 ||
        normalized.dy > 1) return;
    setState(() {
      _strokes.add(normalized);
      if ((normalized - _guide[_visited]).distance < .14) _visited++;
    });
  }

  void _next() {
    if (_visited != _guide.length || _done) return;
    setState(() {
      _score += 10;
      if (_round == _letters.length - 1) {
        _done = true;
      } else {
        _round++;
        _visited = 0;
        _strokes.clear();
      }
    });
    if (_done) {
      ref.read(gameScoresProvider.notifier).saveScore(widget.game.id, _score);
      showDialog<void>(
          context: context,
          barrierDismissible: false,
          builder: (dialog) => GameResultDialog(
              title: 'آفرین نویسنده!',
              message: 'حرکت‌های نوشتن پنج حرف را تمرین کردی.',
              score: _score,
              isWin: true,
              onRestart: () {
                Navigator.of(dialog).pop();
                _restart();
              },
              onExit: () {
                Navigator.of(dialog).pop();
                Navigator.of(context).maybePop();
              }));
    }
  }

  void _restart() => setState(() {
        _round = 0;
        _score = 0;
        _visited = 0;
        _strokes.clear();
        _done = false;
      });
  @override
  Widget build(BuildContext context) => GameScaffold(
      game: widget.game,
      score: _score,
      maxScore: 50,
      onRestart: _restart,
      child: ListView(padding: const EdgeInsets.all(16), children: [
        Text(
            'حرف «${_letters[_round].$1}»؛ از نقطهٔ مشخص‌شده مسیر را دنبال کن.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 14),
        LayoutBuilder(builder: (context, c) {
          final side = min(c.maxWidth, 340.0);
          return Center(
              child: SizedBox(
                  width: side,
                  height: side,
                  child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onPanStart: (e) =>
                          _draw(e.localPosition, Size.square(side)),
                      onPanUpdate: (e) =>
                          _draw(e.localPosition, Size.square(side)),
                      onPanEnd: (_) => setState(() => _strokes.add(null)),
                      child: CustomPaint(
                          painter: _TracePainter(
                              guide: _guide,
                              strokes: List.of(_strokes),
                              visited: _visited,
                              theme: Theme.of(context).colorScheme)))));
        }),
        const SizedBox(height: 12),
        LinearProgressIndicator(value: _visited / _guide.length),
        const SizedBox(height: 12),
        FilledButton(
            onPressed: _visited == _guide.length && !_done ? _next : null,
            child: const Text('مرحله بعد')),
        TextButton(
            onPressed: () => setState(() {
                  _visited = 0;
                  _strokes.clear();
                }),
            child: const Text('پاک کردن خط')),
      ]));
}

class _TracePainter extends CustomPainter {
  const _TracePainter(
      {required this.guide,
      required this.strokes,
      required this.visited,
      required this.theme});
  final List<Offset> guide;
  final List<Offset?> strokes;
  final int visited;
  final ColorScheme theme;
  @override
  void paint(Canvas canvas, Size size) {
    Offset point(Offset o) => Offset(o.dx * size.width, o.dy * size.height);
    canvas.drawRRect(
        RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(16)),
        Paint()..color = theme.surfaceVariant);
    final path = Path()..moveTo(point(guide.first).dx, point(guide.first).dy);
    for (final p in guide.skip(1)) {
      path.lineTo(point(p).dx, point(p).dy);
    }
    canvas.drawPath(
        path,
        Paint()
          ..color = theme.outline.withOpacity(.30)
          ..strokeWidth = 20
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..style = PaintingStyle.stroke);
    for (var i = 1; i < strokes.length; i++) {
      final a = strokes[i - 1], b = strokes[i];
      if (a != null && b != null) {
        canvas.drawLine(
            point(a),
            point(b),
            Paint()
              ..color = theme.primary
              ..strokeWidth = 9
              ..strokeCap = StrokeCap.round);
      }
    }
    for (var i = 0; i < guide.length; i++) {
      canvas.drawCircle(
          point(guide[i]),
          i == visited ? 12 : 7,
          Paint()
            ..color = i < visited
                ? Colors.green
                : i == visited
                    ? theme.primary
                    : theme.outline.withOpacity(.45));
    }
  }

  @override
  bool shouldRepaint(covariant _TracePainter old) => true;
}
