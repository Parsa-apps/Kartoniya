import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kartoniya/core/monetization/catalog.dart';
import 'package:kartoniya/core/monetization/monetization_provider.dart';
import 'package:kartoniya/core/services/app_preferences.dart';
import 'package:kartoniya/core/theme/app_theme.dart';
import 'package:kartoniya/data/models/cartoon_model.dart';
import 'package:kartoniya/data/models/game_model.dart';
import 'package:kartoniya/data/providers/cartoons_provider.dart';
import 'package:kartoniya/data/repositories/local_cartoon_repository.dart';
import 'package:kartoniya/data/repositories/local_game_repository.dart';
import 'package:kartoniya/presentation/pages/cartoon_detail_page.dart';
import 'package:kartoniya/presentation/pages/full_version_page.dart';
import 'package:kartoniya/presentation/pages/game_detail_page.dart';
import 'package:kartoniya/presentation/pages/home_page.dart';
import 'package:kartoniya/presentation/pages/player_page.dart';
import 'package:kartoniya/presentation/pages/profile_page.dart';
import 'package:kartoniya/presentation/pages/settings_page.dart';
import 'package:kartoniya/presentation/widgets/kartoniya_nav_bar.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _faDigits = <String, String>{
  '۰': '0', '۱': '1', '۲': '2', '۳': '3', '۴': '4',
  '۵': '5', '۶': '6', '۷': '7', '۸': '8', '۹': '9',
};

int _promptAnswer(WidgetTester tester) {
  final prompts = tester
      .widgetList<Text>(find.byType(Text))
      .map((w) => w.data)
      .whereType<String>()
      .where((t) => t.contains('×') && t.contains('؟'))
      .toList();
  expect(prompts, hasLength(1));
  final match = RegExp(r'([۰-۹]+)\s*×\s*([۰-۹]+)').firstMatch(prompts.single);
  expect(match, isNotNull);
  int toInt(String s) =>
      int.parse(s.split('').map((ch) => _faDigits[ch] ?? ch).join());
  return toInt(match!.group(1)!) * toInt(match.group(2)!);
}

ThemeData get _theme => AppTheme.lightTheme;

Widget _host(Widget child) => MaterialApp(
      theme: _theme,
      locale: const Locale('fa', 'IR'),
      supportedLocales: const [Locale('fa', 'IR'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: child,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> frames(WidgetTester tester, [int n = 6]) async {
    for (var i = 0; i < n; i++) {
      await tester.pump(const Duration(milliseconds: 150));
    }
  }

  test('کاتالوگ ۲۱ کارتون رایگان و ۸۲ کامل و هر ۱۰۳ کارتون پوستر واقعی دارند',
      () async {
    final repo = LocalCartoonRepository();
    final all = await repo.fetchCartoons();
    final storeAll =
        await LocalCartoonRepository(storeRelease: true).fetchCartoons();

    expect(all, hasLength(103));
    expect(storeAll, hasLength(103));
    for (final list in [all, storeAll]) {
      final free = list.where(isFreeCartoon).toList();
      final full = list.where((c) => c.releaseFree == false).toList();
      expect(free, hasLength(21));
      expect(full, hasLength(82));
      expect(free.map((c) => c.id).toSet(), basicCartoonIds);
      for (final c in list) {
        expect(c.releaseFree, basicCartoonIds.contains(c.id));
        expect(c.artworkAsset, isNotNull, reason: c.id);
      }
    }

    final bedtime = all.firstWhere((c) => c.id == 'bedtime');
    expect(bedtime.title, 'قصه‌های شب');
    expect(bedtime.artworkAsset, 'asset/images/posters/bedtime.webp');
    expect(bedtime.tags.contains('خواب'), isTrue);

    final assets = all.map((c) => c.artworkAsset!).toList();
    expect(assets.toSet(), hasLength(103));
    for (final a in assets.where((a) => a != bedtime.artworkAsset)) {
      expect(a, startsWith('asset/posters/'));
      expect(a, endsWith('.webp'));
    }
    expect(assets.where((a) => a.startsWith('asset/posters/')).length, 102);
  });

  test('۲۰ بازی رایگان در هر ۱۵ دسته و ۸۰ بازی کامل', () async {
    final games = await LocalGameRepository().fetchGames();
    expect(games.length, 100);
    expect(basicGameIds.length, 20);
    final free = games.where((g) => packForGame(g) == null).toList();
    expect(free, hasLength(20));
    expect(games.length - free.length, 80);
    expect(free.map((g) => g.category).toSet().length, 15);
    expect(games.where((g) => packForGame(g) != null).length, 80);
  });

  test('پیش‌نمایش نسخهٔ کامل با حافظهٔ محلی ذخیره می‌شود و دسترسی واقعی نمی‌دهد؟ بله در حالت آزمایشی می‌دهد',
      () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();
    final c = ProviderContainer(overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      monetizationEnabledProvider.overrideWithValue(false),
    ]);
    addTearDown(c.dispose);

    final games = await LocalGameRepository().fetchGames();
    final cartoons =
        await LocalCartoonRepository(storeRelease: false).fetchCartoons();

    final initial = c.read(monetizationProvider);
    expect(initial.previewUnlocked, isFalse);
    expect(games.where(initial.canPlay).length, 20);
    expect(cartoons.where(initial.canWatch).length, 21);

    await c.read(monetizationProvider.notifier).setPreviewUnlocked(true);
    final unlocked = c.read(monetizationProvider);
    expect(unlocked.previewUnlocked, isTrue);
    expect(games.where(unlocked.canPlay).length, 100);
    expect(cartoons.where(unlocked.canWatch).length, 103);
    expect(prefs.getBool('full_version_preview_unlocked'), isTrue);

    await c.read(monetizationProvider.notifier).setPreviewUnlocked(false);
    expect(c.read(monetizationProvider).previewUnlocked, isFalse);
  });

  testWidgets(
      'صفحهٔ نسخهٔ کامل مزایا و اطلاع رسمی مایکت و بازار را می‌گوید و بدون پرداخت چیزی باز نمی‌کند',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues(<String, Object>{});

    await tester.pumpWidget(ProviderScope(
      child: _host(const FullVersionPage()),
    ));
    await frames(tester, 2);

    expect(find.text('۱۰۳ کارتون'), findsOneWidget);
    expect(find.text('۲۱ رایگان + ۸۲ کامل'), findsOneWidget);
    expect(find.text('۱۰۰ بازی'), findsOneWidget);
    expect(find.text('۲۰ رایگان + ۸۰ کامل'), findsOneWidget);
    expect(find.text('یک‌بار برای همیشه'), findsOneWidget);
    expect(find.textContaining('پلاس'), findsNothing);

    final storeText = find.textContaining('مایکت و بازار');
    expect(storeText, findsOneWidget);
    expect(find.textContaining('دریافت نمی‌شود'), findsOneWidget);

    final btn = find.text('دریافت نسخهٔ کامل');
    await tester.scrollUntilVisible(
      btn,
      220,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pump(const Duration(milliseconds: 150));
    await tester.tap(btn);
    await frames(tester, 3);
    expect(find.byType(SnackBar), findsOneWidget);
    expect(find.textContaining('هیچ وجهی کسر نمی‌شود'), findsOneWidget);

    final container = ProviderScope.containerOf(
      tester.element(find.byType(FullVersionPage)),
      listen: false,
    );
    expect(container.read(monetizationProvider).previewUnlocked, isFalse);
    expect(container.read(monetizationProvider).plusActive, isFalse);
  });

  testWidgets(
      'صفحهٔ معرفی بازی همیشه دکمهٔ شروع بازی دارد و برای بازی قفل‌شده صفحهٔ نسخهٔ کامل را باز می‌کند',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final gamePrefs = await SharedPreferences.getInstance();

    final games = await LocalGameRepository().fetchGames();
    final GameModel locked = games.firstWhere((g) => packForGame(g) != null);

    await tester.pumpWidget(ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(gamePrefs),
        monetizationEnabledProvider.overrideWithValue(false),
      ],
      child: _host(GameDetailPage(game: locked)),
    ));
    await frames(tester, 3);

    expect(find.text('شروع بازی'), findsOneWidget);
    expect(find.textContaining('پلاس'), findsNothing);
    expect(find.textContaining('خرید'), findsNothing);

    final startBtn = find.text('شروع بازی');
    await tester.scrollUntilVisible(
      startBtn,
      240,
      scrollable: find
          .descendant(
            of: find.byType(CustomScrollView),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.pump(const Duration(milliseconds: 150));
    await tester.tap(startBtn);
    await tester.pump(const Duration(milliseconds: 80));
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.byType(FullVersionPage), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('قفل نسخهٔ کامل فقط برای کارتون با releaseFree برابر false ظاهر می‌شود',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();

    final cartoons =
        await LocalCartoonRepository(storeRelease: false).fetchCartoons();
    final CartoonModel locked =
        cartoons.firstWhere((c) => c.releaseFree == false);
    final freeCartoon = cartoons.firstWhere((c) => c.releaseFree == true);

    await tester.pumpWidget(ProviderScope(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      child: _host(PlayerPage(
        cartoon: locked,
        episode: locked.firstEpisode,
      )),
    ));
    await frames(tester, 2);
    expect(find.text('این کارتون در نسخهٔ کامل کارتونیاست'), findsOneWidget);
    expect(find.textContaining('پلاس'), findsNothing);

    await tester.tap(find.text('مشاهدهٔ نسخهٔ کامل'));
    await tester.pump(const Duration(milliseconds: 80));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(FullVersionPage), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();

    // کارتون رایگان قفل نسخهٔ کامل ندارد (سقف تماشا پر می‌شود تا قبل از وب‌ویو بماند).
    final day = AppPreferences.watchDay(DateTime.now());
    SharedPreferences.setMockInitialValues(<String, Object>{
      'daily_watch_limit_minutes': 15,
      'daily_watch_time': '$day:900',
    });
    final prefs2 = await SharedPreferences.getInstance();
    await tester.pumpWidget(ProviderScope(
      key: UniqueKey(),
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs2)],
      child: _host(PlayerPage(
        cartoon: freeCartoon,
        episode: freeCartoon.firstEpisode,
      )),
    ));
    await frames(tester, 2);
    expect(find.text('این کارتون در نسخهٔ کامل کارتونیاست'), findsNothing);
    expect(find.text('وقت استراحت رسیده!'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'تنظیمات والدین با قفل ریاضی پیش‌نمایش نسخهٔ کامل را روشن می‌کند (فقط در نسخهٔ غیرفروشگاهی)',
      (tester) async {
    if (storeRelease) return;
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();
    final container = ProviderContainer(overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      monetizationEnabledProvider.overrideWithValue(false),
    ]);
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: _host(const SettingsPage()),
      ),
    );
    await frames(tester, 6);

    final switchTile = find.widgetWithText(
        SwitchListTile, 'پیش‌نمایش نسخهٔ کامل (آزمایشی)');
    await tester.scrollUntilVisible(switchTile, 220,
        scrollable: find.byType(Scrollable).first);
    await tester.ensureVisible(switchTile);
    await tester.pump(const Duration(milliseconds: 250));
    expect(switchTile, findsOneWidget);

    final switchControl = find.descendant(
        of: switchTile, matching: find.byType(Switch));
    await tester.tap(switchControl);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('فقط برای والدین'), findsOneWidget);
    final answer = _promptAnswer(tester);
    await tester
        .tap(find.byKey(ValueKey<String>('parental_option_$answer')));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 400));

    expect(container.read(monetizationProvider).previewUnlocked, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('برگهٔ پروفایل، دکمهٔ جعبهٔ شانسی و دیالوگ گرم خروج پیشی کوچولو در خانه',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues(<String, Object>{
      'onboarding_completed': true,
    });
    final prefs = await SharedPreferences.getInstance();

    await tester.pumpWidget(ProviderScope(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      child: _host(const HomePage()),
    ));
    await frames(tester, 8);

    final navBar = find.byType(KartoniyaNavBar);
    expect(navBar, findsOneWidget);
    expect(
      find.descendant(of: navBar, matching: find.text('پروفایل')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: navBar, matching: find.text('جست‌وجو')),
      findsNothing,
    );

    // برگهٔ پروفایل بدون AppBar و با یک عنوان «پروفایل و تنظیمات».
    await tester.tap(find.descendant(of: navBar, matching: find.text('پروفایل')));
    await frames(tester, 4);
    final embeddedProfile = find.byType(ProfilePage);
    expect(embeddedProfile.hitTestable(), findsOneWidget);
    expect(
      find.descendant(of: embeddedProfile, matching: find.byType(AppBar)),
      findsNothing,
    );
    expect(
      find.descendant(
          of: embeddedProfile, matching: find.text('پروفایل و تنظیمات')),
      findsOneWidget,
    );
    expect(find.text('خرید'), findsNothing);
    expect(find.text('کارتونیا پلاس'), findsNothing);

    // بازگشت با دکمهٔ سیستم از برگهٔ پروفایل می‌برد به برگهٔ خانه (نه خروج).
    await tester.binding.handlePopRoute();
    await frames(tester, 3);
    expect(tester.widget<KartoniyaNavBar>(navBar).selectedIndex, 0);
    expect(find.byType(AlertDialog), findsNothing);

    // خانه: جعبهٔ شانسی یکی از کارتون‌ها را باز می‌کند.
    final lucky = find.text('جعبهٔ شانسی');
    await tester.scrollUntilVisible(lucky, 220,
        scrollable: find.descendant(
          of: find.byType(HomePage),
          matching: find.byType(Scrollable),
        ).first);
    await tester.ensureVisible(lucky);
    await tester.pump(const Duration(milliseconds: 1300));
    await frames(tester, 2);
    expect(find.text('جعبهٔ شانسی'), findsOneWidget);
    await tester.tap(lucky);
    await frames(tester, 5);
    expect(find.byType(CartoonDetailPage), findsOneWidget);

    // بستن جزئیات کارتون و برگشت به خانه.
    Navigator.of(tester.element(find.byType(CartoonDetailPage))).pop();
    await frames(tester, 6);
    expect(find.byType(CartoonDetailPage), findsNothing);

    // در برگهٔ خانه، دکمهٔ بازگشت سیستم دیالوگ گرم پیشی کوچولو را باز می‌کند.
    await tester.binding.handlePopRoute();
    await frames(tester, 4);
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.textContaining('پیشی کوچولو'), findsWidgets);
    expect(find.text('می‌مانم'), findsOneWidget);
    await tester.tap(find.text('می‌مانم'));
    await frames(tester, 4);
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.byType(HomePage), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
