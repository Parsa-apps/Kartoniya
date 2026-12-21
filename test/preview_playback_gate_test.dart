import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kartoniya/core/monetization/catalog.dart';
import 'package:kartoniya/data/models/cartoon_model.dart';
import 'package:kartoniya/data/models/content_source.dart';
import 'package:kartoniya/presentation/pages/player_page.dart';
import 'package:kartoniya/presentation/widgets/aparat_player.dart';

void main() {
  testWidgets(
      'preview videos require explicit QA review before WebView, never a math gate',
      (tester) async {
    const episode = EpisodeModel(
      id: 'preview-1',
      title: 'قسمت آزمایشی',
      durationSeconds: 100,
      videoUrl: 'https://www.aparat.com/v/testhash',
      verification: VerificationStatus.preview,
      license: ContentLicense.unknown,
    );
    const cartoon = CartoonModel(
      id: 'pending_001',
      title: 'عنوان آزمایشی',
      description: '',
      category: 'آموزشی',
      duration: 2,
      rating: 0,
      ageRange: '',
      artworkEmoji: '🎬',
      artworkColorValue: 0xff224488,
      episodes: [episode],
      verification: VerificationStatus.preview,
      license: ContentLicense.unknown,
    );
    await tester.pumpWidget(const ProviderScope(
        child: MaterialApp(
      home: PlayerPage(cartoon: cartoon, episode: episode),
    )));
    expect(find.text('این قسمت آزمایشی است'), findsOneWidget);
    expect(find.byType(AparatPlayer), findsNothing);
    expect(find.byType(TextField), findsNothing);
    expect(find.text('بازبینی آزمایشی بدون خرید'), findsOneWidget);
    expect(eligibleEpisodes(cartoon, release: true), isEmpty);
  });
}
