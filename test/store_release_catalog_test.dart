import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:kartoniya/core/theme/app_theme.dart';
import 'package:kartoniya/data/providers/cartoons_provider.dart';
import 'package:kartoniya/presentation/pages/cartoon_detail_page.dart';
import 'package:video_player/video_player.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kartoniya/core/monetization/catalog.dart';
import 'package:kartoniya/data/models/content_source.dart';
import 'package:kartoniya/data/models/open_media_credit.dart';
import 'package:kartoniya/data/repositories/local_cartoon_repository.dart';
import 'package:kartoniya/data/repositories/store_release_catalog.dart';
import 'package:kartoniya/domain/cinema.dart';

// Synthetic test-only metadata; never included in the shipped manifest.
Map<String, dynamic> fixture() => {
      'schemaVersion': 1,
      'freeIds': ['fixture_0'],
      'titles': List.generate(
          5,
          (i) => {
                'id': 'fixture_$i',
                'title': 'آزمایش $i',
                'originalTitle': 'Fixture $i',
                'description': 'Test only',
                'category': 'ماجراجویی',
                'ageRange': '۷+',
                'episodes': [
                  {
                    'id': 'episode_$i',
                    'title': 'Test episode',
                    'durationSeconds': 60,
                    'videoUrl': 'https://download.blender.org/test-only/$i.mp4',
                    'creator': 'Test only',
                    'sourceUrl': 'https://studio.blender.org/test-only/',
                    'license': 'cc-by',
                    'licenseUrl':
                        'https://creativecommons.org/licenses/by/4.0/',
                    'rightsEvidenceUrl':
                        'https://studio.blender.org/test-only/',
                    'changes': 'none',
                    'editorialReview': 'approved',
                    'rightsReview': 'approved',
                    'reviewedOn': '2020-01-01',
                  }
                ],
              })
    };

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
      'bundled store catalog equals non-store Aparat catalog and is all playable',
      () async {
    final titles =
        await LocalCartoonRepository(storeRelease: true).fetchCartoons();
    final normal =
        await LocalCartoonRepository(storeRelease: false).fetchCartoons();
    expect(titles.length, 103);
    expect(titles.map((c) => c.id).toList(),
        normal.map((c) => c.id).toList());
    expect(titles.where(isFreeCartoon).length, 21);
    expect(titles.where(isFreeCartoon).map((c) => c.id).toSet(), basicCartoonIds);
    expect(titles.every((c) => c.source == ContentSource.aparat), isTrue);
    expect(titles.every((c) => titleEligible(c, release: true)), isTrue);
    if (const bool.fromEnvironment('KARTONIYA_REQUIRE_RELEASE_CATALOG')) {
      expect(titles.length, greaterThanOrEqualTo(5),
          reason: 'Release requires a nonempty playable catalog.');
    }
  });
  test(
      'direct catalog fixtures are eligible, original credit retained even for paid title, cinema supports direct',
      () {
    final titles = parseReleaseCatalog(jsonEncode(fixture()));
    expect(titles.length, 5);
    expect(titles.where(isFreeCartoon).single.id, 'fixture_0');
    expect(
        titles
            .skip(1)
            .every((c) => c.firstEpisode.openCredit?.approved == true),
        isTrue);
    for (final c in titles) {
      expect(eligibleEpisodes(c, release: true).single.approvedDirectUri,
          isNotNull);
    }
    final picks = makeProgram(titles, 5, 0);
    expect(picks, isNotEmpty);
    expect(picks.every((p) => p.episode.approvedDirectUri != null), isTrue);
  });
  testWidgets('detail page hides credit, source and license cards',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final title = parseReleaseCatalog(jsonEncode(fixture()))[1];
    Widget host(Widget home) => ProviderScope(
            overrides: [
              sharedPreferencesProvider.overrideWithValue(prefs),
            ],
            child: MaterialApp(
                home: home,
                locale: const Locale('fa', 'IR'),
                supportedLocales: const [Locale('fa', 'IR'), Locale('en')],
                localizationsDelegates: GlobalMaterialLocalizations.delegates,
                theme: AppTheme.lightTheme));
    await tester.pumpWidget(host(CartoonDetailPage(cartoon: title)));
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.textContaining('حقوق و منبع'), findsNothing);
    expect(find.textContaining('مجوز'), findsNothing);
    expect(find.text(title.firstEpisode.openCredit!.sourceUrl), findsNothing);
    expect(find.text(title.firstEpisode.openCredit!.licenseUrl), findsNothing);
    expect(find.text('شروع تماشا'), findsOneWidget);
    expect(find.textContaining('پلاس'), findsNothing);
    expect(find.byType(VideoPlayer), findsNothing);
    expect(tester.takeException(), isNull);
  });

  test('unknown, ambiguous or nonfile media URL blocked', () {
    for (final url in [
      'http://download.blender.org/a.mp4',
      'https://download.blender.org.evil.example/a.mp4',
      'https://user@download.blender.org/a.mp4',
      'https://download.blender.org:444/a.mp4',
      'https://download.blender.org/a.mp4?redirect=x',
      'https://download.blender.org/a.mp4#x',
      'https://download.blender.org/a.html',
      'https://upload.wikimedia.org/%2f/a.mp4',
    ]) {
      expect(directMediaUri(url), isNull, reason: url);
    }
    expect(
        directMediaUri('https://upload.wikimedia.org/test/a.webm'), isNotNull);
  });
  test('every missing or unapproved provenance field fails entire intake', () {
    for (final pair in {
      'creator': '',
      'sourceUrl': 'https://example.com/x',
      'license': 'unknown',
      'licenseUrl': 'https://creativecommons.org/licenses/by-nc/4.0/',
      'rightsEvidenceUrl': 'http://studio.blender.org/x',
      'editorialReview': 'pending',
      'rightsReview': 'pending',
      'reviewedOn': '2020-02-31',
      'changes': 'edited'
    }.entries) {
      final value = fixture();
      (value['titles'][0]['episodes'][0] as Map<String, dynamic>)[pair.key] =
          pair.value;
      expect(
          () => parseReleaseCatalog(jsonEncode(value)), throwsFormatException,
          reason: pair.key);
    }
    final value = fixture();
    value['freeIds'] = [];
    expect(() => parseReleaseCatalog(jsonEncode(value)), throwsFormatException);
  });
}
