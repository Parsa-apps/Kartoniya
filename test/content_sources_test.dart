import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kartoniya/data/providers/cartoons_provider.dart';
import 'package:kartoniya/data/repositories/local_cartoon_repository.dart';
import 'package:kartoniya/presentation/pages/content_sources_page.dart';

void main() {
  test('every catalog episode retains its canonical source address', () async {
    final titles = await LocalCartoonRepository().fetchCartoons();
    final episodes = titles.expand((title) => title.activeEpisodes).toList();
    expect(episodes, hasLength(111));
    expect(episodes.every((episode) => episode.hasValidAparatHash), isTrue);
    expect(episodes.map((episode) => episode.videoUrl).toSet(), hasLength(111));
    expect(
      episodes.where((episode) => episode.sourcePublisher?.isNotEmpty == true).length,
      greaterThanOrEqualTo(108),
    );
  });

  testWidgets('source page displays original link and correct context',
      (tester) async {
    final titles = await LocalCartoonRepository().fetchCartoons();
    final first = titles.first;
    await tester.pumpWidget(ProviderScope(
      overrides: [cartoonsProvider.overrideWith((ref) async => [first])],
      child: const MaterialApp(home: ContentSourcesPage()),
    ));
    await tester.pumpAndSettle();
    expect(find.text('منابع ویدیوها'), findsOneWidget);
    expect(find.text(first.episodes.first.videoUrl), findsOneWidget);
    expect(find.text('بارگذار: ${first.episodes.first.sourcePublisher}'),
        findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
