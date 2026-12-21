import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/game_model.dart';
import '../../data/providers/games_provider.dart';
import 'game_scaffold.dart';

// Pixel-art templates are local and original. Zero marks background, while
// 1–6 are paintable cells (the numbered game checks the selected paint).
const _templates = <String, List<String>>{
  'coloring_animals': [
    '1000001',
    '1100011',
    '1111111',
    '1711171',
    '1111111',
    '1133311',
    '0111110',
  ],
  'coloring_fruits': [
    '0003000',
    '0033300',
    '0111110',
    '1111111',
    '1111111',
    '0111110',
    '0011100',
  ],
  'coloring_vehicles': [
    '0000000',
    '0044400',
    '0444440',
    '1111111',
    '1111111',
    '0700070',
    '0000000',
  ],
  'coloring_princess': [
    '0020200',
    '0222220',
    '0011100',
    '0055500',
    '0555550',
    '5555555',
    '5555555',
  ],
  'coloring_numbers': [
    '0002000',
    '0022200',
    '0224220',
    '2224222',
    '0222220',
    '0600060',
    '6000006',
  ],
};

class ColoringGamePage extends ConsumerStatefulWidget {
  const ColoringGamePage({required this.game, super.key});
  final GameModel game;
  @override
  ConsumerState<ColoringGamePage> createState() => _ColoringGameState();
}

class _ColoringGameState extends ConsumerState<ColoringGamePage> {
  static const _palette = [
    Colors.red,
    Colors.amber,
    Colors.green,
    Colors.blue,
    Colors.purple,
    Colors.orange,
    Colors.brown
  ];
  late List<int> _template;
  final Map<int, int> _paint = {};
  int _selected = 1;
  bool _done = false;
  bool get _numbered => widget.game.mechanics == 'color_by_number';
  int get _total => _template.where((e) => e > 0).length;
  @override
  void initState() {
    super.initState();
    _init();
  }

  void _init() {
    final rows = _templates[widget.game.id] ?? _templates['coloring_animals']!;
    _template = rows.join().split('').map(int.parse).toList();
    _paint.clear();
    _selected = 1;
    _done = false;
  }

  void _fill(int index) {
    if (_done || _template[index] == 0) return;
    if (_numbered && _selected != _template[index]) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(
            content: Text('شمارهٔ رنگ و خانه باید یکسان باشد.'),
            duration: Duration(milliseconds: 650)));
      return;
    }
    setState(() {
      _paint[index] = _selected;
      _done = _paint.length == _total;
    });
    if (_done) {
      ref.read(gameScoresProvider.notifier).saveScore(widget.game.id, 50);
      showDialog<void>(
          context: context,
          barrierDismissible: false,
          builder: (dialog) => GameResultDialog(
              title: 'آفرین هنرمند!',
              message: 'نقاشی‌ات تکمیل شد.',
              score: 50,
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

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return GameScaffold(
        game: widget.game,
        score: (50 * _paint.length / _total).round(),
        maxScore: 50,
        onRestart: () => setState(_init),
        child: ListView(padding: const EdgeInsets.all(12), children: [
          Text(
              _numbered
                  ? 'رنگ هر خانه را با شماره‌اش هماهنگ کن'
                  : 'تصویر را با رنگ‌های دلخواهت کامل کن',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 12),
          Center(
              child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 86),
                  child: GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 7),
                      itemCount: _template.length,
                      itemBuilder: (context, i) => ColoredBox(
                          color: _template[i] == 0
                              ? Colors.transparent
                              : _palette[_template[i] - 1])))),
          const SizedBox(height: 12),
          Center(
              child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 310),
                  child: GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 7,
                              crossAxisSpacing: 2,
                              mainAxisSpacing: 2),
                      itemCount: _template.length,
                      itemBuilder: (context, i) {
                        final active = _template[i] > 0;
                        final value = _paint[i];
                        return InkWell(
                            key: ValueKey('paint-$i'),
                            onTap: active ? () => _fill(i) : null,
                            child: Container(
                                decoration: BoxDecoration(
                                    color: !active
                                        ? Colors.transparent
                                        : value != null
                                            ? _palette[value - 1]
                                            : colors.surfaceVariant,
                                    border: active
                                        ? Border.all(
                                            color:
                                                colors.outline.withOpacity(.5))
                                        : null,
                                    borderRadius: BorderRadius.circular(4)),
                                child: _numbered && active && value == null
                                    ? Center(
                                        child: Text('${_template[i]}',
                                            style: TextStyle(
                                                color: colors.onSurface,
                                                fontWeight: FontWeight.bold)))
                                    : null));
                      }))),
          const SizedBox(height: 12),
          Wrap(
              alignment: WrapAlignment.center,
              spacing: 7,
              runSpacing: 7,
              children: [
                for (var i = 0; i < _palette.length; i++)
                  InkWell(
                      onTap: () => setState(() => _selected = i + 1),
                      child: Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: _palette[i],
                              border: Border.all(
                                  color: _selected == i + 1
                                      ? colors.onSurface
                                      : colors.outline,
                                  width: _selected == i + 1 ? 3 : 1)),
                          child: Center(
                              child: Text(
                                  _numbered
                                      ? '${i + 1}'
                                      : _selected == i + 1
                                          ? '✓'
                                          : '',
                                  style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color:
                                          ThemeData.estimateBrightnessForColor(
                                                      _palette[i]) ==
                                                  Brightness.light
                                              ? Colors.black
                                              : Colors.white))))),
              ]),
          const SizedBox(height: 10),
          Text('${_paint.length} از $_total خانه', textAlign: TextAlign.center),
        ]));
  }
}
