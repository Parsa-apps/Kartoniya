import 'package:flutter/gestures.dart' show HitTestResult;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderBox;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kartoniya/data/providers/cartoons_provider.dart';
import 'package:kartoniya/core/services/app_preferences.dart';
import 'package:kartoniya/presentation/pages/cinema_page.dart';
import 'package:kartoniya/presentation/pages/settings_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('cinema_probe', (tester) async {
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

    void dumpState(String tag) {
      print('=== PROBE $tag ===');
      final fav = find.text('فقط از دلخواه‌هام');
      final five = find.text('۵ دقیقه');
      final reset = find.text('پیشنهاد از همهٔ کارتون‌ها');
      final sw = find.byType(SwitchListTile);
      print(
          'counts: fav=${fav.evaluate().length} five=${five.evaluate().length} reset=${reset.evaluate().length} switchTiles=${sw.evaluate().length}');
      if (fav.evaluate().isNotEmpty) {
        final b = fav.evaluate().first.renderObject! as RenderBox;
        print('fav text topLeft=${b.localToGlobal(Offset.zero)} size=${b.size}');
      }
      if (five.evaluate().isNotEmpty) {
        final b = five.evaluate().first.renderObject! as RenderBox;
        print(
            'five text topLeft=${b.localToGlobal(Offset.zero)} size=${b.size}');
      }
      if (sw.evaluate().isNotEmpty) {
        final b = sw.evaluate().first.renderObject! as RenderBox;
        print(
            'SwitchListTile topLeft=${b.localToGlobal(Offset.zero)} size=${b.size}');
      }
      final texts = <String>[];
      for (final e in find.byType(Text).evaluate()) {
        final d = (e.widget as Text).data;
        if (d != null) texts.add(d);
      }
      print('all Text widgets now: $texts');
    }

    dumpState('initial');
    await tester.tap(find.text('۵ دقیقه'));
    await tester.pumpAndSettle();
    dumpState('after 5min tap');
    await tester.tap(find.text('فقط از دلخواه‌هام'));
    await tester.pumpAndSettle();
    dumpState('after fav tap');

    final fav = find.text('فقط از دلخواه‌هام');
    if (fav.evaluate().isNotEmpty) {
      final c = tester.getCenter(fav);
      final ht = HitTestResult();
      tester.binding.hitTest(ht, c);
      print(
          'hitTest at fav center $c -> ${ht.path.map((e) => e.target.runtimeType).take(18).toList()}');
    }
    fail('cinema_probe_done');
  });

  testWidgets('settings_probe', (tester) async {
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

    void dumpPos(String tag) {
      final pos =
          tester.state<ScrollableState>(find.byType(Scrollable).first).position;
      final ro = choice.evaluate().isNotEmpty
          ? choice.evaluate().first.renderObject! as RenderBox
          : null;
      print('=== PROBE $tag ===');
      print(
          'pixels=${pos.pixels} min=${pos.minScrollExtent} max=${pos.maxScrollExtent} Scrollables=${find.byType(Scrollable).evaluate().length}');
      if (ro != null) {
        print('Text topLeft=${ro.localToGlobal(Offset.zero)} size=${ro.size}');
        final r = ro.getTransformTo(null);
        print('transformToRoot=$r');
      }
      final chip = find.widgetWithText(ChoiceChip, '۱۵ دقیقه');
      if (chip.evaluate().isNotEmpty) {
        final cb = chip.evaluate().first.renderObject! as RenderBox;
        print(
            'ChoiceChip topLeft=${cb.localToGlobal(Offset.zero)} size=${cb.size}');
      }
      final lv = find.byType(ListView);
      if (lv.evaluate().isNotEmpty) {
        final lb = lv.evaluate().first.renderObject! as RenderBox;
        print(
            'ListView topLeft=${lb.localToGlobal(Offset.zero)} size=${lb.size}');
      }
      print('takeException=${tester.takeException()}');
    }

    dumpPos('after initial pump 600');
    await tester.scrollUntilVisible(choice, 220);
    dumpPos('after scrollUntilVisible');
    await tester.ensureVisible(choice);
    dumpPos('after ensureVisible');
    await tester.pump(const Duration(milliseconds: 600));
    dumpPos('after final pump 600');
    expect(AppPreferences(storage).dailyWatchLimitMinutes, 0);
    fail('settings_probe_done');
  });
}
