import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/game_model.dart';
import '../../data/providers/games_provider.dart';
import 'game_scaffold.dart';

/// Uses actual image crops; each slot represents the corresponding region of
/// the original image, not a labelled number/emoji placeholder.
class PicturePuzzleGamePage extends ConsumerStatefulWidget {
  const PicturePuzzleGamePage({required this.game, super.key});
  final GameModel game;
  @override
  ConsumerState<PicturePuzzleGamePage> createState() => _PicturePuzzleState();
}

class _PicturePuzzleState extends ConsumerState<PicturePuzzleGamePage> {
  final _random = Random();
  late List<int> _pieces, _turns;
  final Set<int> _placed = {};
  int? _selected;
  bool _finished = false;
  int get _columns => widget.game.id == 'puzzle_jigsaw_3' ? 3 : 2;
  int get _rows => widget.game.id == 'puzzle_toddler_sort' ? 1 : _columns;
  int get _count => _columns * _rows;
  bool get _rotate => widget.game.mechanics == 'rotate_puzzle';
  String get _asset => widget.game.id == 'puzzle_jigsaw_3'
      ? 'asset/images/storybook_garden.webp'
      : 'asset/images/fandaq_scene_reading.webp';
  @override
  void initState() {
    super.initState();
    _init();
  }

  void _init() {
    _pieces = List.generate(_count, (i) => i)..shuffle(_random);
    _placed.clear();
    _selected = null;
    _finished = false;
    _turns = List.generate(_count, (_) => _rotate ? 1 + _random.nextInt(3) : 0);
  }

  void _completeIfNeeded() {
    if (_finished ||
        (_rotate ? _turns.any((e) => e != 0) : _placed.length != _count)) {
      return;
    }
    setState(() => _finished = true);
    final score = _count * 10;
    ref.read(gameScoresProvider.notifier).saveScore(widget.game.id, score);
    showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (dialog) => GameResultDialog(
              title: 'تصویر کامل شد!',
              message: 'همه تکه‌ها را درست کنار هم گذاشتی.',
              score: score,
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

  void _place(int slot, int piece) {
    if (_finished || _placed.contains(slot)) return;
    if (slot != piece) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(
            content: Text('این تکه جای دیگری دارد؛ دوباره امتحان کن.'),
            duration: Duration(milliseconds: 650)));
      return;
    }
    setState(() {
      _placed.add(slot);
      _pieces.remove(piece);
      _selected = null;
    });
    _completeIfNeeded();
  }

  Widget _crop(int index, double tile) {
    return ClipRect(
        child: SizedBox(
            width: tile,
            height: tile,
            child: OverflowBox(
                alignment: Alignment.topLeft,
                minWidth: tile * _columns,
                maxWidth: tile * _columns,
                minHeight: tile * _rows,
                maxHeight: tile * _rows,
                child: Transform.translate(
                    offset: Offset(-(index % _columns) * tile,
                        -(index ~/ _columns) * tile),
                    child: Image.asset(_asset,
                        width: tile * _columns,
                        height: tile * _rows,
                        fit: BoxFit.cover)))));
  }

  @override
  Widget build(BuildContext context) {
    final score =
        (_rotate ? _turns.where((e) => e == 0).length : _placed.length) * 10;
    return GameScaffold(
        game: widget.game,
        score: score,
        maxScore: _count * 10,
        onRestart: () => setState(_init),
        child: ListView(padding: const EdgeInsets.all(16), children: [
          Text(
              _rotate
                  ? 'روی تکه‌ها بزن تا تصویر صاف شود'
                  : 'تکه را انتخاب کن و روی جای آن بزن؛ یا آن را بکش',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 12),
          Center(
              child: ConstrainedBox(
                  constraints:
                      const BoxConstraints(maxWidth: 110, maxHeight: 82),
                  child: Image.asset(_asset, fit: BoxFit.contain))),
          const SizedBox(height: 12),
          LayoutBuilder(builder: (context, constraints) {
            final tile = min(constraints.maxWidth, 330.0) / _columns - 3;
            return Center(
                child: SizedBox(
                    width: (tile + 3) * _columns - 3,
                    child: Wrap(
                      spacing: 3,
                      runSpacing: 3,
                      children: [
                        for (var i = 0; i < _count; i++)
                          if (_rotate)
                            InkWell(
                                key: ValueKey('rotate-$i'),
                                onTap: _finished
                                    ? null
                                    : () {
                                        setState(() =>
                                            _turns[i] = (_turns[i] + 1) % 4);
                                        _completeIfNeeded();
                                      },
                                child: RotatedBox(
                                    quarterTurns: _turns[i],
                                    child: _crop(i, tile)))
                          else
                            DragTarget<int>(
                                onAcceptWithDetails: (details) =>
                                    _place(i, details.data),
                                builder: (context, candidates, rejected) => InkWell(
                                    key: ValueKey('slot-$i'),
                                    onTap: _selected == null
                                        ? null
                                        : () => _place(i, _selected!),
                                    child: Container(
                                        width: tile,
                                        height: tile,
                                        decoration: BoxDecoration(
                                            border: Border.all(
                                                color: Theme.of(context)
                                                    .colorScheme
                                                    .outline,
                                                width: candidates.isNotEmpty
                                                    ? 3
                                                    : 1)),
                                        child: Opacity(
                                            opacity:
                                                _placed.contains(i) ? 1 : .18,
                                            child: _crop(i, tile))))),
                      ],
                    )));
          }),
          if (!_rotate) ...[
            const SizedBox(height: 14),
            Text('تکه‌ها',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final p in _pieces)
                    Draggable<int>(
                        data: p,
                        feedback: Material(elevation: 6, child: _crop(p, 74)),
                        childWhenDragging:
                            Opacity(opacity: .25, child: _crop(p, 72)),
                        child: InkWell(
                            key: ValueKey('piece-$p'),
                            onTap: () => setState(() => _selected = p),
                            child: Container(
                                padding: const EdgeInsets.all(3),
                                decoration: BoxDecoration(
                                    border: Border.all(
                                        color: _selected == p
                                            ? Theme.of(context)
                                                .colorScheme
                                                .primary
                                            : Theme.of(context)
                                                .colorScheme
                                                .outline,
                                        width: _selected == p ? 3 : 1)),
                                child: _crop(p, 72)))),
                ]),
          ],
        ]));
  }
}
