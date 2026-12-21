import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kartoniya/data/models/cartoon_model.dart';
import 'package:kartoniya/data/models/content_source.dart';
import 'package:kartoniya/presentation/pages/player_page.dart';
import 'package:kartoniya/presentation/widgets/aparat_player.dart';

void main() {
  testWidgets('preview videos require a parental decision before WebView',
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
      id: 'preview',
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
    await tester.pumpWidget(const MaterialApp(
      home: PlayerPage(cartoon: cartoon, episode: episode),
    ));
    expect(find.text('این قسمت آزمایشی است'), findsOneWidget);
    expect(find.byType(AparatPlayer), findsNothing);
    await tester.tap(find.text('ادامه با تأیید والدین'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('انصراف'), findsOneWidget);
    await tester.tap(find.text('انصراف'));
    await tester.pumpAndSettle();
    expect(find.byType(AparatPlayer), findsNothing);
    expect(find.text('این قسمت آزمایشی است'), findsOneWidget);
  });
}
