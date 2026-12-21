import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../data/models/game_model.dart';
import '../../data/providers/games_provider.dart';
import 'game_scaffold.dart';

enum _Phase { waiting, active, feedback, ended }

/// Reaction games share a safe timer lifecycle, but have different targets:
/// traffic lights, falling stars, a mole grid, balloons, a five-second visual
/// choice, and lanes with obstacles. Restart always cancels the previous turn.
class ReactionGamePage extends ConsumerStatefulWidget {
  const ReactionGamePage({required this.game, super.key});
  final GameModel game;
  @override
  ConsumerState<ReactionGamePage> createState() => _ReactionGamePageState();
}

class _ReactionGamePageState extends ConsumerState<ReactionGamePage> {
  final _random = Random();
  static const _maxRounds = 8;
  Timer? _timer;
  int _score = 0, _round = 0, _ticks = 0, _maxTicks = 1, _target = 0;
  _Phase _phase = _Phase.waiting;
  String _feedback = '';
  bool get _signal => ['tap_green', 'traffic'].contains(widget.game.mechanics);
  bool get _toddlerBalloon => widget.game.id == 'toddler_pop_balloon2';
  bool get _fall => widget.game.mechanics == 'catch_fall';
  bool get _avoid => widget.game.mechanics == 'avoid';
  bool get _quick => widget.game.mechanics == 'quick_tap';
  bool get _mole => widget.game.mechanics == 'whack';
  bool get _balloon => widget.game.mechanics == 'balloon_pop';
  @override
  void initState() {
    super.initState();
    _prepare();
  }

  void _prepare() {
    _timer?.cancel();
    if (_round >= _maxRounds) {
      _finish();
      return;
    }
    _round++;
    _feedback = '';
    _target = _random.nextInt(_avoid || _fall ? 3 : 9);
    _phase = _signal ? _Phase.waiting : _Phase.active;
    if (_signal) {
      _timer = Timer(Duration(milliseconds: 550 + _random.nextInt(1750)), () {
        if (!mounted) return;
        setState(() {
          _phase = _Phase.active;
          _startClock(15);
        });
      });
    } else {
      _startClock(_quick
          ? 50
          : _toddlerBalloon
              ? 55
              : _avoid
                  ? 30
                  : 24);
    }
  }

  void _startClock(int ticks) {
    _timer?.cancel();
    _ticks = ticks;
    _maxTicks = ticks;
    _timer = Timer.periodic(const Duration(milliseconds: 100), (timer) {
      if (!mounted || _phase != _Phase.active) {
        timer.cancel();
        return;
      }
      if (_ticks <= 1) {
        _resolve(false, 'زمان تمام شد');
      } else {
        setState(() => _ticks--);
      }
    });
  }

  void _tap(int i) {
    if (_phase == _Phase.waiting) {
      setState(() {
        _feedback = 'صبر کن سبز شود!';
      });
      return;
    }
    if (_phase != _Phase.active) return;
    final correct = _signal || _fall || _toddlerBalloon || i == _target;
    _resolve(
        correct,
        correct
            ? 'آفرین!'
            : _avoid
                ? 'به مانع خوردی!'
                : 'هدف دیگری بود');
  }

  void _resolve(bool correct, String message) {
    if (_phase != _Phase.active) return;
    _timer?.cancel();
    setState(() {
      _phase = _Phase.feedback;
      _feedback = message;
      if (correct) _score += 10;
    });
    _timer = Timer(const Duration(milliseconds: 650), () {
      if (mounted) setState(_prepare);
    });
  }

  void _finish() {
    _phase = _Phase.ended;
    ref.read(gameScoresProvider.notifier).saveScore(widget.game.id, _score);
    showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (dialog) => GameResultDialog(
            title: _score >= 50 ? 'واکنش عالی!' : 'پایان تمرین',
            message: 'امتیاز واکنش شما $_score از ۸۰',
            score: _score,
            isWin: _score >= 40,
            onRestart: () {
              Navigator.of(dialog).pop();
              _restart();
            },
            onExit: () {
              Navigator.of(dialog).pop();
              Navigator.of(context).maybePop();
            }));
  }

  void _restart() => setState(() {
        _timer?.cancel();
        _round = 0;
        _score = 0;
        _prepare();
      });
  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  String get _instruction => _signal
      ? 'وقتی چراغ سبز شد، بزن'
      : _fall
          ? 'ستارهٔ در حال سقوط را بگیر'
          : _avoid
              ? 'مسیر بدون سنگ را انتخاب کن'
              : _mole
                  ? 'روی موش بزن'
                  : _balloon
                      ? (_toddlerBalloon
                          ? 'یک بادکنک را بترکان'
                          : 'بادکنک قرمز را بترکان')
                      : 'در پنج ثانیه ستاره را پیدا کن';
  String _glyph(int i) {
    if (_avoid) return i == _target ? '🌟' : '🪨';
    if (_mole) return i == _target ? '🐭' : '🕳️';
    if (_balloon) {
      return _toddlerBalloon || i == _target
          ? '🎈'
          : ['🔵', '🟡', '🟢', '🟣'][i % 4];
    }
    return i == _target ? '⭐' : ['🌙', '🔷', '🔺', '🍎'][i % 4];
  }

  @override
  Widget build(BuildContext context) {
    final active = _phase == _Phase.active;
    final fill = AppColors.fillAndText(active ? Colors.green : Colors.red);
    return GameScaffold(
        game: widget.game,
        score: _score,
        maxScore: 80,
        onRestart: _restart,
        child: ListView(padding: const EdgeInsets.all(16), children: [
          Text('مرحله $_round از $_maxRounds', textAlign: TextAlign.center),
          Text(_instruction,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 12),
          if (active) LinearProgressIndicator(value: _ticks / _maxTicks),
          const SizedBox(height: 12),
          if (_signal)
            Center(
                child: FilledButton(
                    onPressed: () => _tap(0),
                    style: FilledButton.styleFrom(
                        backgroundColor: fill.fill,
                        foregroundColor: fill.foreground,
                        minimumSize: const Size(150, 150),
                        shape: const CircleBorder()),
                    child: Text(active ? 'بزن!' : 'صبر کن',
                        style: const TextStyle(
                            fontSize: 28, fontWeight: FontWeight.bold))))
          else if (_fall)
            Card(
                child: SizedBox(
                    height: 245,
                    child: Align(
                        alignment: Alignment((_target - 1) * .8,
                            active ? 1 - 2 * _ticks / _maxTicks : 0),
                        child: IconButton(
                            iconSize: 55,
                            onPressed: active ? () => _tap(0) : null,
                            icon: const Text('⭐',
                                style: TextStyle(fontSize: 42))))))
          else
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
                        itemCount: _avoid ? 3 : 9,
                        itemBuilder: (context, i) => OutlinedButton(
                            key: ValueKey('reaction-$i'),
                            onPressed: active ? () => _tap(i) : null,
                            style: OutlinedButton.styleFrom(
                                padding: EdgeInsets.zero),
                            child: Text(active ? _glyph(i) : '·',
                                style: const TextStyle(fontSize: 33)))))),
          const SizedBox(height: 16),
          Text(_feedback,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium),
        ]));
  }
}
