import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/models/game_model.dart';
import '../../data/providers/games_provider.dart';
import 'game_scaffold.dart';

/// Randomized connected maze carved by depth-first search; every reachable
/// floor and the goal share the same connected component, including stars.
List<List<int>> generateMaze(int size, Random random) {
  assert(size >= 3 && size.isOdd);
  final grid = List.generate(size, (_) => List.filled(size, 1));
  void carve(int r, int c) {
    grid[r][c] = 0;
    final dirs = [(2, 0), (-2, 0), (0, 2), (0, -2)]..shuffle(random);
    for (final d in dirs) {
      final nr = r + d.$1, nc = c + d.$2;
      if (nr < 0 || nc < 0 || nr >= size || nc >= size || grid[nr][nc] != 1) {
        continue;
      }
      grid[r + d.$1 ~/ 2][c + d.$2 ~/ 2] = 0;
      carve(nr, nc);
    }
  }

  carve(0, 0);
  grid[0][0] = 2;
  grid[size - 1][size - 1] = 3;
  return grid;
}

class MazeGamePage extends ConsumerStatefulWidget {
  const MazeGamePage({required this.game, super.key});
  final GameModel game;
  @override
  ConsumerState<MazeGamePage> createState() => _MazeGameState();
}

class _MazeGameState extends ConsumerState<MazeGamePage> {
  final _random = Random();
  late List<List<int>> _maze;
  final Set<int> _stars = {};
  int _r = 0, _c = 0, _moves = 0, _totalStars = 0;
  bool _won = false;
  int get _size => widget.game.id == 'maze_toddler' ? 3 : 5;
  bool get _collect => widget.game.mechanics == 'maze_collect';
  String get _player => switch (widget.game.id) {
        'maze_forest' => '🐇',
        'maze_space' => '🚀',
        'maze_water' => '💧',
        _ => '🧒'
      };
  String get _goal => switch (widget.game.id) {
        'maze_forest' => '🥕',
        'maze_space' => '🪐',
        'maze_water' => '🌷',
        _ => '🏁'
      };
  int get _score => (100 - _moves * 2).clamp(10, 100).toInt();
  @override
  void initState() {
    super.initState();
    _init();
  }

  void _init() {
    _maze = generateMaze(_size, _random);
    _r = 0;
    _c = 0;
    _moves = 0;
    _won = false;
    _stars.clear();
    if (_collect) {
      final open = [
        for (var r = 0; r < _size; r++)
          for (var c = 0; c < _size; c++)
            if (_maze[r][c] == 0) r * _size + c
      ]..shuffle(_random);
      _stars.addAll(open.take(3));
    }
    _totalStars = _stars.length;
  }

  void _move(int dr, int dc) {
    if (_won || dr.abs() + dc.abs() != 1) return;
    final nr = _r + dr, nc = _c + dc;
    if (nr < 0 || nc < 0 || nr >= _size || nc >= _size || _maze[nr][nc] == 1) {
      return;
    }
    if (_maze[nr][nc] == 3 && _stars.isNotEmpty) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(
            content: Text('اول همهٔ ستاره‌ها را جمع کن.'),
            duration: Duration(milliseconds: 650)));
    }
    setState(() {
      _r = nr;
      _c = nc;
      _moves++;
      _stars.remove(nr * _size + nc);
      _won = _maze[nr][nc] == 3 && _stars.isEmpty;
    });
    if (_won) {
      ref.read(gameScoresProvider.notifier).saveScore(widget.game.id, _score);
      showDialog<void>(
          context: context,
          barrierDismissible: false,
          builder: (dialog) => GameResultDialog(
              title: 'رسیدی!',
              message: 'ماز را در $_moves حرکت حل کردی.',
              score: _score,
              isWin: true,
              onRestart: () {
                Navigator.of(dialog).pop();
                setState(_init);
              },
              onExit: () {
                Navigator.of(dialog).pop();
                Navigator.of(context).maybePop();
              }));
    }
  }

  Widget _arrow(IconData icon, int dr, int dc, String label) => IconButton(
      tooltip: label,
      onPressed: () => _move(dr, dc),
      icon: Icon(icon),
      style: IconButton.styleFrom(
          backgroundColor: widget.game.accentColor.withOpacity(.20)));
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return GameScaffold(
        game: widget.game,
        score: _score,
        maxScore: 100,
        onRestart: () => setState(_init),
        child: ListView(padding: const EdgeInsets.all(12), children: [
          Text(
              _collect
                  ? 'ستاره‌ها را جمع کن و به $_goal برس'
                  : '$_player را به $_goal برسان',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge),
          Text(
              'حرکت: $_moves ${_collect ? ' • ستاره‌ها: ${_totalStars - _stars.length}/$_totalStars' : ''}',
              textAlign: TextAlign.center),
          const SizedBox(height: 10),
          Center(
              child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 310),
                  child: Directionality(
                      textDirection: TextDirection.ltr,
                      child: GridView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          gridDelegate:
                              SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: _size,
                                  crossAxisSpacing: 3,
                                  mainAxisSpacing: 3),
                          itemCount: _size * _size,
                          itemBuilder: (context, i) {
                            final r = i ~/ _size,
                                c = i % _size,
                                cell = _maze[r][c],
                                player = r == _r && c == _c;
                            final emoji = player
                                ? _player
                                : cell == 3
                                    ? _goal
                                    : _stars.contains(i)
                                        ? '⭐'
                                        : cell == 1
                                            ? '▫️'
                                            : '';
                            return InkWell(
                                onTap: () => _move(r - _r, c - _c),
                                child: Container(
                                    decoration: BoxDecoration(
                                        color: player
                                            ? widget.game.accentColor
                                                .withOpacity(.55)
                                            : cell == 1
                                                ? scheme.onSurface
                                                    .withOpacity(.70)
                                                : scheme.surfaceVariant,
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(
                                            color: scheme.outline
                                                .withOpacity(.35))),
                                    child: Center(
                                        child: Text(emoji,
                                            style: const TextStyle(
                                                fontSize: 23)))));
                          })))),
          const SizedBox(height: 10),
          Directionality(
              textDirection: TextDirection.ltr,
              child: Column(children: [
                _arrow(Icons.arrow_upward_rounded, -1, 0, 'بالا'),
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  _arrow(Icons.arrow_back_rounded, 0, -1, 'چپ'),
                  const SizedBox(width: 35),
                  _arrow(Icons.arrow_forward_rounded, 0, 1, 'راست')
                ]),
                _arrow(Icons.arrow_downward_rounded, 1, 0, 'پایین'),
              ])),
        ]));
  }
}
