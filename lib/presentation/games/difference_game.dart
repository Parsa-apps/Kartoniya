import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/game_model.dart';
import '../../data/providers/games_provider.dart';
import 'game_scaffold.dart';

/// Two complete illustrated emoji scenes, with five changed cells; hidden-object
/// rounds instead embed five targets in a scene of distractors.
class SceneChallenge {
  const SceneChallenge(
      this.reference, this.scene, this.solutions, this.targets);
  final List<String> reference, scene, targets;
  final Set<int> solutions;
}

SceneChallenge makeSceneChallenge(GameModel game, Random random) {
  final hidden = game.mechanics == 'hidden_objects';
  final pool = switch (game.id) {
    'difference_sea' => [
        '🐟',
        '🐠',
        '🦀',
        '🐬',
        '🐙',
        '🦑',
        '🐚',
        '🪸',
        '🐡',
        '🦈'
      ],
    'difference_city' => [
        '🏠',
        '🏢',
        '🚗',
        '🚕',
        '🚲',
        '🚌',
        '🚦',
        '🌳',
        '🏪',
        '🚒'
      ],
    'difference_animals' => [
        '🐶',
        '🐱',
        '🦁',
        '🐰',
        '🐼',
        '🐨',
        '🦊',
        '🐻',
        '🐯',
        '🐸'
      ],
    'difference_space' => [
        '⭐',
        '🌙',
        '☀️',
        '🪐',
        '🌍',
        '🚀',
        '☄️',
        '✨',
        '🌟',
        '💫'
      ],
    'hidden_room' => [
        '🧸',
        '🪁',
        '⚽',
        '🚗',
        '🎲',
        '🪀',
        '🛏️',
        '🪑',
        '📚',
        '🧦'
      ],
    'hidden_beach' => [
        '🐚',
        '🦀',
        '🪸',
        '🐠',
        '⭐',
        '🏖️',
        '🪣',
        '🩴',
        '☀️',
        '🌴'
      ],
    'hidden_kitchen' => [
        '🍏',
        '🍊',
        '🍇',
        '🍓',
        '🍌',
        '🥣',
        '🍽️',
        '☕',
        '🥄',
        '🫖'
      ],
    _ => ['🌳', '🌲', '🦊', '🐇', '🍄', '🦉', '🍃', '🐿️', '🦌', '🌼'],
  };
  final indexes = List.generate(16, (i) => i)..shuffle(random);
  final solutions = indexes.take(5).toSet();
  if (hidden) {
    final targets = pool.take(5).toList();
    final background = pool.skip(5).toList();
    final scene =
        List.generate(16, (_) => background[random.nextInt(background.length)]);
    for (var i = 0; i < solutions.length; i++) {
      scene[solutions.elementAt(i)] = targets[i];
    }
    return SceneChallenge(const [], scene, solutions, targets);
  }
  final reference = List.generate(16, (_) => pool[random.nextInt(pool.length)]);
  final scene = [...reference];
  for (final i in solutions) {
    final replacement = pool.where((e) => e != reference[i]).toList();
    scene[i] = replacement[random.nextInt(replacement.length)];
  }
  return SceneChallenge(reference, scene, solutions, const []);
}

class DifferenceGamePage extends ConsumerStatefulWidget {
  const DifferenceGamePage({required this.game, super.key});
  final GameModel game;
  @override
  ConsumerState<DifferenceGamePage> createState() => _DifferenceGamePageState();
}

class _DifferenceGamePageState extends ConsumerState<DifferenceGamePage> {
  late SceneChallenge _challenge;
  final Set<int> _found = {};
  final _random = Random();
  bool get _hidden => widget.game.mechanics == 'hidden_objects';
  @override
  void initState() {
    super.initState();
    _init();
  }

  void _init() {
    _challenge = makeSceneChallenge(widget.game, _random);
    _found.clear();
  }

  void _tap(int i) {
    if (_found.contains(i) || _found.length == 5) return;
    if (!_challenge.solutions.contains(i)) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(
            content: Text('دوباره با دقت نگاه کن!'),
            duration: Duration(milliseconds: 600)));
      return;
    }
    setState(() => _found.add(i));
    if (_found.length == 5) {
      ref.read(gameScoresProvider.notifier).saveScore(widget.game.id, 50);
      showDialog<void>(
          context: context,
          barrierDismissible: false,
          builder: (dialog) => GameResultDialog(
                title: 'پیدا کردی!',
                message: _hidden
                    ? 'هر پنج شیء را پیدا کردی.'
                    : 'هر پنج تفاوت را پیدا کردی.',
                score: 50,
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

  Widget _board(List<String> cells, {required bool interactive}) {
    return LayoutBuilder(builder: (context, constraints) {
      final size = min(constraints.maxWidth, 320.0);
      return Center(
          child: SizedBox(
              width: size,
              child: GridView.builder(
                  physics: const NeverScrollableScrollPhysics(),
                  shrinkWrap: true,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 4,
                      crossAxisSpacing: 5,
                      mainAxisSpacing: 5),
                  itemCount: cells.length,
                  itemBuilder: (context, i) {
                    final found = _found.contains(i);
                    final scheme = Theme.of(context).colorScheme;
                    final tile = DecoratedBox(
                        decoration: BoxDecoration(
                            color: found
                                ? Colors.green.withOpacity(.22)
                                : scheme.surfaceVariant,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                                color: found
                                    ? Colors.green
                                    : scheme.outline.withOpacity(.35),
                                width: found ? 3 : 1)),
                        child: Center(
                            child: Text(cells[i],
                                style:
                                    TextStyle(fontSize: min(34, size / 9)))));
                    return interactive
                        ? InkWell(
                            key: ValueKey('scene-$i'),
                            onTap: () => _tap(i),
                            borderRadius: BorderRadius.circular(12),
                            child: tile)
                        : tile;
                  })));
    });
  }

  @override
  Widget build(BuildContext context) {
    return GameScaffold(
        game: widget.game,
        score: _found.length * 10,
        maxScore: 50,
        onRestart: () => setState(_init),
        child: ListView(padding: const EdgeInsets.all(12), children: [
          Text(
              _hidden
                  ? 'این پنج شیء را در تصویر پیدا کن'
                  : 'دو تصویر را مقایسه کن؛ تفاوت‌ها را در تصویر دوم لمس کن',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          if (_hidden)
            Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                children: _challenge.targets
                    .map((t) => Chip(
                        label: Text(t, style: const TextStyle(fontSize: 24)),
                        avatar: _found.any((i) => _challenge.scene[i] == t)
                            ? const Icon(Icons.check_circle,
                                color: Colors.green)
                            : null))
                    .toList())
          else ...[
            const Text('تصویر اول', textAlign: TextAlign.center),
            _board(_challenge.reference, interactive: false),
            const SizedBox(height: 12),
            const Text('تصویر دوم', textAlign: TextAlign.center),
          ],
          _board(_challenge.scene, interactive: true),
          const SizedBox(height: 12),
          Text('پیدا شده: ${_found.length} / ۵', textAlign: TextAlign.center),
        ]));
  }
}
