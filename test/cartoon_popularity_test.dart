import 'package:flutter_test/flutter_test.dart';
import 'package:kartoniya/data/models/content_source.dart';
import 'package:kartoniya/data/repositories/local_cartoon_repository.dart';
import 'package:kartoniya/domain/cartoon_popularity.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
      'editorial choices are 1–3; remaining titles ranked by public Aparat view counts',
      () async {
    final all = await LocalCartoonRepository(storeRelease: false).fetchCartoons();
    final ranked = rankedCartoons(all.reversed);
    expect(ranked.length, 103);
    expect(ranked.take(3).map((c) => c.id), pinnedCartoons);
    expect(
      ranked.every((c) =>
          c.verification.isReviewed && c.source == ContentSource.aparat),
      isTrue,
    );
    expect(ranked.every((c) => publicViews(c) != null), isTrue);
    for (var i = 4; i < ranked.length; i++) {
      expect(publicViews(ranked[i - 1])!,
          greaterThanOrEqualTo(publicViews(ranked[i])!));
    }
    final store = await LocalCartoonRepository(storeRelease: true).fetchCartoons();
    expect(store.map((c) => c.id).toSet(), all.map((c) => c.id).toSet());
    expect(store.where((c) => c.releaseFree == true).length, 21);
    expect(store.where((c) => c.releaseFree == false).length, 82);
    expect(store.every((c) => c.verification.isReviewed), isTrue);
  });
}
