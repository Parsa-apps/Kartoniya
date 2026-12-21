import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kartoniya/core/services/app_preferences.dart';
import 'package:kartoniya/data/providers/cartoons_provider.dart';
import 'package:kartoniya/presentation/widgets/watch_budget_gate.dart';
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
}
