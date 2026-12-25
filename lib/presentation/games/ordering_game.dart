import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/utils/fa_digits.dart';
import '../../data/models/game_model.dart';
import '../../data/providers/games_provider.dart';
import 'game_scaffold.dart';

/// Number and shape ordering and word building have actual positional input.
class OrderingGamePage extends ConsumerStatefulWidget {
  const OrderingGamePage({required this.game, super.key});
  final GameModel game;
  @override
  ConsumerState<OrderingGamePage> createState() => _OrderingGameState();
}

class _OrderingGameState extends ConsumerState<OrderingGamePage> {
  final _random = Random();
  late List<String> _answer, _choices;
  final List<int> _selected = [];
  late String _hint;
  int _round = 0, _score = 0;
  bool _done = false;
  bool get _word => widget.game.mechanics == 'word_build';
  bool get _size => widget.game.mechanics == 'size_sort';
  bool get _descending => widget.game.id == 'sorting_big_small';
  static const _words = [
    ('🍎', 'سیب'),
    ('📚', 'کتاب'),
    ('🐶', 'سگ'),
    ('🌙', 'ماه'),
    ('🏠', 'خانه'),
    ('🌳', 'درخت')
  ];

  @override
  void initState() {
    super.initState();
    _next();
  }

  void _next() {
    _selected.clear();
    if (_word) {
      final item = _words[_round % _words.length];
      _hint = item.$1;
      _answer = item.$2.split('');
    } else if (_size) {
      _hint = _descending ? 'از بزرگ به کوچک' : 'از کوچک به بزرگ';
      _answer = ['1', '2', '3', '4'];
      if (_descending) _answer = _answer.reversed.toList();
    } else {
      _hint = 'از کوچک به بزرگ';
      final n = List.generate(20, (i) => i + 1)..shuffle(_random);
      final sorted = n.take(4).toList()..sort();
      _answer = sorted.map((n) => '$n').toList();
    }
    _choices = [..._answer]..shuffle(_random);
    if (_choices.join(' ') == _answer.join(' ') && _choices.length > 1) {
      final first = _choices.removeAt(0);
      _choices.add(first);
    }
  }

  void _restart() => setState(() {
        _score = 0;
        _round = 0;
        _done = false;
        _next();
      });
  void _check() {
    if (_done || _selected.length != _answer.length) return;
    final correct =
        _selected.map((i) => _choices[i]).join(' ') == _answer.join(' ');
    if (!correct) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(
            content: Text('ترتیب درست نیست؛ دوباره بچین.'),
            duration: Duration(milliseconds: 800)));
      setState(_selected.clear);
      return;
    }
    setState(() {
      _score += 10;
      if (_round == 5) {
        _done = true;
      } else {
        _round++;
        _next();
      }
    });
    if (_done) {
      ref.read(gameScoresProvider.notifier).saveScore(widget.game.id, _score);
      showDialog<void>(
          context: context,
          barrierDismissible: false,
          builder: (dialog) => GameResultDialog(
              title: 'عالی بود!',
              message: 'هر شش ترتیب را کامل کردی.',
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

  Widget _value(String value) => _size
      ? Container(
          width: 17 + int.parse(value) * 9.0,
          height: 17 + int.parse(value) * 9.0,
          decoration: BoxDecoration(
              color: widget.game.accentColor, shape: BoxShape.circle))
      : Text(_word ? value : toFaDigits(value),
          style: const TextStyle(fontSize: 25, fontWeight: FontWeight.bold));

  @override
  Widget build(BuildContext context) => GameScaffold(
      game: widget.game,
      score: _score,
      maxScore: 60,
      onRestart: _restart,
      child: ListView(padding: const EdgeInsets.all(16), children: [
        Text(
            _word
                ? 'حروف را به ترتیب انتخاب کن تا نام تصویر ساخته شود'
                : 'به ترتیب درست انتخاب کن',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleLarge),
        Text(_hint,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineMedium),
        const SizedBox(height: 16),
        Wrap(
            alignment: WrapAlignment.center,
            spacing: 6,
            runSpacing: 6,
            children: [
              for (var i = 0; i < _answer.length; i++)
                OutlinedButton(
                    onPressed: _done || i >= _selected.length
                        ? null
                        : () => setState(() => _selected.removeAt(i)),
                    style: OutlinedButton.styleFrom(
                        minimumSize: const Size(60, 60),
                        padding: const EdgeInsets.all(6)),
                    child: i < _selected.length
                        ? _value(_choices[_selected[i]])
                        : const Text('؟')),
            ]),
        const SizedBox(height: 20),
        Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              for (var i = 0; i < _choices.length; i++)
                OutlinedButton(
                    key: ValueKey('order-$i'),
                    onPressed: _done || _selected.contains(i)
                        ? null
                        : () => setState(() => _selected.add(i)),
                    style: OutlinedButton.styleFrom(
                        minimumSize: const Size(64, 64),
                        padding: const EdgeInsets.all(6)),
                    child: _value(_choices[i])),
            ]),
        const SizedBox(height: 20),
        FilledButton(
            onPressed:
                _selected.length == _answer.length && !_done ? _check : null,
            child: const Text('بررسی')),
        TextButton(
            onPressed: _selected.isEmpty || _done
                ? null
                : () => setState(_selected.clear),
            child: const Text('پاک کردن انتخاب')),
      ]));
}
