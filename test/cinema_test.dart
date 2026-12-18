import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kartoniya/data/providers/cartoons_provider.dart';
import 'package:kartoniya/data/repositories/local_cartoon_repository.dart';
import 'package:kartoniya/domain/cinema.dart';
import 'package:kartoniya/presentation/pages/cinema_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('programs respect the budget and contain distinct verified titles',
      () async {
    final shows = await LocalCartoonRepository().fetchCartoons();
    for (final minutes in [5, 10, 15, 30]) {
      for (var round = 0; round < 20; round++) {
        final list = makeProgram(shows, minutes, round);
        expect(list, isNotEmpty);
        expect(list.length, lessThanOrEqualTo(3));
        expect(runningTime(list), lessThanOrEqualTo(minutes * 60));
        expect(list.map((p) => p.show.id).toSet().length, list.length);
        for (final item in list) {
          expect(
              item.show.verification.isPlayable &&
                  item.episode.verification.isPlayable &&
                  item.episode.hasValidAparatHash &&
                  item.episode.isActive &&
                  item.show.isActive,
              isTrue);
        }
      }
    }
  });
  test('rotation, completed history and favorites change the program',
      () async {
    final shows = await LocalCartoonRepository().fetchCartoons();
    final first = makeProgram(shows, 10, 0).first;
    expect(makeProgram(shows, 10, 1).first.episode.id, isNot(first.episode.id));
    expect(
        makeProgram(shows, 10, 0, history: {first.episode.id: 1})
            .first
            .episode
            .id,
        isNot(first.episode.id));
    expect(makeProgram(shows, 10, 0, only: {}), isEmpty);
    expect(makeProgram(shows, 10, 0, only: {first.show.id}).single.show.id,
        first.show.id);
    expect(makeProgram(shows, 0, 0), isEmpty);
  });
  testWidgets(
      'small phone: choose time, filter and recover from empty favorites',
      (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(ProviderScope(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
        child: const MaterialApp(
            home: Directionality(
                textDirection: TextDirection.rtl, child: CinemaPage()))));
    await tester.pumpAndSettle();
    await tester.tap(find.text('۵ دقیقه'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('فقط از دلخواه‌هام'));
    await tester.pumpAndSettle();
    final reset = find.text('پیشنهاد از همهٔ کارتون‌ها');
    await tester.ensureVisible(reset);
    await tester.pumpAndSettle();
    await tester.tap(reset);
    await tester.pumpAndSettle();
    expect(reset, findsNothing);
    final play =
        find.widgetWithIcon(InkWell, Icons.play_circle_fill_rounded).first;
    await tester.scrollUntilVisible(play, 120,
        scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    expect(navigator.canPop(), isFalse);
    await tester.tap(play);
    // Inspect the route push before building the native video platform view.
    expect(navigator.canPop(), isTrue);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
