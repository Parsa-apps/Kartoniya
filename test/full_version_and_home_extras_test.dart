import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kartoniya/core/monetization/catalog.dart';
import 'package:kartoniya/core/monetization/monetization_provider.dart';
import 'package:kartoniya/core/services/app_preferences.dart';
import 'package:kartoniya/core/services/kartoniya_store_launcher.dart';
import 'package:kartoniya/core/theme/app_theme.dart';
import 'package:kartoniya/data/models/cartoon_model.dart';
import 'package:kartoniya/data/providers/cartoons_provider.dart';
import 'package:kartoniya/data/repositories/local_cartoon_repository.dart';
import 'package:kartoniya/presentation/pages/full_version_page.dart';
import 'package:kartoniya/presentation/pages/home_page.dart';
import 'package:kartoniya/presentation/pages/player_page.dart';
import 'package:kartoniya/presentation/pages/profile_page.dart';
import 'package:kartoniya/presentation/pages/settings_page.dart';
import 'package:kartoniya/presentation/widgets/kartoniya_nav_bar.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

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

  test('پیش‌نمایش نسخهٔ کامل در حافظهٔ محلی ذخیره می‌شود و دسترسی کارتون‌ها را ۲۱ تا ۱۰۳ می‌کند',
      () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();
    final c = ProviderContainer(overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      monetizationEnabledProvider.overrideWithValue(false),
    ]);
    addTearDown(c.dispose);

    final cartoons =
        await LocalCartoonRepository(storeRelease: false).fetchCartoons();

    final initial = c.read(monetizationProvider);
    expect(initial.previewUnlocked, isFalse);
    expect(cartoons.where(initial.canWatch).length, 21);

    final beforeEnableMs = DateTime.now().millisecondsSinceEpoch;
    await c.read(monetizationProvider.notifier).setPreviewUnlocked(true);
    final unlocked = c.read(monetizationProvider);
    expect(unlocked.previewUnlocked, isTrue);
    expect(cartoons.where(unlocked.canWatch).length, 103);
    expect(
      unlocked.previewExpiresAtMs,
      inInclusiveRange(
        beforeEnableMs + MonetizationController.previewDuration.inMilliseconds,
        DateTime.now().millisecondsSinceEpoch +
            MonetizationController.previewDuration.inMilliseconds,
      ),
    );
    expect(
      prefs.getInt(MonetizationController.previewUnlockExpiryPrefsKey),
      unlocked.previewExpiresAtMs,
    );
    expect(prefs.getBool(MonetizationController.previewUnlockPrefsKey), isNull);

    await c.read(monetizationProvider.notifier).setPreviewUnlocked(false);
    expect(c.read(monetizationProvider).previewUnlocked, isFalse);
    expect(cartoons.where(c.read(monetizationProvider).canWatch).length, 21);
    expect(
      prefs.getInt(MonetizationController.previewUnlockExpiryPrefsKey),
      isNull,
    );
  });

  testWidgets(
      'پیش‌نمایش نسخهٔ کامل فقط یک ساعت فعال می‌ماند و بعد از ۶۰ دقیقه خودکار قفل می‌شود',
      (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();
    final c = ProviderContainer(overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      monetizationEnabledProvider.overrideWithValue(false),
    ]);
    addTearDown(c.dispose);
    c.read(monetizationProvider);
    await tester.pump();

    final cartoons =
        await LocalCartoonRepository(storeRelease: false).fetchCartoons();
    expect(cartoons.where(c.read(monetizationProvider).canWatch).length, 21);

    await c.read(monetizationProvider.notifier).setPreviewUnlocked(true);
    expect(c.read(monetizationProvider).previewUnlocked, isTrue);
    expect(cartoons.where(c.read(monetizationProvider).canWatch).length, 103);

    // بعد از ۵۹ دقیقه هنوز فعال است.
    await tester.pump(const Duration(minutes: 59));
    expect(c.read(monetizationProvider).previewUnlocked, isTrue);
    expect(cartoons.where(c.read(monetizationProvider).canWatch).length, 103);

    // بعد از گذشت بیش از ۶۰ دقیقه باید خودکار قفل شود و وضعیت ذخیره‌شده پاک شود.
    await tester.pump(const Duration(minutes: 2));
    await tester.pump();
    expect(c.read(monetizationProvider).previewUnlocked, isFalse);
    expect(c.read(monetizationProvider).previewExpiresAtMs, isNull);
    expect(cartoons.where(c.read(monetizationProvider).canWatch).length, 21);
    expect(
      prefs.getInt(MonetizationController.previewUnlockExpiryPrefsKey),
      isNull,
    );
    expect(tester.takeException(), isNull);
  });

  test('وضعیت قدیمی دائمی یا زمان منقضی در حافظه دیگر پیش‌نمایش را باز نمی‌کند',
      () async {
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    SharedPreferences.setMockInitialValues(<String, Object>{
      'full_version_preview_unlocked': true,
      'full_version_preview_expires_at_ms': nowMs - 60000,
    });
    final prefs = await SharedPreferences.getInstance();
    final c = ProviderContainer(overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      monetizationEnabledProvider.overrideWithValue(false),
    ]);
    addTearDown(c.dispose);

    await c.read(monetizationProvider.notifier).initialize();
    expect(c.read(monetizationProvider).previewUnlocked, isFalse);
    expect(prefs.getBool(MonetizationController.previewUnlockPrefsKey), isNull);
    expect(
      prefs.getInt(MonetizationController.previewUnlockExpiryPrefsKey),
      isNull,
    );
  });

  testWidgets(
      'صفحهٔ نسخهٔ کامل قیمت دائمی را می‌گوید، مایکت را باز می‌کند و داخل برنامه چیزی باز نمی‌کند',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();
    final launchedUris = <Uri>[];

    await tester.pumpWidget(ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        monetizationEnabledProvider.overrideWithValue(false),
      ],
      child: _host(
        FullVersionPage(
          storeLauncher: KartoniyaStoreLauncher(
            launch: (uri, {required LaunchMode mode}) async {
              launchedUris.add(uri);
              return true;
            },
          ),
        ),
      ),
    ));
    await frames(tester, 20);

    expect(find.text('۱۰۳ کارتون'), findsOneWidget);
    expect(find.text('۲۱ رایگان + ۸۲ کامل'), findsOneWidget);
    expect(find.text('یک‌بار برای همیشه'), findsOneWidget);
    expect(find.text('فقط ۲۰ هزار تومان'), findsOneWidget);
    expect(find.text('برای دسترسی دائمی'), findsOneWidget);
    expect(find.textContaining('پلاس'), findsNothing);
    expect(find.textContaining('بازی'), findsNothing);

    final btn = find.text('دریافت نسخهٔ کامل');
    await tester.ensureVisible(btn);
    await frames(tester, 3);
    expect(btn.hitTestable(), findsOneWidget);
    await tester.tap(btn);
    await frames(tester, 4);

    expect(launchedUris, isNotEmpty);
    expect(
      launchedUris.any((u) => u.toString().contains('ir.parsaapps.kartoniya')),
      isTrue,
    );

    final container = ProviderScope.containerOf(
      tester.element(find.byType(FullVersionPage)),
      listen: false,
    );
    expect(container.read(monetizationProvider).previewUnlocked, isFalse);
    expect(container.read(monetizationProvider).plusActive, isFalse);

    final restoreBtn = find.text('بازگردانی خرید');
    await tester.ensureVisible(restoreBtn);
    await frames(tester, 3);
    await tester.tap(restoreBtn);
    await frames(tester, 4);
    expect(find.byType(SnackBar), findsOneWidget);
    expect(
      find.textContaining('بازگردانی خرید در بستهٔ رسمی فروشگاه مایکت فعال است'),
      findsOneWidget,
    );
    expect(container.read(monetizationProvider).previewUnlocked, isFalse);
    expect(container.read(monetizationProvider).plusActive, isFalse);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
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

    final seeFull = find.text('مشاهدهٔ نسخهٔ کامل');
    await tester.ensureVisible(seeFull);
    await frames(tester, 2);
    await tester.tap(seeFull);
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
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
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

    // پس از یک ساعت خودکار خاموش می‌شود و تایمری هم در صف تست باقی نمی‌ماند.
    await tester.pump(const Duration(minutes: 61));
    await tester.pump();
    expect(container.read(monetizationProvider).previewUnlocked, isFalse);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('برگهٔ تنظیمات در ناوبری پنج‌گانه و دیالوگ گرم خروج پاندای فندقی در خانه',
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
    await frames(tester, 10);

    final navBar = find.byType(KartoniyaNavBar);
    expect(navBar, findsOneWidget);
    expect(
      find.descendant(of: navBar, matching: find.text('تنظیمات')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: navBar, matching: find.text('پروفایل')),
      findsNothing,
    );
    expect(
      find.descendant(of: navBar, matching: find.text('جست‌وجو')),
      findsNothing,
    );

    // برگهٔ تنظیمات (پروفایل داخلی) بدون AppBar و با یک عنوان «تنظیمات».
    await tester.tap(find.descendant(of: navBar, matching: find.text('تنظیمات')));
    await frames(tester, 6);
    final embeddedProfile = find.byType(ProfilePage);
    expect(embeddedProfile.hitTestable(), findsOneWidget);
    expect(
      find.descendant(of: embeddedProfile, matching: find.byType(AppBar)),
      findsNothing,
    );
    expect(
      find.descendant(of: embeddedProfile, matching: find.text('تنظیمات')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: embeddedProfile, matching: find.text('خرید')),
      findsNothing,
    );
    expect(
      find.descendant(
          of: embeddedProfile, matching: find.text('کارتونیا پلاس')),
      findsNothing,
    );

    // بازگشت با دکمهٔ سیستم از برگهٔ تنظیمات می‌برد به برگهٔ خانه (نه خروج).
    await tester.binding.handlePopRoute();
    await frames(tester, 4);
    expect(tester.widget<KartoniyaNavBar>(navBar).selectedIndex, 0);
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('جعبهٔ شانسی'), findsNothing);

    // در برگهٔ خانه، دکمهٔ بازگشت سیستم دیالوگ گرم پاندای فندقی را باز می‌کند.
    await tester.binding.handlePopRoute();
    await frames(tester, 6);
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.textContaining('پاندای فندقی'), findsWidgets);
    expect(find.text('می‌مانم'), findsOneWidget);
    await tester.tap(find.text('می‌مانم'));
    await frames(tester, 4);
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.byType(HomePage), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}
