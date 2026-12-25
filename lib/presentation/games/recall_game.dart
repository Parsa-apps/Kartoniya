import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/game_model.dart';
import '../../data/providers/games_provider.dart';
import 'game_scaffold.dart';

class RecallGamePage extends ConsumerStatefulWidget {
  const RecallGamePage({required this.game, super.key});
  final GameModel game;
  @override
  ConsumerState<RecallGamePage> createState() => _RecallGameState();
}

class _RecallGameState extends ConsumerState<RecallGamePage> {
  static const _icons = ['🔴', '🔵', '🟢', '🟡', '🟣', '🟠'];
  final _random = Random();
  Timer? _timer;
  late List<int> _sequence;
  final List<int> _entered = [];
  int _round = 0, _score = 0;
  bool _preview = true, _ended = false, _feedback = false;
  bool get _position => widget.game.mechanics == 'memory_position';

  @override
  void initState() {
    super.initState();
    _newRound();
  }

  void _newRound() {
    _timer?.cancel();
    _entered.clear();
    _preview = true;
    _feedback = false;
    _sequence = List.generate(_position ? 1 : 3 + _round ~/ 2,
        (_) => _random.nextInt(_position ? 9 : _icons.length));
    _timer = Timer(
        Duration(milliseconds: _position ? 1500 : 2200 + _round * 200), () {
      if (mounted) setState(() => _preview = false);
    });
  }

  void _restart() => setState(() {
        _timer?.cancel();
        _round = 0;
        _score = 0;
        _ended = false;
        _newRound();
      });
  void _pick(int value) {
    if (_preview || _ended || _feedback) return;
    final correct = _sequence[_entered.length] == value;
    setState(() {
      _entered.add(value);
      if (!correct || _entered.length == _sequence.length) {
        _feedback = true;
        if (correct) _score += 10;
      }
    });
    if (!_feedback) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
          content: Text(
              correct ? 'حافظه‌ات عالیه!' : 'این بار نشد؛ دوباره تمرین کنیم'),
          duration: const Duration(milliseconds: 700)));
    _timer = Timer(const Duration(milliseconds: 850), () {
      if (!mounted) return;
      if (_round == 5) {
        setState(() => _ended = true);
        ref.read(gameScoresProvider.notifier).saveScore(widget.game.id, _score);
        showDialog<void>(
            context: context,
            barrierDismissible: false,
            builder: (dialog) => GameResultDialog(
                  title: 'پایان تمرین حافظه',
                  message: 'امتیاز شش مرحله: $_score',
                  score: _score,
                  isWin: _score >= 40,
                  onRestart: () {
                    Navigator.of(dialog).pop();
                    _restart();
                  },
                  onExit: () {
                    Navigator.of(dialog).pop();
                    Navigator.of(context).maybePop();
                  },
                ));
      } else {
        setState(() {
          _round++;
          _newRound();
        });
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GameScaffold(
        game: widget.game,
        score: _score,
        maxScore: 60,
        onRestart: _restart,
        child: ListView(padding: const EdgeInsets.all(14), children: [
          Text('مرحله ${_round + 1} از ۶', textAlign: TextAlign.center),
          const SizedBox(height: 12),
          Text(
              _preview
                  ? 'به خاطر بسپار!'
                  : _position
                      ? 'ستاره در کدام خانه بود؟'
                      : 'رنگ‌ها را به ترتیب بزن',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 16),
          if (!_position) ...[
            Card(
                child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Wrap(
                        alignment: WrapAlignment.center,
                        spacing: 6,
                        runSpacing: 6,
                        children: List.generate(
                            _sequence.length,
                            (i) => Text(
                                _preview || _feedback
                                    ? _icons[_sequence[i]]
                                    : i < _entered.length
                                        ? _icons[_entered[i]]
                                        : '❔',
                                style: const TextStyle(fontSize: 32)))))),
            const SizedBox(height: 20),
          ],
          Center(
              child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 320),
                  child: GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 3,
                            crossAxisSpacing: 8,
                            mainAxisSpacing: 8),
                    itemCount: _position ? 9 : _icons.length,
                    itemBuilder: (context, i) {
                      final visible = _preview || _feedback;
                      final label = _position
                          ? visible && _sequence.single == i
                              ? '⭐'
                              : '▫️'
                          : _icons[i];
                      return OutlinedButton(
                          onPressed: visible || _ended ? null : () => _pick(i),
                          style: OutlinedButton.styleFrom(
                              padding: EdgeInsets.zero),
                          child: Text(label,
                              style: const TextStyle(fontSize: 34)));
                    },
                  ))),
        ]));
  }
}
