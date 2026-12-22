import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kartoniya/core/theme/app_theme.dart';
import 'package:kartoniya/main.dart';
import 'package:kartoniya/presentation/pages/home_page.dart';
import 'package:kartoniya/presentation/pages/search_page.dart';
import 'package:kartoniya/presentation/widgets/cartoon_card.dart';
import 'package:kartoniya/presentation/widgets/category_tile.dart';
import 'package:kartoniya/presentation/widgets/kartoniya_mascot.dart';
import 'package:kartoniya/presentation/widgets/kartoniya_guide.dart';
import 'package:kartoniya/presentation/widgets/kartoniya_nav_bar.dart';
import 'package:kartoniya/presentation/widgets/state_views.dart';
import 'package:kartoniya/data/providers/cartoons_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// رندر واقعی صفحه‌ها با فونت و assetهای پروژه برای بازبینی طراحی.
///
/// فقط با `KARTONIYA_SCREENSHOTS=1` اجرا می‌شود. این تصاویر خروجی
/// `RenderRepaintBoundary.toImage` هستند، نه اسکرین‌شات دستگاه واقعی؛
/// برای تأیید چیدمان/فونت/RTL مفیدند و جای آزمون روی دستگاه را نمی‌گیرند.
final _enabled = Platform.environment['KARTONIYA_SCREENSHOTS'] == '1';

void main() {
  testWidgets(
    'capture splash, home, categories and search screens',
    (tester) async {
      if (!_enabled) return;

      final outDir = Directory('build/screenshots')
        ..createSync(recursive: true);
      final rootKey = GlobalKey();
      final previousShadows = debugDisableShadows;
      debugDisableShadows = false;
      addTearDown(() => debugDisableShadows = previousShadows);

      tester.view.physicalSize = const Size(1170, 2532);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);

      // آیکون‌های Material در محیط تست بارگذاری نمی‌شوند و به‌صورت مربع
      // خالی رندر می‌شدند. فونت آیکون از SDK خوانده می‌شود (فقط برای
      // اسکرین‌شات؛ اپ در دستگاه واقعی فونت را از asset خود Flutter دارد).
      await tester.runAsync(() async {
        final flutterRoot = Platform.environment['FLUTTER_ROOT'];
        if (flutterRoot == null) return;
        final file = File(
          '$flutterRoot/bin/cache/artifacts/material_fonts/'
          'MaterialIcons-Regular.otf',
        );
        if (!file.existsSync()) return;
        final bytes = file.readAsBytesSync();
        final loader = FontLoader('MaterialIcons')
          ..addFont(Future.value(ByteData.view(bytes.buffer)));
        await loader.load();
      });

      // فونت‌های واقعی وزیرمتن نرم و لاله‌زار؛ در تست پیش‌فرض فونت آزمون است.
      await tester.runAsync(() async {
        final loader = FontLoader(AppTheme.fontFamily);
        for (final asset in const [
          'asset/fonts/VazirmatnSoft-Regular.ttf',
          'asset/fonts/VazirmatnSoft-Medium.ttf',
          'asset/fonts/VazirmatnSoft-SemiBold.ttf',
          'asset/fonts/VazirmatnSoft-Bold.ttf',
          'asset/fonts/VazirmatnSoft-ExtraBold.ttf',
          'asset/fonts/VazirmatnSoft-Black.ttf',
        ]) {
          loader.addFont(rootBundle.load(asset));
        }
        await loader.load();
        final displayLoader = FontLoader(AppTheme.displayFontFamily);
        displayLoader.addFont(
            rootBundle.load('asset/fonts/Lalezar-Regular.ttf'));
        await displayLoader.load();
      });

      SharedPreferences.setMockInitialValues({'onboarding_completed': true});
      final prefs = await SharedPreferences.getInstance();

      await tester.pumpWidget(
        RepaintBoundary(
          key: rootKey,
          child: ProviderScope(
            overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
            child: const KartoniyaApp(),
          ),
        ),
      );
      await tester.pump();

      Future<void> settleImages() async {
        // decode تصاویر asset در تست نیاز به زمان واقعی دارد.
        for (var i = 0; i < 3; i++) {
          await tester.runAsync(() async {
            await Future<void>.delayed(const Duration(milliseconds: 220));
          });
          await tester.pump();
        }
        // ورودهای پلکانی (StaggeredReveal) و محو‌شدن تصاویر با فریم
        // جلو می‌روند؛ بدون این پمپ، کارت‌ها در فریم صفر (شفاف) ثبت می‌شدند.
        await tester.pump(const Duration(milliseconds: 900));
        await tester.pump();
      }

      Future<void> capture(String name) async {
        await settleImages();
        final boundary = tester.renderObject<RenderRepaintBoundary>(
          find.byKey(rootKey),
        );
        await tester.runAsync(() async {
          final image = await boundary.toImage(pixelRatio: 2);
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          image.dispose();
          File('${outDir.path}/$name.png')
              .writeAsBytesSync(bytes!.buffer.asUint8List());
        });
      }

      // ثبت بدون پیش‌روی ساعت فرضی: پردهٔ استودیو فقط در ثانیهٔ اول دیده
      // می‌شود، پس رمزگشایی تصویر با زمان واقعی انجام می‌شود نه پمپ ۹۰۰ms.
      Future<void> captureFrozen(String name) async {
        for (var i = 0; i < 3; i++) {
          await tester.runAsync(() async {
            await Future<void>.delayed(const Duration(milliseconds: 220));
          });
          await tester.pump();
        }
        final boundary = tester.renderObject<RenderRepaintBoundary>(
          find.byKey(rootKey),
        );
        await tester.runAsync(() async {
          final image = await boundary.toImage(pixelRatio: 2);
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          image.dispose();
          File('${outDir.path}/$name.png')
              .writeAsBytesSync(bytes!.buffer.asUint8List());
        });
      }

      // ——— هویت استودیوی Parsa Apps ———
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      await captureFrozen('00_studio_ident');

      // ——— Splash ———
      for (var i = 0; i < 7; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      await capture('01_splash');

      // ——— Home ———
      await tester.pump(const Duration(milliseconds: 700));
      for (var i = 0; i < 20 && find.byType(HomePage).evaluate().isEmpty; i++) {
        await tester.pump(const Duration(milliseconds: 150));
      }
      expect(find.byType(HomePage), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 900));
      await capture('02_home_top');

      await tester.tap(find.byType(KartoniyaGuideCard));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await capture('02_guide');
      await tester.tap(find.byTooltip('بستن راهنما'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      await tester.scrollUntilVisible(
        find.text('سینمای من'),
        180,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(find.text('سینمای من'));
      await tester.tap(find.text('سینمای من'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 700));
      await capture('02_cinema');
      await tester.tap(find.byType(BackButton));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      await tester.drag(
        find.byType(CustomScrollView).first,
        const Offset(0, -620),
      );
      await tester.pump(const Duration(milliseconds: 400));
      await capture('03_home_sections');

      // ——— Categories ———
      await tester.tap(
        find.descendant(
          of: find.byType(KartoniyaNavBar),
          matching: find.text('دسته‌ها'),
        ),
      );
      await tester.pump(const Duration(milliseconds: 400));
      await capture('04_categories');

      final tile = find.descendant(
        of: find.byType(CategoryTile),
        matching: find.text('ماجراجویی'),
      );
      await tester.tap(tile.first);
      await tester.pump(const Duration(milliseconds: 400));
      await capture('05_categories_filtered');

      // ——— Search ———
      await tester.tap(
        find.descendant(
          of: find.byType(KartoniyaNavBar),
          matching: find.text('خانه'),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey<String>('home_search_prompt')),
        -220,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pump(const Duration(milliseconds: 150));
      await tester.tap(find.byKey(const ValueKey<String>('home_search_prompt')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await capture('06_search_landing');

      final field = find.descendant(
        of: find.byType(SearchPage),
        matching: find.byType(TextField),
      );
      await tester.enterText(field, 'حيوانات');
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 900));
      await capture('07_search_results');

      // ——— Detail ———
      await tester.tap(
        find
            .descendant(
              of: find.byType(SearchPage),
              matching: find.byType(CartoonCard),
            )
            .first,
      );
      await tester.pump(const Duration(milliseconds: 500));
      await capture('08_detail');

      // چیدمان صفحه‌ها با Scaffold و تم روشن رندر شد.
      expect(find.byType(Scaffold), findsWidgets);

      // ——— حالات فندوقی (ریگ لایه‌ای) ———
      // این دو تصویر برای بازبینی طراحی شخصیت است: چهره‌ها، زاویهٔ دست/پا و
      // هم‌ترازی لایه‌های چشم/دهان با بدن. رندر تست است، نه گوشی واقعی.
      Future<void> captureMascot(
        String name,
        Widget child, {
        Duration advance = Duration.zero,
        Duration settle = const Duration(milliseconds: 1000),
      }) async {
        final key = GlobalKey();
        await tester.pumpWidget(
          RepaintBoundary(
            key: key,
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: AppTheme.lightTheme,
              home: Directionality(
                textDirection: TextDirection.rtl,
                child: Container(
                  color: const Color(0xFFEAF4FF),
                  alignment: Alignment.center,
                  padding: const EdgeInsets.all(16),
                  child: child,
                ),
              ),
            ),
          ),
        );
        for (var i = 0; i < 3; i++) {
          await tester.runAsync(() async {
            await Future<void>.delayed(const Duration(milliseconds: 200));
          });
          await tester.pump();
        }
        // ورودهای پلکانی (StaggeredReveal) با گذر زمان کامل می‌شوند.
        if (settle > Duration.zero) {
          await tester.pump(settle);
        }
        if (advance > Duration.zero) {
          await tester.pump(advance);
        }
        await tester.pump();
        final boundary =
            tester.renderObject<RenderRepaintBoundary>(find.byKey(key));
        await tester.runAsync(() async {
          final image = await boundary.toImage(pixelRatio: 2);
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          image.dispose();
          File('${outDir.path}/$name.png')
              .writeAsBytesSync(bytes!.buffer.asUint8List());
        });
      }

      await captureMascot(
        '09_mascot_states',
        const Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                KartoniyaMascot(width: 104, height: 132, float: false),
                SizedBox(width: 14),
                KartoniyaMascot(
                  width: 104,
                  height: 132,
                  float: false,
                  mood: MascotMood.cheering,
                ),
              ],
            ),
            SizedBox(height: 12),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                KartoniyaMascot(
                  width: 104,
                  height: 132,
                  float: false,
                  mood: MascotMood.sleepy,
                ),
                SizedBox(width: 14),
                KartoniyaMascot(
                  width: 104,
                  height: 132,
                  float: false,
                  mood: MascotMood.sad,
                ),
              ],
            ),
          ],
        ),
      );

      await captureMascot(
        '10_mascot_blink',
        const SizedBox(
          width: 180,
          height: 220,
          child: KartoniyaMascot(width: 180, height: 220, float: false),
        ),
        // پنجرهٔ پلک در چرخهٔ ۴٫۶ ثانیه‌ای بین ۸۶٪ و ۹۳٪ است؛ زمان
        // ورود صفحه هم باید صفر بماند تا فریم دقیقاً داخل پنجره بیفتد.
        advance: const Duration(milliseconds: 4060),
        settle: Duration.zero,
      );

      await captureMascot(
        '11_state_empty',
        SizedBox(
          width: 320,
          height: 430,
          child: EmptyStateView(
            title: 'هنوز چیزی اینجا نیست',
            message: 'اولین کارتون را باز کن؛ بعد از آن، ادامهٔ تماشا '
                'و دلخواه‌هایت همین‌جا می‌مانند.',
            action: FilledButton.icon(
              onPressed: () {},
              icon: const Icon(Icons.explore_rounded),
              label: const Text('گشتن در کارتون‌ها'),
            ),
          ),
        ),
      );

      await captureMascot(
        '12_state_error',
        SizedBox(
          width: 320,
          height: 330,
          child: ErrorStateView(
            title: 'فهرست کارتون‌ها باز نشد',
            message: 'اتصال یا فایل محلی محتوا را بررسی کن؛ دوباره '
                'تلاش کنیم؟',
            onRetry: () {},
          ),
        ),
      );

      // Flutter verifies debug globals before running addTearDown.
      // Restore explicitly on the successful path as well.
      debugDisableShadows = previousShadows;
      expect(Directory(outDir.path).listSync(), isNotEmpty);
      expect(tester.takeException(), isNull);
    },
    skip: !_enabled,
  );
}
