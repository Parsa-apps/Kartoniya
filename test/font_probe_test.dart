import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kartoniya/core/theme/app_theme.dart';
import 'package:kartoniya/presentation/widgets/kartoniya_logo.dart';

/// بررسی می‌کند فونت‌های باندل‌شدهٔ «وزیرمتن نرم» و «لاله‌زار» در محیط تست هم
/// واقعاً بارگذاری و در تم برنامه به‌کار گرفته شوند. تست‌های ویجت به‌صورت
/// پیش‌فرض فونت جعبه‌ای دارند؛ اگر این مسیر بشکند، اسکرین‌شات‌های رندر‌شده هم
/// متن فارسی را جعبه‌ای نشان می‌دهند.
void main() {
  testWidgets('bundled VazirmatnSoft and Lalezar are applied to app theme',
      (tester) async {
    await tester.runAsync(() async {
      final bodyLoader = FontLoader(AppTheme.fontFamily);
      for (final asset in const [
        'asset/fonts/VazirmatnSoft-Regular.ttf',
        'asset/fonts/VazirmatnSoft-Medium.ttf',
        'asset/fonts/VazirmatnSoft-SemiBold.ttf',
        'asset/fonts/VazirmatnSoft-Bold.ttf',
        'asset/fonts/VazirmatnSoft-ExtraBold.ttf',
        'asset/fonts/VazirmatnSoft-Black.ttf',
      ]) {
        final data = await rootBundle.load(asset);
        expect(data.lengthInBytes, greaterThan(40000), reason: asset);
        bodyLoader.addFont(Future.value(data));
      }
      await bodyLoader.load();

      final displayLoader = FontLoader(AppTheme.displayFontFamily)
        ..addFont(rootBundle.load('asset/fonts/Lalezar-Regular.ttf'));
      await displayLoader.load();
    });

    double measure(String family, String text, double fontSize) {
      final painter = TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(fontFamily: family, fontSize: fontSize),
        ),
        textDirection: TextDirection.rtl,
      )..layout();
      return painter.width;
    }

    const sample = 'دنیای شاد و امن کودکان';
    final bundled = measure(AppTheme.fontFamily, sample, 24);
    final fallback = measure('NoSuchFontFamily', sample, 24);
    // ignore: avoid_print
    print('font probe: vazirmatnSoft=$bundled fallback=$fallback');
    expect(bundled, isNot(closeTo(fallback, .01)));

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        locale: const Locale('fa', 'IR'),
        home: const Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            body: Center(child: KartoniyaWordmark(markSize: 40)),
          ),
        ),
      ),
    );
    await tester.pump();

    final taglineFinder = find.text('دنیای شاد و امن کودکان');
    expect(taglineFinder, findsOneWidget);
    final taglineP = tester.renderObject<RenderParagraph>(taglineFinder);
    // ignore: avoid_print
    print('font probe: tagline family=${taglineP.text.style?.fontFamily}');
    expect(taglineP.text.style?.fontFamily, AppTheme.fontFamily);

    final titleFinder = find.text('کارتونیا');
    expect(titleFinder, findsOneWidget);
    final titleP = tester.renderObject<RenderParagraph>(titleFinder);
    // ignore: avoid_print
    print('font probe: brand title family=${titleP.text.style?.fontFamily}');
    expect(titleP.text.style?.fontFamily, AppTheme.displayFontFamily);
  });
}
