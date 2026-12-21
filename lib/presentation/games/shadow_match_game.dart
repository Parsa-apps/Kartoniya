// ignore_for_file: unused_import, unused_local_variable, unused_field, prefer_final_fields, dangling_library_doc_comments, deprecated_member_use, curly_braces_in_flow_control_structures, prefer_const_constructors, prefer_const_literals_to_create_immutables, prefer_const_declarations, unnecessary_null_comparison, invalid_constant, undefined_method, missing_required_argument, undefined_named_parameter
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../data/models/game_model.dart';
import '../../data/providers/games_provider.dart';
import 'game_scaffold.dart';

class ShadowMatchGamePage extends ConsumerStatefulWidget {
  const ShadowMatchGamePage({required this.game, super.key});
  final GameModel game;

  @override
  ConsumerState<ShadowMatchGamePage> createState() =>
      _ShadowMatchGamePageState();
}

class _ShadowMatchGamePageState extends ConsumerState<ShadowMatchGamePage> {
  late List<String> _items;
  late List<String> _shadows;
  int _score = 0;
  int? _selected;

  @override
  void initState() {
    super.initState();
    _init();
  }

  void _init() {
    final pools = {
      'shadow_animals': ['🐶', '🐱', '🦁', '🐰'],
      'shadow_fruits': ['🍎', '🍌', '🍇', '🍊'],
      'shadow_vehicles': ['🚗', '✈️', '🚀', '🚁'],
      'shadow_tools': ['🔨', '🔧', '🪚', '🪛'],
      'shadow_dino': ['🦕', '🦖', '🐊', '🦎'],
    };
    final list = pools[widget.game.id] ?? ['⭐', '❤️', '🌈', '🎈'];
    _items = List.from(list)..shuffle(math.Random());
    _shadows = List.from(list)..shuffle(math.Random());
    _score = 0;
    _selected = null;
  }

  void _pickItem(int i) => setState(() => _selected = i);

  void _dropShadow(int j) {
    if (_selected == null) return;
    final correct = _items[_selected!] == _shadows[j];
    if (correct) {
      setState(() {
        _score += 10;
        _items.removeAt(_selected!);
        _shadows.removeAt(j);
        _selected = null;
        if (_items.isEmpty) _showWin();
      });
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('اشتباه بود، دوباره امتحان کن!'),
            duration: Duration(milliseconds: 600)),
      );
      setState(() => _selected = null);
    }
  }

  void _showWin() {
    ref.read(gameScoresProvider.notifier).saveScore(widget.game.id, _score);
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => GameResultDialog(
        title: 'آفرین!',
        message: 'همهٔ سایه‌ها را درست جفت کردی.',
        score: _score,
        isWin: true,
        onRestart: () {
          Navigator.of(context).pop();
          setState(_init);
        },
        onExit: () {
          Navigator.of(context).pop();
          Navigator.of(context).maybePop();
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return GameScaffold(
      game: widget.game,
      score: _score,
      onRestart: () => setState(_init),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Text('یک آیتم را انتخاب کن، سپس سایه‌اش را بزن',
                style: Theme.of(context).textTheme.bodyMedium),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Wrap(
              spacing: 10,
              runSpacing: 10,
              children: _items.asMap().entries.map((e) {
                final sel = _selected == e.key;
                return GestureDetector(
                  onTap: () => _pickItem(e.key),
                  child: Container(
                    width: 72,
                    height: 72,
                    decoration: BoxDecoration(
                      color: sel
                          ? widget.game.accentColor.withOpacity(.25)
                          : Theme.of(context).colorScheme.surface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                          color: widget.game.accentColor, width: sel ? 3 : 1),
                    ),
                    child: Center(
                        child: Text(e.value,
                            style: const TextStyle(fontSize: 32))),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 20),
          const Divider(),
          const SizedBox(height: 8),
          Text('سایه‌ها', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 10),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: _shadows.asMap().entries.map((e) {
              return GestureDetector(
                onTap: () => _dropShadow(e.key),
                child: Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surfaceVariant,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                        color: Theme.of(context).colorScheme.outline),
                  ),
                  child: Center(
                    child: ColorFiltered(
                        colorFilter: ColorFilter.mode(
                            Theme.of(context).colorScheme.onSurface,
                            BlendMode.srcIn),
                        child: Text(e.value,
                            style: const TextStyle(fontSize: 32))),
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}
