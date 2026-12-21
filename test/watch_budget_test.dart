import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kartoniya/core/services/app_preferences.dart';
import 'package:kartoniya/data/providers/cartoons_provider.dart';
import 'package:kartoniya/presentation/widgets/watch_budget_gate.dart';
import 'package:kartoniya/presentation/pages/settings_page.dart';
import 'package:kartoniya/presentation/pages/player_page.dart';
import 'package:kartoniya/data/repositories/local_cartoon_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('watch limit persists, is validated and usage is date-specific',
      () async {
    SharedPreferences.setMockInitialValues({});
    final storage = await SharedPreferences.getInstance();
    final prefs = AppPreferences(storage);
    expect(prefs.dailyWatchLimitMinutes, 0);
    await prefs.saveDailyWatchLimitMinutes(30);
    expect(AppPreferences(storage).dailyWatchLimitMinutes, 30);
    expect(() => prefs.saveDailyWatchLimitMinutes(7), throwsArgumentError);
    const day = '2026-12-21';
    await prefs.addWatchSeconds(day, 18);
    await prefs.addWatchSeconds(day, 22);
    expect(prefs.watchSecondsForDay(day), 40);
    expect(prefs.watchSecondsForDay('2026-12-22'), 0);
    await prefs.addWatchSeconds('2026-12-22', 4);
    expect(prefs.watchSecondsForDay(day), 0);
    expect(prefs.watchSecondsForDay('2026-12-22'), 4);
  });

  test('corrupt usage and unsupported settings get safe defaults', () async {
    SharedPreferences.setMockInitialValues({
      'daily_watch_time': '2026-12-21:-200',
      'daily_watch_limit_minutes': 5,
    });
    final prefs = AppPreferences(await SharedPreferences.getInstance());
    expect(prefs.dailyWatchLimitMinutes, 0);
    expect(prefs.watchSecondsForDay('2026-12-21'), 0);
  });

  testWidgets('gate removes the player at the limit and blocks reopening',
      (tester) async {
    final today = DateTime(2026, 12, 21, 12);
    final day = AppPreferences.watchDay(today);
    SharedPreferences.setMockInitialValues({
      'daily_watch_limit_minutes': 15,
      'daily_watch_time': '$day:898',
    });
    final storage = await SharedPreferences.getInstance();
    Widget app() => ProviderScope(
          overrides: [sharedPreferencesProvider.overrideWithValue(storage)],
          child: MaterialApp(
            home: WatchBudgetGate(
              now: () => today,
              child: const Text('active-player'),
            ),
          ),
        );
    await tester.pumpWidget(app());
    expect(find.text('active-player'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('active-player'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('active-player'), findsNothing);
    expect(find.text('وقت استراحت رسیده!'), findsOneWidget);
    expect(AppPreferences(storage).watchSecondsForDay(day), 900);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(app());
    expect(find.text('active-player'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('background time does not consume quota; day turnover unlocks',
      (tester) async {
    var today = DateTime(2026, 12, 21, 23, 59);
    final day = AppPreferences.watchDay(today);
    SharedPreferences.setMockInitialValues({
      'daily_watch_limit_minutes': 15,
      'daily_watch_time': '$day:899',
    });
    final storage = await SharedPreferences.getInstance();
    await tester.pumpWidget(ProviderScope(
      overrides: [sharedPreferencesProvider.overrideWithValue(storage)],
      child: MaterialApp(
        home: WatchBudgetGate(
          now: () => today,
          child: const Text('active-player'),
        ),
      ),
    ));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump(const Duration(seconds: 20));
    expect(AppPreferences(storage).watchSecondsForDay(day), 899);
    expect(find.text('active-player'), findsOneWidget);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('active-player'), findsNothing);
    today = DateTime(2026, 12, 22);
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('active-player'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets('parents can change the limit on a compact phone',
      (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    final storage = await SharedPreferences.getInstance();
    await tester.pumpWidget(ProviderScope(
      overrides: [sharedPreferencesProvider.overrideWithValue(storage)],
      child: const MaterialApp(home: SettingsPage()),
    ));
    await tester.pump(const Duration(milliseconds: 600));
    final choice = find.text('۱۵ دقیقه');
    await tester.scrollUntilVisible(choice, 220);
    await tester.ensureVisible(choice);
    await tester.pump(const Duration(milliseconds: 600));
    await tester.tap(choice);
    await tester.pump(const Duration(milliseconds: 300));
    expect(AppPreferences(storage).dailyWatchLimitMinutes, 15);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the real player route is blocked before creating a WebView',
      (tester) async {
    final day = AppPreferences.watchDay(DateTime.now());
    SharedPreferences.setMockInitialValues({
      'daily_watch_limit_minutes': 15,
      'daily_watch_time': '$day:900',
    });
    final storage = await SharedPreferences.getInstance();
    final cartoon = (await LocalCartoonRepository().fetchCartoons()).first;
    await tester.pumpWidget(ProviderScope(
      overrides: [sharedPreferencesProvider.overrideWithValue(storage)],
      child: MaterialApp(
        home: PlayerPage(cartoon: cartoon, episode: cartoon.firstEpisode),
      ),
    ));
    expect(find.text('وقت استراحت رسیده!'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}
