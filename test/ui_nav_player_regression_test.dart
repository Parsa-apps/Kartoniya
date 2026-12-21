import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kartoniya/core/theme/app_colors.dart';
import 'package:kartoniya/core/theme/app_theme.dart';
import 'package:kartoniya/data/models/cartoon_model.dart';
import 'package:kartoniya/presentation/widgets/aparat_player.dart';
import 'package:kartoniya/presentation/widgets/kartoniya_nav_bar.dart';

const _items = [
  KartoniyaNavItem(
      icon: Icons.home_outlined, activeIcon: Icons.home_rounded, label: 'خانه'),
  KartoniyaNavItem(
      icon: Icons.videogame_asset_outlined,
      activeIcon: Icons.videogame_asset_rounded,
      label: 'بازی‌ها'),
  KartoniyaNavItem(
      icon: Icons.grid_view_outlined,
      activeIcon: Icons.grid_view_rounded,
      label: 'دسته‌ها'),
  KartoniyaNavItem(
      icon: Icons.favorite_border_rounded,
      activeIcon: Icons.favorite_rounded,
      label: 'دلخواه'),
  KartoniyaNavItem(
      icon: Icons.search_rounded,
      activeIcon: Icons.search_rounded,
      label: 'جست‌وجو'),
  KartoniyaNavItem(
      icon: Icons.tune_outlined,
      activeIcon: Icons.tune_rounded,
      label: 'والدین'),
];

Widget _app(ThemeData theme, Widget page, {double scale = 1.3}) => MaterialApp(
      theme: theme,
      locale: const Locale('fa', 'IR'),
      supportedLocales: const [Locale('fa', 'IR'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(scale)),
        child: child!,
      ),
      home: page,
    );

const _first = EpisodeModel(
    id: 'first',
    title: 'قسمت یک',
    durationSeconds: 120,
    videoUrl: 'https://www.aparat.com/v/invalid!one');
const _second = EpisodeModel(
    id: 'second',
    title: 'قسمت دو',
    durationSeconds: 120,
    videoUrl: 'https://www.aparat.com/v/invalid!two');
const _hidden = EpisodeModel(
    id: 'hidden',
    title: 'قسمت غیرفعال',
    durationSeconds: 120,
    videoUrl: 'https://www.aparat.com/v/invalid!hidden',
    isActive: false);
const _cartoon = CartoonModel(
    id: 'sample',
    title: 'کارتون آزمایشی',
    description: 'فقط برای آزمون ظاهر',
    category: 'سرگرمی',
    duration: 4,
    rating: 4,
    ageRange: '۳ تا ۶',
    artworkEmoji: '⭐',
    artworkColorValue: 0xFF123456,
    episodes: [_first, _second, _hidden]);

void main() {
  for (final theme in [AppTheme.lightTheme, AppTheme.darkTheme]) {
    testWidgets(
        'bottom nav renders every icon and switches on compact ${theme.brightness}',
        (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      var index = 0;
      await tester.pumpWidget(_app(
        theme,
        StatefulBuilder(
          builder: (context, setState) => Scaffold(
            bottomNavigationBar: KartoniyaNavBar(
              items: _items,
              selectedIndex: index,
              onSelected: (value) => setState(() => index = value),
            ),
          ),
        ),
      ));
      expect(
          find.descendant(
            of: find.byType(KartoniyaNavBar),
            matching: find.byType(Icon),
          ),
          findsNWidgets(6));
      expect(find.byIcon(Icons.home_rounded), findsOneWidget);
      expect(find.byIcon(Icons.videogame_asset_outlined), findsOneWidget);
      for (final item in _items) {
        expect(find.text(item.label), findsOneWidget);
      }
      await tester.tap(find.text('بازی‌ها'));
      // Also check the intermediate frame (the switch used to have no child).
      await tester.pump(const Duration(milliseconds: 120));
      expect(tester.takeException(), isNull);
      await tester.pumpAndSettle();
      expect(index, 1);
      expect(find.byIcon(Icons.home_outlined), findsOneWidget);
      expect(find.byIcon(Icons.videogame_asset_rounded), findsOneWidget);
      expect(find.byIcon(Icons.home_rounded), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('landscape episode labels stay legible in ${theme.brightness}',
        (tester) async {
      tester.view.physicalSize = const Size(640, 360);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      // Invalid fixture URLs let us exercise the real player shell and its
      // selection state without hitting the network or opening a WebView.
      var reportedOpenCount = 0;
      await tester.pumpWidget(_app(
        theme,
        AparatPlayer(
          cartoon: _cartoon,
          initialEpisode: _first,
          onEpisodeOpened: (_) => reportedOpenCount++,
        ),
      ));
      await tester.pumpAndSettle();

      void expectReadableChips({required int selectedIndex}) {
        final chips =
            tester.widgetList<ChoiceChip>(find.byType(ChoiceChip)).toList();
        expect(chips, hasLength(2));
        expect(find.text(_hidden.title), findsNothing);
        for (var i = 0; i < chips.length; i++) {
          final chip = chips[i];
          expect(chip.selected, i == selectedIndex);
          final state = chip.selected
              ? <MaterialState>{MaterialState.selected}
              : <MaterialState>{};
          final background = chip.color!.resolve(state)!;
          // Check the actual painted RawChip's Ink and effective label style,
          // not just the ChoiceChip constructor (the global theme used to win).
          final ink = tester.widget<Ink>(find.descendant(
            of: find.byType(ChoiceChip).at(i),
            matching: find.byType(Ink),
          ));
          expect((ink.decoration! as ShapeDecoration).color, background);
          final label = find.descendant(
            of: find.byType(ChoiceChip).at(i),
            matching: find.byType(Text),
          );
          final text = DefaultTextStyle.of(tester.element(label)).style.color!;
          expect(background.alpha, 255);
          expect(
              AppColors.contrast(background, text), greaterThanOrEqualTo(4.5));
          if (!chip.selected) {
            expect(background, AppColors.darkSurfaceAlt);
          }
        }
      }

      expectReadableChips(selectedIndex: 0);
      await tester.tap(find.text(_second.title));
      await tester.pumpAndSettle();
      expectReadableChips(selectedIndex: 1);
      expect(reportedOpenCount, 0,
          reason: 'invalid episodes must not count as opened');
      expect(tester.takeException(), isNull);
    });
  }
}
