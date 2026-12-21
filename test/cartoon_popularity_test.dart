import 'package:flutter_test/flutter_test.dart';
import 'package:kartoniya/data/models/content_source.dart';
import 'package:kartoniya/data/repositories/local_cartoon_repository.dart';
import 'package:kartoniya/domain/cartoon_popularity.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
      'editorial choices are 1–3; remaining titles ranked by verified public view counts',
      () async {
    final qa =
        await LocalCartoonRepository(storeRelease: false).fetchCartoons();
    final ranked = rankedCartoons(qa.reversed);
    expect(ranked.length, 103);
    expect(ranked.take(3).map((c) => c.id), pinnedCartoons);
    expect(
        ranked.take(3).every((c) =>
            c.verification == VerificationStatus.preview &&
            c.license == ContentLicense.unknown),
        isTrue);
    expect(ranked.every((c) => publicViews(c) != null), isTrue);
    for (var i = 4; i < ranked.length; i++) {
      expect(publicViews(ranked[i - 1])!,
          greaterThanOrEqualTo(publicViews(ranked[i])!));
    }
    final store = rankedCartoons(
        await LocalCartoonRepository(storeRelease: true).fetchCartoons());
    expect(store.every((c) => c.releaseFree != null), isTrue);
    expect(store.any((c) => pinnedCartoons.contains(c.id)), isFalse);
    expect(store.every((c) => c.verification.isReviewed), isTrue);
  });
}
