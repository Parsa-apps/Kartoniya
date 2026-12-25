import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kartoniya/data/providers/cartoons_provider.dart';
import 'package:kartoniya/main.dart';
import 'package:kartoniya/presentation/pages/cinema_page.dart';
import 'package:kartoniya/presentation/pages/home_page.dart';
import 'package:kartoniya/presentation/pages/onboarding_page.dart';
import 'package:kartoniya/presentation/pages/splash_page.dart';
import 'package:kartoniya/presentation/widgets/kartoniya_guide.dart';
import 'package:kartoniya/presentation/widgets/kartoniya_mascot.dart';
import 'package:kartoniya/presentation/widgets/kartoniya_nav_bar.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  Future<void> frames(WidgetTester tester, [int count = 6]) async {
    await tester.pump();
    for (var i = 0; i < count; i++) {
      await tester.pump(const Duration(milliseconds: 150));
    }
  }

  for (final theme in ['light', 'dark']) {
    testWidgets(
        'guide greets and routes to real screens in $theme on small phone',
        (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      SharedPreferences.setMockInitialValues({
        'theme_mode': theme,
        'onboarding_completed': false,
      });
      final prefs = await SharedPreferences.getInstance();
      await tester.pumpWidget(ProviderScope(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
        child: const KartoniyaApp(),
      ));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 900));
      expect(
          find.descendant(
            of: find.byType(SplashPage),
            matching: find.byType(KartoniyaGuideSticker),
          ),
          findsOneWidget);
      expect(
          find.descendant(
            of: find.byType(SplashPage),
            matching: find.byType(KartoniyaMascot),
          ),
          findsWidgets);

      for (var i = 0;
          i < 24 && find.byType(OnboardingPage).evaluate().isEmpty;
          i++) {
        await frames(tester, 1);
      }
      expect(
          find.descendant(
            of: find.byType(OnboardingPage),
            matching: find.byType(KartoniyaGuideSticker),
          ),
          findsOneWidget);

      await tester.tap(find.text('رد کردن'));
      await frames(tester);
      expect(find.byType(HomePage), findsOneWidget);
      expect(find.byType(KartoniyaGuideCard), findsOneWidget);
      expect(prefs.getBool('onboarding_completed'), isTrue);

      Future<void> selectGuide(String label) async {
        await tester.tap(find.byType(KartoniyaGuideCard));
        await frames(tester, 3);
        expect(find.text('سلام دوست من!'), findsOneWidget);
        final action = find.text(label);
        final scrollable = find.descendant(
            of: find.byType(BottomSheet), matching: find.byType(Scrollable));
        await tester.scrollUntilVisible(action, 160, scrollable: scrollable);
        await tester.ensureVisible(action);
        await tester.pump();
        // ensureVisible changes the scroll offset; the rendered position
        // only updates on the next frame.
        expect(action.hitTestable(), findsOneWidget);
        await tester.tap(action);
        await frames(tester);
        expect(find.byType(BottomSheet), findsNothing);
      }

      Future<void> returnHome() async {
        await tester.tap(find.descendant(
          of: find.byType(KartoniyaNavBar),
          matching: find.text('خانه'),
        ));
        await frames(tester);
      }

      for (final (label, index) in [
        ('بازی کنیم', 1),
        ('دسته‌ها را ببین', 2),
        ('کارتون پیدا کن', 4),
        ('دلخواه‌هایم', 3),
        ('بخش والدین', 5),
      ]) {
        await selectGuide(label);
        expect(
            tester
                .widget<KartoniyaNavBar>(find.byType(KartoniyaNavBar))
                .selectedIndex,
            index);
        expect(tester.takeException(), isNull);
        await returnHome();
      }
      await selectGuide('بریم سینما');
      expect(find.byType(CinemaPage), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
