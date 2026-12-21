import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/models/game_model.dart';
import '../../data/providers/games_provider.dart';
import 'game_scaffold.dart';

class WordSearchGamePage extends ConsumerStatefulWidget {
  const WordSearchGamePage({required this.game, super.key});
  final GameModel game;
  @override
  ConsumerState<WordSearchGamePage> createState() => _WordSearchState();
}

class _WordSearchState extends ConsumerState<WordSearchGamePage> {
  static const _words = ['کتاب', 'سیب', 'ماه', 'گل', 'درخت', 'خانه'];
  static const _alphabet = [
    'ا',
    'ب',
    'پ',
    'ت',
    'ج',
    'خ',
    'د',
    'ر',
    'ز',
    'س',
    'ش',
    'ک',
    'گ',
    'ل',
    'م',
    'ن',
    'و',
    'ه',
    'ی'
  ];
  final _random = Random();
  late List<String> _cells;
  late List<int> _path;
  final List<int> _selected = [];
  int _round = 0, _score = 0;
  bool _done = false;
  @override
  void initState() {
    super.initState();
    _next();
  }

  void _next() {
    _selected.clear();
    final word = _words[_round];
    _cells =
        List.generate(25, (_) => _alphabet[_random.nextInt(_alphabet.length)]);
    final vertical = _round.isOdd;
    final row =
        vertical ? _random.nextInt(6 - word.length) : _random.nextInt(5);
    final col = vertical
        ? _random.nextInt(5)
        : word.length - 1 + _random.nextInt(6 - word.length);
    _path = List.generate(
        word.length, (i) => vertical ? (row + i) * 5 + col : row * 5 + col - i);
    for (var i = 0; i < _path.length; i++) {
      _cells[_path[i]] = word[i];
    }
  }

  void _restart() => setState(() {
        _round = 0;
        _score = 0;
        _done = false;
        _next();
      });
  void _tap(int i) {
    if (_done) return;
    if (_selected.isNotEmpty && _selected.last == i) return;
    if (_path[_selected.length] != i) {
      setState(_selected.clear);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(
            content: Text('حروف کنار هم را به ترتیب واژه انتخاب کن.'),
            duration: Duration(milliseconds: 650)));
      return;
    }
    setState(() {
      _selected.add(i);
      if (_selected.length == _path.length) {
        _score += 10;
        if (_round == _words.length - 1) {
          _done = true;
        } else {
          _round++;
          _next();
        }
      }
    });
    if (_done) {
      ref.read(gameScoresProvider.notifier).saveScore(widget.game.id, _score);
      showDialog<void>(
          context: context,
          barrierDismissible: false,
          builder: (dialog) => GameResultDialog(
              title: 'واژه‌ها پیدا شدند!',
              message: 'تمام واژه‌های پنهان را پیدا کردی.',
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

  @override
  Widget build(BuildContext context) => GameScaffold(
      game: widget.game,
      score: _score,
      maxScore: 60,
      onRestart: _restart,
      child: ListView(padding: const EdgeInsets.all(16), children: [
        Text('واژه «${_words[_round]}» را در جدول پیدا کن',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        const Text('از حرف اول، به راست‌به‌چپ یا از بالا‌به‌پایین انتخاب کن.',
            textAlign: TextAlign.center),
        const SizedBox(height: 18),
        Center(
            child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 320),
                child: Directionality(
                    textDirection: TextDirection.ltr,
                    child: GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 5,
                                crossAxisSpacing: 5,
                                mainAxisSpacing: 5),
                        itemCount: 25,
                        itemBuilder: (context, i) => OutlinedButton(
                            onPressed: () => _tap(i),
                            style: OutlinedButton.styleFrom(
                                padding: EdgeInsets.zero,
                                backgroundColor: _selected.contains(i)
                                    ? Theme.of(context)
                                        .colorScheme
                                        .primaryContainer
                                    : null),
                            child: Text(_cells[i],
                                style: const TextStyle(
                                    fontSize: 24,
                                    fontWeight: FontWeight.bold))))))),
      ]));
}
