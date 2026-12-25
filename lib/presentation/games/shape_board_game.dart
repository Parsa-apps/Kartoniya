import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/models/game_model.dart';
import '../../data/providers/games_provider.dart';
import 'game_scaffold.dart';

/// A shape mosaic: matching pieces have different silhouettes and rotation.
/// Tap and drag both work; misplaced pieces stay available for another try.
class ShapeBoardGamePage extends ConsumerStatefulWidget {
  const ShapeBoardGamePage({required this.game, super.key});
  final GameModel game;
  @override
  ConsumerState<ShapeBoardGamePage> createState() => _ShapeBoardState();
}

class _ShapeBoardState extends ConsumerState<ShapeBoardGamePage> {
  final _random = Random();
  late List<int> _pieces;
  final Set<int> _placed = {};
  int? _selected;
  bool _done = false;
  bool get _tangram => widget.game.mechanics == 'tangram';
  int get _size => _tangram || widget.game.mechanics == 'block_fit' ? 6 : 4;
  @override
  void initState() {
    super.initState();
    _init();
  }

  void _init() {
    _pieces = List.generate(_size, (i) => i)..shuffle(_random);
    _placed.clear();
    _selected = null;
    _done = false;
  }

  void _place(int piece, int target) {
    if (_placed.contains(target) || _done) return;
    if (piece != target) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(
            content: Text('این شکل اینجا جا نمی‌شود.'),
            duration: Duration(milliseconds: 600)));
      return;
    }
    setState(() {
      _placed.add(target);
      _pieces.remove(piece);
      _selected = null;
    });
    if (_placed.length == _size) {
      _done = true;
      ref
          .read(gameScoresProvider.notifier)
          .saveScore(widget.game.id, _size * 10);
      showDialog<void>(
          context: context,
          barrierDismissible: false,
          builder: (dialog) => GameResultDialog(
                title: 'آفرین!',
                message: 'تمام شکل‌ها را درست جا دادی.',
                score: _size * 10,
                isWin: true,
                onRestart: () {
                  Navigator.of(dialog).pop();
                  setState(_init);
                },
                onExit: () {
                  Navigator.of(dialog).pop();
                  Navigator.of(context).maybePop();
                },
              ));
    }
  }

  Widget _shape(int i, {required bool outline, double size = 76}) {
    return SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
            painter: _ShapePainter(
                id: i,
                tangram: _tangram,
                outline: outline,
                outlineColor: Theme.of(context).colorScheme.onSurfaceVariant)));
  }

  @override
  Widget build(BuildContext context) => GameScaffold(
      game: widget.game,
      score: _placed.length * 10,
      maxScore: _size * 10,
      onRestart: () => setState(_init),
      child: ListView(padding: const EdgeInsets.all(12), children: [
        Text(
            _tangram
                ? 'مثلث‌ها و مربع‌ها را در جای خود بچین تا الگوی خانه کامل شود'
                : 'قطعه را با شکل هم‌اندازه و هم‌شکل جفت کن',
            style: Theme.of(context).textTheme.titleMedium,
            textAlign: TextAlign.center),
        const SizedBox(height: 12),
        Center(
            child: SizedBox(
                width: 252,
                child: Wrap(alignment: WrapAlignment.center, children: [
                  for (var i = 0; i < _size; i++)
                    DragTarget<int>(
                        onAcceptWithDetails: (details) =>
                            _place(details.data, i),
                        builder: (context, candidates, rejected) => InkWell(
                            key: ValueKey('shape-target-$i'),
                            onTap: _selected == null
                                ? null
                                : () => _place(_selected!, i),
                            child: _shape(i,
                                outline: !_placed.contains(i), size: 82))),
                ]))),
        const SizedBox(height: 16),
        const Text('قطعه‌ها', textAlign: TextAlign.center),
        const SizedBox(height: 8),
        Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final piece in _pieces)
                Draggable<int>(
                    data: piece,
                    feedback: _shape(piece, outline: false),
                    child: InkWell(
                        onTap: () => setState(() => _selected = piece),
                        child: DecoratedBox(
                            decoration: BoxDecoration(
                                border: Border.all(
                                    color: _selected == piece
                                        ? Theme.of(context).colorScheme.primary
                                        : Colors.transparent,
                                    width: 3),
                                borderRadius: BorderRadius.circular(10)),
                            child: _shape(piece, outline: false)))),
            ]),
      ]));
}

class _ShapePainter extends CustomPainter {
  const _ShapePainter(
      {required this.id,
      required this.tangram,
      required this.outline,
      required this.outlineColor});
  final int id;
  final bool tangram, outline;
  final Color outlineColor;
  static const colors = [
    Colors.blue,
    Colors.orange,
    Colors.teal,
    Colors.purple,
    Colors.pink,
    Colors.green
  ];
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final p = Path();
    if (tangram && id < 4) {
      final corners = [
        Offset(w * .08, h * .08),
        Offset(w * .92, h * .08),
        Offset(w * .92, h * .92),
        Offset(w * .08, h * .92)
      ];
      p.moveTo(corners[id].dx, corners[id].dy);
      for (final j in [1, 2]) {
        final c = corners[(id + j) % 4];
        p.lineTo(c.dx, c.dy);
      }
      p.close();
    } else if (!tangram && id == 0) {
      p.addOval(Rect.fromLTWH(w * .10, h * .10, w * .8, h * .8));
    } else if (!tangram && id == 1) {
      p.moveTo(w * .5, h * .08);
      p.lineTo(w * .95, h * .9);
      p.lineTo(w * .05, h * .9);
      p.close();
    } else if (id == 3) {
      p.moveTo(w * .5, h * .05);
      p.lineTo(w * .95, h * .5);
      p.lineTo(w * .5, h * .95);
      p.lineTo(w * .05, h * .5);
      p.close();
    } else if (id == 4) {
      p.moveTo(w * .25, h * .08);
      p.lineTo(w * .9, h * .08);
      p.lineTo(w * .75, h * .92);
      p.lineTo(w * .1, h * .92);
      p.close();
    } else if (id == 5 && !tangram) {
      p.moveTo(w * .30, h * .10);
      p.lineTo(w * .70, h * .10);
      p.lineTo(w * .95, h * .90);
      p.lineTo(w * .05, h * .90);
      p.close();
    } else {
      p.addRRect(RRect.fromRectAndRadius(
          Rect.fromLTWH(w * .1, h * .1, w * .8, h * .8),
          const Radius.circular(5)));
    }
    canvas.drawPath(p,
        Paint()..color = outline ? outlineColor.withOpacity(.10) : colors[id]);
    canvas.drawPath(
        p,
        Paint()
          ..color = outline ? outlineColor : Colors.black.withOpacity(.18)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2);
  }

  @override
  bool shouldRepaint(covariant _ShapePainter old) =>
      old.id != id ||
      old.outline != outline ||
      old.outlineColor != outlineColor ||
      old.tangram != tangram;
}
