import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kartoniya/core/services/parsa_youtube_launcher.dart';
import 'package:kartoniya/core/theme/app_theme.dart';
import 'package:kartoniya/presentation/pages/about_us_page.dart';
import 'package:url_launcher/url_launcher.dart';

/// کانال رسمی یوتیوب پارسا اپس باید همان نشانی وب‌سایت رسمی باشد و کارت
/// آن در صفحهٔ «دربارهٔ ما» دیده شود؛ بازکردن کانال نیز مانند بازکردن
/// صفحهٔ فروشگاه، ابتدا با Intent خارجی و سپس با روش پیش‌فرض انجام می‌شود.
void main() {
  group('ParsaYoutubeLauncher', () {
    test('نشانی کانال همان کانال رسمی معرفی‌شده در وب‌سایت پارسا اپس است', () {
      expect(
        ParsaYoutubeLauncher.channelUri.toString(),
        'https://www.youtube.com/channel/UCYgu0wknOEbdI_zVhU-mhiA',
      );
    });

    test('در بازشدن خارجی موفق، نتیجه opened برمی‌گردد', () async {
      Uri? openedUri;
      LaunchMode? openedMode;
      final launcher = ParsaYoutubeLauncher(
        launch: (uri, {required mode}) async {
          openedUri = uri;
          openedMode = mode;
          return true;
        },
      );

      expect(await launcher.open(), ParsaYoutubeLaunchResult.opened);
      expect(openedUri, ParsaYoutubeLauncher.channelUri);
      expect(openedMode, LaunchMode.externalApplication);
    });

    test('در شکست روش خارجی، روش پیش‌فرض امتحان می‌شود', () async {
      final modes = <LaunchMode>[];
      final launcher = ParsaYoutubeLauncher(
        launch: (uri, {required mode}) async {
          modes.add(mode);
          return mode == LaunchMode.platformDefault;
        },
      );

      expect(await launcher.open(), ParsaYoutubeLaunchResult.opened);
      expect(modes, [
        LaunchMode.externalApplication,
        LaunchMode.platformDefault,
      ]);
    });

    test('در شکست هر دو روش، نتیجه failed برمی‌گردد', () async {
      final launcher = ParsaYoutubeLauncher(
        launch: (uri, {required mode}) async => false,
      );

      expect(await launcher.open(), ParsaYoutubeLaunchResult.failed);
    });
  });

  testWidgets('کارت یوتیوب پارسا اپس در صفحهٔ دربارهٔ ما نمایش داده می‌شود',
      (tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: const AboutUsPage(),
        builder: (context, child) => Directionality(
          textDirection: TextDirection.rtl,
          child: child ?? const SizedBox.shrink(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));

    expect(find.text('ویدیوهای پارسا اپس در یوتیوب'), findsOneWidget);
    expect(
      find.text('معرفی برنامه‌ها در کانال رسمی یوتیوب'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });
}
