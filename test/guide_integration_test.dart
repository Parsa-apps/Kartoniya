import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kartoniya/data/providers/cartoons_provider.dart';
import 'package:kartoniya/main.dart';
import 'package:kartoniya/presentation/pages/cinema_page.dart';
import 'package:kartoniya/presentation/pages/home_page.dart';
import 'package:kartoniya/presentation/pages/onboarding_page.dart';
import 'package:kartoniya/presentation/pages/popular_page.dart';
import 'package:kartoniya/presentation/pages/profile_page.dart';
import 'package:kartoniya/presentation/pages/search_page.dart';
import 'package:kartoniya/presentation/pages/settings_page.dart';
import 'package:kartoniya/presentation/widgets/cartoon_nav_icon.dart';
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
      final navIcons = tester
          .widgetList<CartoonNavIcon>(find.descendant(
            of: find.byType(KartoniyaNavBar),
            matching: find.byType(CartoonNavIcon),
          ))
          .toList();
      expect(navIcons.map((icon) => icon.kind), [
        CartoonNavKind.home,
        CartoonNavKind.popular,
        CartoonNavKind.categories,
        CartoonNavKind.favorite,
      ]);
      expect(
        find.descendant(
          of: find.byType(KartoniyaNavBar),
          matching: find.byIcon(Icons.person_outline_rounded),
        ),
        findsOneWidget,
      );
      expect(navIcons.every((icon) => icon.size >= 34), isTrue);
      expect(
          find.descendant(
            of: find.byType(KartoniyaNavBar),
            matching: find.text('بازی‌ها'),
          ),
          findsNothing);
      expect(
          find.descendant(
            of: find.byType(KartoniyaNavBar),
            matching: find.text('خرید'),
          ),
          findsNothing);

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
        ('محبوب‌ها را ببین', 1),
        ('دسته‌ها را ببین', 2),
        ('دلخواه‌هایم', 3),
      ]) {
        await selectGuide(label);
        expect(
            tester
                .widget<KartoniyaNavBar>(find.byType(KartoniyaNavBar))
                .selectedIndex,
            index);
        if (index == 1) {
          expect(find.byType(PopularPage).hitTestable(), findsOneWidget);
        }
        expect(tester.takeException(), isNull);
        await returnHome();
      }
      await selectGuide('کارتون پیدا کن');
      expect(find.byType(SearchPage).hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.tap(find.byTooltip('بازگشت'));
      await frames(tester);
      expect(find.byType(SearchPage).hitTestable(), findsNothing);
      await selectGuide('پروفایل و تنظیمات');
      expect(find.byType(ProfilePage), findsOneWidget);
      final settings = find.text('تنظیمات والدین');
      await tester.scrollUntilVisible(
        settings,
        220,
        scrollable: find
            .descendant(
              of: find.byType(ProfilePage),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.ensureVisible(settings);
      await tester.pump();
      await tester.tap(settings);
      await frames(tester);
      expect(find.byType(SettingsPage), findsOneWidget);
      expect(find.byType(Dialog), findsNothing,
          reason: 'Opening local settings no longer asks arithmetic');
      await tester.tap(find.byTooltip('بازگشت'));
      await frames(tester);
      await tester.tap(find.byTooltip('بازگشت به خانه'));
      await frames(tester);
      expect(find.text('خرید'), findsNothing);
      expect(find.text('کارتونیا پلاس'), findsNothing);
      expect(find.byType(Dialog), findsNothing);
      await returnHome();
      await selectGuide('بریم سینما');
      expect(find.byType(CinemaPage), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
