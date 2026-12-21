import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kartoniya/core/theme/app_theme.dart';
import 'package:kartoniya/data/models/game_model.dart';
import 'package:kartoniya/data/providers/cartoons_provider.dart';
import 'package:kartoniya/data/providers/games_provider.dart';
import 'package:kartoniya/data/repositories/local_game_repository.dart';
import 'package:kartoniya/presentation/games/difference_game.dart';
import 'package:kartoniya/presentation/games/game_router.dart';
import 'package:kartoniya/presentation/games/game_scaffold.dart';
import 'package:kartoniya/presentation/games/learning_challenge_game.dart';
import 'package:kartoniya/presentation/games/maze_game.dart';
import 'package:kartoniya/presentation/games/picture_puzzle_game.dart';
import 'package:kartoniya/presentation/games/recall_game.dart';
import 'package:kartoniya/presentation/games/word_search_game.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  Future<SharedPreferences> prefs() async {
    SharedPreferences.setMockInitialValues({});
    return SharedPreferences.getInstance();
  }

  Widget host(SharedPreferences storage, Widget child, {bool dark = true}) =>
      ProviderScope(
          overrides: [sharedPreferencesProvider.overrideWithValue(storage)],
          child: MaterialApp(
              locale: const Locale('fa', 'IR'),
              supportedLocales: const [Locale('fa', 'IR'), Locale('en')],
              localizationsDelegates: GlobalMaterialLocalizations.delegates,
              theme: AppTheme.lightTheme,
              darkTheme: AppTheme.darkTheme,
              themeMode: dark ? ThemeMode.dark : ThemeMode.light,
              builder: (context, body) => MediaQuery(
                  data: MediaQuery.of(context)
                      .copyWith(textScaler: const TextScaler.linear(1.15)),
                  child: body!),
              home: child));

  test('all generated educational rounds have one valid answer and choices',
      () async {
    final games = await LocalGameRepository().fetchGames();
    for (final game
        in games.where((g) => learningMechanics.contains(g.mechanics))) {
      for (var i = 0; i < 15; i++) {
        final q = makeLearningChallenge(game, Random(i), i);
        expect(q.prompt, isNotEmpty, reason: game.id);
        expect(q.options.where((o) => o == q.answer).length, 1,
            reason: game.id);
        expect(q.options.toSet().length, q.options.length, reason: game.id);
        expect(q.options.length, greaterThanOrEqualTo(2), reason: game.id);
        expect(q.prompt, isNotEmpty);
      }
    }
  });
  test('difference and hidden object boards have exactly five real clues',
      () async {
    final games = await LocalGameRepository().fetchGames();
    for (final game in games.where(
        (g) => ['spot_difference', 'hidden_objects'].contains(g.mechanics))) {
      final scene = makeSceneChallenge(game, Random(13));
      expect(scene.scene.length, 16);
      expect(scene.solutions.length, 5);
      if (game.mechanics == 'hidden_objects') {
        expect(scene.targets.length, 5);
        for (var i = 0; i < 16; i++) {
          expect(scene.targets.contains(scene.scene[i]),
              scene.solutions.contains(i));
        }
      } else {
        expect(scene.reference.length, 16);
        for (var i = 0; i < 16; i++) {
          expect(scene.scene[i] != scene.reference[i],
              scene.solutions.contains(i));
        }
      }
    }
  });
  test('every generated maze goal and floor tile is reachable', () {
    for (final size in [3, 5]) {
      for (var seed = 0; seed < 50; seed++) {
        final grid = generateMaze(size, Random(seed));
        final seen = <int>{0}, pending = <int>[0];
        while (pending.isNotEmpty) {
          final pos = pending.removeLast(), r = pos ~/ size, c = pos % size;
          for (final d in [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
            final nr = r + d.$1, nc = c + d.$2;
            if (nr >= 0 &&
                nc >= 0 &&
                nr < size &&
                nc < size &&
                grid[nr][nc] != 1 &&
                seen.add(nr * size + nc)) {
              pending.add(nr * size + nc);
            }
          }
        }
        expect(seen.contains(size * size - 1), isTrue);
        expect(seen.length, grid.expand((r) => r).where((x) => x != 1).length);
      }
    }
  });

  testWidgets(
      '100 actual game entry points open and dispose without exceptions',
      (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final games = await LocalGameRepository().fetchGames();
    final storage = await prefs();
    final failures = <String>[];
    for (final game in games) {
      await tester.pumpWidget(host(storage, buildGameForMechanics(game)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 90));
      if (find.byType(GameScaffold).evaluate().length != 1) {
        failures.add('missing scaffold ${game.id}');
      }
      final firstError = tester.takeException();
      if (firstError != null) {
        failures.add('first frame ${game.id}: $firstError');
      }
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      final disposeError = tester.takeException();
      if (disposeError != null) {
        failures.add('dispose ${game.id}: $disposeError');
      }
    }
    expect(failures, isEmpty);
  });
  testWidgets('different mechanics no longer open generic unrelated engines',
      (tester) async {
    final games = await LocalGameRepository().fetchGames();
    GameModel byId(String id) => games.firstWhere((g) => g.id == id);
    expect(buildGameForMechanics(byId('numbers_add_simple')),
        isA<LearningChallengeGamePage>());
    expect(
        buildGameForMechanics(byId('memory_pattern')), isA<RecallGamePage>());
    expect(buildGameForMechanics(byId('puzzle_jigsaw_3')),
        isA<PicturePuzzleGamePage>());
    expect(buildGameForMechanics(byId('puzzle_word_search')),
        isA<WordSearchGamePage>());
    tester.view.physicalSize = const Size(500, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final storage = await prefs();
    await tester.pumpWidget(
        host(storage, buildGameForMechanics(byId('puzzle_jigsaw_2'))));
    await tester.pump();
    for (var i = 0; i < 4; i++) {
      final piece = find.byKey(ValueKey('piece-$i')),
          slot = find.byKey(ValueKey('slot-$i'));
      await tester.tap(piece);
      await tester.pumpAndSettle();
      await tester.tap(slot);
      await tester.pump();
    }
    await tester.pumpAndSettle();
    expect(find.text('تصویر کامل شد!'), findsOneWidget);
    final context = tester.element(find.byType(GameScaffold));
    final container = ProviderScope.containerOf(context);
    expect(container.read(gameScoresProvider)['puzzle_jigsaw_2'], 40);
    expect(tester.takeException(), isNull);
  });
}
