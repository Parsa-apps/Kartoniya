import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:kartoniya/core/monetization/catalog.dart';
import 'package:kartoniya/core/services/app_preferences.dart';
import 'package:kartoniya/core/theme/app_theme.dart';
import 'package:kartoniya/data/models/cartoon_model.dart';
import 'package:kartoniya/data/models/content_source.dart';
import 'package:kartoniya/data/providers/cartoons_provider.dart';
import 'package:kartoniya/data/repositories/local_cartoon_repository.dart';
import 'package:kartoniya/presentation/pages/cartoon_detail_page.dart';
import 'package:kartoniya/presentation/pages/player_page.dart';
import 'package:kartoniya/presentation/widgets/aparat_player.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('bundled Aparat cartoons are directly eligible in release and QA', () async {
    final all = await LocalCartoonRepository().fetchCartoons();
    for (final cartoon in all) {
      expect(cartoon.source, ContentSource.aparat);
      expect(titleEligible(cartoon, release: true), isTrue, reason: cartoon.id);
      expect(titleEligible(cartoon, release: false), isTrue, reason: cartoon.id);
      expect(eligibleEpisodes(cartoon, release: true), isNotEmpty);
      expect(eligibleEpisodes(cartoon, release: true), cartoon.activeEpisodes);
    }
  });

  testWidgets(
      'detail page of former preview title has no preview, license or credit text',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final cartoon = (await LocalCartoonRepository().fetchCartoons())
        .firstWhere((c) => c.id == 'pending_001');

    await tester.pumpWidget(ProviderScope(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      child: MaterialApp(
        home: CartoonDetailPage(cartoon: cartoon),
        locale: const Locale('fa', 'IR'),
        supportedLocales: const [Locale('fa', 'IR'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        theme: AppTheme.lightTheme,
      ),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    for (final forbidden in [
      'آزمایشی',
      'مجوز',
      'حقوق و منبع',
      'بازبینی',
      'منبع:',
      'پلاس',
    ]) {
      expect(find.textContaining(forbidden), findsNothing,
          reason: 'unexpected text: $forbidden');
    }
    expect(find.textContaining(cartoon.description), findsOneWidget);
    expect(find.text('شروع تماشا'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('player opens WatchBudgetGate without any preview review button',
      (tester) async {
    final day = AppPreferences.watchDay(DateTime.now());
    SharedPreferences.setMockInitialValues({
      'daily_watch_limit_minutes': 15,
      'daily_watch_time': '$day:900',
    });
    final prefs = await SharedPreferences.getInstance();
    const episode = EpisodeModel(
      id: 'aparat-1',
      title: 'قسمت زیبا',
      durationSeconds: 100,
      videoUrl: 'https://www.aparat.com/v/a21jw52',
      source: ContentSource.aparat,
      verification: VerificationStatus.verified,
    );
    const cartoon = CartoonModel(
      id: 'sample_aparat',
      title: 'قصهٔ شیرین',
      description: 'توضیح کوتاه',
      category: 'سرگرمی',
      duration: 2,
      rating: 0,
      ageRange: '',
      artworkEmoji: '🎬',
      artworkColorValue: 0xff224488,
      episodes: [episode],
      source: ContentSource.aparat,
      verification: VerificationStatus.verified,
    );
    await tester.pumpWidget(ProviderScope(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      child: MaterialApp(
        home: const PlayerPage(cartoon: cartoon, episode: episode),
        locale: const Locale('fa', 'IR'),
        supportedLocales: const [Locale('fa', 'IR'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        theme: AppTheme.lightTheme,
      ),
    ));
    expect(find.text('وقت استراحت رسیده!'), findsOneWidget);
    expect(find.text('این قسمت آزمایشی است'), findsNothing);
    expect(find.text('بازبینی آزمایشی بدون خرید'), findsNothing);
    expect(find.text('عنوان کارتونیا پلاس'), findsNothing);
    expect(find.byType(TextField), findsNothing);
    expect(find.byType(AparatPlayer), findsNothing);
    expect(eligibleEpisodes(cartoon, release: true), isNotEmpty);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}
