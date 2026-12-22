import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kartoniya/core/monetization/monetization_provider.dart';
import 'package:kartoniya/core/services/fandoghi_store_launcher.dart';
import 'package:kartoniya/core/services/kartoniya_store_launcher.dart';
import 'package:kartoniya/core/services/store_distribution.dart';
import 'package:kartoniya/core/theme/app_theme.dart';
import 'package:kartoniya/presentation/pages/full_version_page.dart';
import 'package:kartoniya/presentation/pages/privacy_page.dart';
import 'package:kartoniya/presentation/widgets/fandoghi_promotion_card.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

Widget host(Widget child) => ProviderScope(
      overrides: [monetizationEnabledProvider.overrideWithValue(false)],
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        locale: const Locale('fa', 'IR'),
        supportedLocales: const [Locale('fa', 'IR'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: child,
      ),
    );

void main() {
  test('Bazaar distribution links use only Bazaar', () async {
    expect(distributionStoreName, 'بازار');
    expect(KartoniyaStoreLauncher.storeUri.scheme, 'bazaar');
    expect(KartoniyaStoreLauncher.webStoreUri.host, 'cafebazaar.ir');
    expect(FandoghiStoreLauncher.storeUri.host, 'cafebazaar.ir');
    final attempted = <Uri>[];
    final launcher = KartoniyaStoreLauncher(
      launch: (uri, {required LaunchMode mode}) async {
        attempted.add(uri);
        return false;
      },
    );
    expect(await launcher.open(), KartoniyaStoreLaunchResult.failed);
    expect(attempted, hasLength(4));
    expect(attempted.every((uri) => uri.scheme == 'bazaar' ||
        uri.host == 'cafebazaar.ir'), isTrue);
  }, skip: !isBazaarDistribution);

  testWidgets('Bazaar purchase UI, privacy and promotion have no Myket copy',
      (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(host(const FullVersionPage()));
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 150));
    }
    expect(find.textContaining('مایکت'), findsNothing);
    expect(find.textContaining('بازار'), findsWidgets);
    final restore = find.text('بازگردانی خرید');
    await tester.ensureVisible(restore);
    await tester.tap(restore);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('بازگردانی خرید در بستهٔ رسمی فروشگاه بازار'), findsOneWidget);
    expect(find.textContaining('مایکت'), findsNothing);

    await tester.pumpWidget(host(const PrivacyPage()));
    await tester.pump();
    await tester.scrollUntilVisible(find.textContaining('پرداخت درون‌برنامه‌ای رسمی بازار'), 300);
    expect(find.textContaining('پرداخت درون‌برنامه‌ای رسمی بازار'), findsOneWidget);
    expect(find.textContaining('مایکت'), findsNothing);

    await tester.pumpWidget(host(Scaffold(
      body: FandoghiPromotionCard(
        onLaunchStarted: () {},
        onLaunchResult: (_) {},
        authorize: (_) async => true,
      ),
    )));
    await tester.pump();
    expect(find.text('مشاهده در بازار'), findsOneWidget);
    expect(find.textContaining('مایکت'), findsNothing);
    expect(tester.takeException(), isNull);
  }, skip: !isBazaarDistribution);
}
