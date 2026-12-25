import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/fa_digits.dart';
import '../../data/models/game_model.dart';
import '../../data/providers/games_provider.dart';
import 'game_scaffold.dart';

/// A fully playable round for the distinct educational mechanics. The model
/// keeps answer and options together so UI, feedback and scoring cannot diverge.
class LearningChallenge {
  const LearningChallenge(this.prompt, this.visual, this.answer, this.options);
  final String prompt;
  final String visual;
  final String answer;
  final List<String> options;
}

const learningMechanics = {
  'counting',
  'addition',
  'subtraction',
  'compare',
  'even_odd',
  'number_hunt',
  'letter_pick',
  'letter_hunt',
  'rhyme_match',
  'find_one',
  'color_match',
  'color_tap',
  'shape_match',
  'shape_sort',
  'mirror_match',
  'sorting',
  'sound_guess',
  'sound_match',
  'logic_grid',
};

LearningChallenge makeLearningChallenge(
    GameModel game, Random random, int round) {
  String fa(int n) => toFaDigits('$n');
  LearningChallenge choose(
      String prompt, String visual, String answer, List<String> choices) {
    final options = {...choices, answer}.toList()..shuffle(random);
    return LearningChallenge(prompt, visual, answer, options);
  }

  LearningChallenge number(String prompt, String visual, int answer,
      [int max = 20]) {
    final choices = {answer};
    while (choices.length < 4) {
      choices.add((answer + random.nextInt(7) - 3).clamp(0, max).toInt());
    }
    return choose(prompt, visual, fa(answer), choices.map(fa).toList());
  }

  switch (game.mechanics) {
    case 'counting':
      final n = 1 + random.nextInt(game.id == 'toddler_counting_5' ? 5 : 10);
      return number('چندتا می‌بینی؟', List.filled(n, '⭐').join(' '), n,
          game.id == 'toddler_counting_5' ? 5 : 10);
    case 'addition':
      final a = 1 + random.nextInt(5), b = 1 + random.nextInt(5);
      return number(
          'با هم چندتا می‌شوند؟',
          '${List.filled(a, '🍎').join()}  +  ${List.filled(b, '🍏').join()}\n${fa(a)} + ${fa(b)} = ؟',
          a + b);
    case 'subtraction':
      final a = 3 + random.nextInt(7), b = 1 + random.nextInt(a - 1);
      return number('چندتا باقی می‌ماند؟', '${fa(a)} − ${fa(b)} = ؟', a - b);
    case 'compare':
      final choices = List.generate(10, (i) => i + 1)..shuffle(random);
      return choose('عدد بزرگ‌تر را انتخاب کن', '🔢',
          fa(choices.take(4).reduce(max)), choices.take(4).map(fa).toList());
    case 'even_odd':
      final n = 1 + random.nextInt(20);
      return choose('این عدد زوج است یا فرد؟', fa(n), n.isEven ? 'زوج' : 'فرد',
          ['زوج', 'فرد']);
    case 'number_hunt':
      final n = round == 0 ? 7 : 1 + random.nextInt(10);
      return number('عدد ${fa(n)} را پیدا کن', '🔍', n, 10);
    case 'letter_pick':
      const items = [
        ('🍎 سیب', 'س'),
        ('🍌 موز', 'م'),
        ('🐟 ماهی', 'م'),
        ('🐶 سگ', 'س'),
        ('🌙 ماه', 'م'),
        ('🏠 خانه', 'خ')
      ];
      final item = items[round % items.length];
      return choose('این واژه با چه حرفی شروع می‌شود؟', item.$1, item.$2,
          ['س', 'م', 'خ', 'ب']);
    case 'letter_hunt':
      const alphabet = ['ب', 'پ', 'ت', 'ث', 'ن', 'ی', 'س', 'ش'];
      final target = alphabet[round % alphabet.length];
      final others = alphabet.where((c) => c != target).toList()
        ..shuffle(random);
      return choose(
          'حرف «$target» را پیدا کن', '🔍', target, others.take(3).toList());
    case 'rhyme_match':
      const rounds = [
        ('ماه', 'راه', ['نان', 'دل', 'آب']),
        ('باران', 'یاران', ['برف', 'روز', 'باد']),
        ('کتاب', 'آفتاب', ['قلم', 'خانه', 'گل']),
        ('نور', 'دور', ['شب', 'ماه', 'ابر']),
        ('زنگ', 'رنگ', ['ساعت', 'مداد', 'کیف']),
        ('شیر', 'تیر', ['گربه', 'موز', 'سیب']),
      ];
      final q = rounds[round % rounds.length];
      return choose('کدام واژه هم‌قافیه است؟', q.$1, q.$2, q.$3);
    case 'find_one':
      return choose('ستاره را پیدا کن', '⭐', '⭐', ['🌙', '🔺', '🍎', '🔷']);
    case 'color_match':
    case 'color_tap':
      const colors = [
        ('🔵', 'آبی'),
        ('🔴', 'قرمز'),
        ('🟢', 'سبز'),
        ('🟡', 'زرد')
      ];
      final c = colors[round % colors.length];
      return choose(
          game.mechanics == 'color_match'
              ? 'رنگ یکسان را انتخاب کن'
              : 'دکمهٔ ${c.$2} را بزن',
          c.$1,
          c.$1,
          colors.map((e) => e.$1).toList());
    case 'shape_match':
    case 'shape_sort':
      const shapes = [
        ('⭕', 'دایره'),
        ('🟥', 'مربع'),
        ('🔺', 'مثلث'),
        ('⭐', 'ستاره')
      ];
      final s = shapes[round % shapes.length];
      return choose(
          'کدام شکل ${s.$2} است؟',
          game.mechanics == 'shape_match' ? s.$1 : '🔷',
          s.$1,
          shapes.map((e) => e.$1).toList());
    case 'mirror_match':
      const directions = [
        ('⬅️', '➡️'),
        ('↖️', '↗️'),
        ('↙️', '↘️'),
        ('➡️', '⬅️')
      ];
      final d = directions[round % directions.length];
      return choose('تصویر آینه‌ای (چپ و راست جابه‌جا) را پیدا کن', d.$1, d.$2,
          [d.$1, '⬆️', '⬇️']);
    case 'sound_guess':
    case 'sound_match':
      const animals = [
        ('میو میو', '🐱 گربه'),
        ('واق واق', '🐶 سگ'),
        ('بع بع', '🐑 گوسفند'),
        ('ما ما', '🐮 گاو'),
        ('جیک جیک', '🐤 جوجه'),
        ('قوقولی قوقو', '🐓 خروس')
      ];
      final a = animals[round % animals.length];
      final others = animals.where((x) => x != a).toList()..shuffle(random);
      return choose('این آوا برای کدام حیوان است؟', a.$1, a.$2,
          others.take(3).map((x) => x.$2).toList());
    case 'sorting':
      if (game.id == 'sorting_wild_pet') {
        const animals = [
          ('🦁 شیر', 'وحشی'),
          ('🐱 گربه', 'خانگی'),
          ('🐘 فیل', 'وحشی'),
          ('🐶 سگ', 'خانگی'),
          ('🐯 ببر', 'وحشی'),
          ('🐇 خرگوش خانگی', 'خانگی')
        ];
        final a = animals[round % animals.length];
        return choose('حیوان را دسته‌بندی کن', a.$1, a.$2, ['وحشی', 'خانگی']);
      }
      if (game.id == 'sorting_seasons') {
        const clothing = [
          ('🧣 شال گردن', 'زمستان'),
          ('🩳 شلوارک', 'تابستان'),
          ('🧤 دستکش گرم', 'زمستان'),
          ('🩴 صندل', 'تابستان'),
          ('🧥 پالتو', 'زمستان'),
          ('👕 تی‌شرت نخی', 'تابستان')
        ];
        final a = clothing[round % clothing.length];
        return choose('این لباس بیشتر مناسب کدام فصل است؟', a.$1, a.$2,
            ['تابستان', 'زمستان']);
      }
      const letters = [
        ('آ', 'صدادار'),
        ('ب', 'بی‌صدا'),
        ('او', 'صدادار'),
        ('م', 'بی‌صدا'),
        ('ای', 'صدادار'),
        ('س', 'بی‌صدا')
      ];
      final l = letters[round % letters.length];
      return choose(
          'صدای حرف را دسته‌بندی کن', l.$1, l.$2, ['صدادار', 'بی‌صدا']);
    case 'logic_grid':
      const grids = [
        ('🔴 🔵\n🔵  ؟', '🔴'),
        ('⭐ 🌙\n🌙  ؟', '⭐'),
        ('🐶 🐱\n🐱  ؟', '🐶'),
        ('🔺 🟩\n🟩  ؟', '🔺')
      ];
      final g = grids[round % grids.length];
      return choose(
          'هر سطر و ستون یک بار از هر شکل دارد؛ خانهٔ خالی چیست؟',
          g.$1,
          g.$2,
          ['🔵', '🌙', '🐱', '🟩'].where((e) => e != g.$2).take(3).toList());
    default:
      throw ArgumentError('Unsupported learning mechanic: ${game.mechanics}');
  }
}

class LearningChallengeGamePage extends ConsumerStatefulWidget {
  const LearningChallengeGamePage({required this.game, super.key});
  final GameModel game;
  @override
  ConsumerState<LearningChallengeGamePage> createState() =>
      _LearningChallengeState();
}

class _LearningChallengeState extends ConsumerState<LearningChallengeGamePage> {
  final _random = Random();
  static const _rounds = 6;
  int _round = 0, _score = 0;
  bool _ended = false;
  late LearningChallenge _challenge;

  @override
  void initState() {
    super.initState();
    _challenge = makeLearningChallenge(widget.game, _random, _round);
  }

  void _restart() {
    setState(() {
      _round = 0;
      _score = 0;
      _ended = false;
      _challenge = makeLearningChallenge(widget.game, _random, _round);
    });
  }

  void _answer(String answer) {
    if (_ended) return;
    final previous = _challenge;
    final correct = answer == previous.answer;
    setState(() {
      if (correct) _score += 10;
      if (_round == _rounds - 1) {
        _ended = true;
      } else {
        _round++;
        _challenge = makeLearningChallenge(widget.game, _random, _round);
      }
    });
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
          content: Text(correct ? 'آفرین!' : 'جواب درست: ${previous.answer}'),
          duration: const Duration(milliseconds: 900)));
    if (!_ended) return;
    ref.read(gameScoresProvider.notifier).saveScore(widget.game.id, _score);
    showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (dialog) => GameResultDialog(
              title: _score >= 40 ? 'آفرین!' : 'پایان تمرین',
              message:
                  'از شش مرحله، ${toFaDigits('${_score ~/ 10}')} پاسخ درست دادی.',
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
  }

  @override
  Widget build(BuildContext context) {
    final fill = AppColors.fillAndText(widget.game.accentColor);
    return GameScaffold(
        game: widget.game,
        score: _score,
        maxScore: _rounds * 10,
        onRestart: _restart,
        child: ListView(padding: const EdgeInsets.all(16), children: [
          Text(
              'مرحله ${toFaDigits('${_round + 1}')} از ${toFaDigits('$_rounds')}',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.labelLarge),
          const SizedBox(height: 10),
          Text(_challenge.prompt,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 16),
          Card(
              child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Text(_challenge.visual,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.headlineMedium))),
          const SizedBox(height: 20),
          ..._challenge.options.map((option) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: FilledButton(
                  onPressed: _ended ? null : () => _answer(option),
                  style: FilledButton.styleFrom(
                      backgroundColor: fill.fill,
                      foregroundColor: fill.foreground,
                      minimumSize: const Size.fromHeight(56)),
                  child: Text(option,
                      style: const TextStyle(
                          fontSize: 24, fontWeight: FontWeight.w700))))),
        ]));
  }
}
