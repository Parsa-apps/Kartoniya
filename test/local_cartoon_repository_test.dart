import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kartoniya/core/monetization/catalog.dart';
import 'package:kartoniya/data/models/content_source.dart';
import 'package:kartoniya/data/repositories/local_cartoon_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  group('LocalCartoonRepository', () {
    test('کاتالوگ دارای شناسه‌های یکتا و قسمت قابل پخش است', () async {
      final cartoons = await LocalCartoonRepository().fetchCartoons();

      expect(cartoons, isNotEmpty);
      expect(cartoons.map((c) => c.id).toSet().length, cartoons.length);
      expect(
        cartoons.every(
          (cartoon) =>
              cartoon.isActive &&
              cartoon.episodes.isNotEmpty &&
              cartoon.activeEpisodes.isNotEmpty &&
              cartoon.episodes.every(
                  (episode) => episode.videoUrl.startsWith('https://')),
        ),
        isTrue,
      );
    });

    test('۱۰۳ کارتون آپاراتی و ۱۱۱ ویدئو همه قابل پخش و بدون برچسب آزمایشی', () async {
      final cartoons =
          await LocalCartoonRepository(storeRelease: false).fetchCartoons();
      expect(cartoons.length, 103);
      expect(cartoons.every((c) => c.isActive), isTrue);
      expect(cartoons.every((c) => c.source == ContentSource.aparat), isTrue);
      expect(cartoons.every((c) => c.verification.isReviewed), isTrue);
      expect(cartoons.every((c) => c.verification.isPlayable), isTrue);
      expect(cartoons.where((c) => c.releaseFree == true).length, 21);
      expect(cartoons.where((c) => c.releaseFree == false).length, 82);
      expect(cartoons.where(isFreeCartoon).map((c) => c.id).toSet(),
          basicCartoonIds);

      final episodes = cartoons.expand((c) => c.episodes).toList();
      expect(episodes.length, 111);
      expect(episodes.map((e) => e.id).toSet().length, 111);
      expect(episodes.map((e) => e.aparatVideoHash).toSet().length, 111);
      expect(episodes.every((e) => e.aparatVideoHash != null), isTrue);
      expect(episodes.every((e) => e.aparatEmbedUri != null), isTrue);
      expect(episodes.every((e) => e.durationSeconds >= 30), isTrue);
      expect(episodes.every((e) => e.description.isNotEmpty), isTrue);
      expect(episodes.every((e) => e.isActive && e.verification.isPlayable),
          isTrue);

      for (final cartoon in cartoons) {
        expect(titleEligible(cartoon, release: false), isTrue, reason: cartoon.id);
        expect(titleEligible(cartoon, release: true), isTrue, reason: cartoon.id);
        expect(eligibleEpisodes(cartoon, release: true).length,
            cartoon.activeEpisodes.length,
            reason: cartoon.id);
        expect(eligibleEpisodes(cartoon, release: false).length,
            cartoon.activeEpisodes.length,
            reason: cartoon.id);
        expect(cartoon.description.trim().isNotEmpty, isTrue);
        for (final forbidden in ['آزمایش', 'مجوز', 'بازبینی', 'حقوق', 'منبع:']) {
          expect(cartoon.description.contains(forbidden), isFalse,
              reason: cartoon.id);
          expect(cartoon.tags.any((t) => t.contains(forbidden)), isFalse,
              reason: '${cartoon.id} tags');
        }
      }
      expect(
        episodes.any((e) =>
            e.videoUrl.contains('example.com') ||
            e.description.contains('منبع:')),
        isFalse,
      );
    });

    test('نسخهٔ فروشگاهی و غیرفروشگاهی دقیقاً کاتالوگ یکسانی دارند', () async {
      final store =
          await LocalCartoonRepository(storeRelease: true).fetchCartoons();
      final normal =
          await LocalCartoonRepository(storeRelease: false).fetchCartoons();
      expect(store.map((c) => c.id).toList(),
          normal.map((c) => c.id).toList());
      expect(store.length, 103);
      for (final cartoon in store) {
        expect(cartoon.source, ContentSource.aparat);
        expect(cartoon.hasAllValidHashes, isTrue);
        expect(titleEligible(cartoon, release: true), isTrue);
        expect(isFreeCartoon(cartoon), basicCartoonIds.contains(cartoon.id));
        expect(cartoon.releaseFree, basicCartoonIds.contains(cartoon.id));
      }
    });

    test('ویرایش مدل، مجوز و وضعیت و رایگان‌بودن را حفظ می‌کند', () async {
      final cartoons =
          await LocalCartoonRepository(storeRelease: false).fetchCartoons();
      final item = cartoons.firstWhere((c) => c.id == 'felak');
      final edited = item.copyWith(title: 'عنوان جدید');
      expect(edited.title, 'عنوان جدید');
      expect(edited.license, item.license);
      expect(edited.verification, item.verification);
      expect(edited.releaseFree, item.releaseFree);
      expect(edited.artworkAsset, item.artworkAsset);
    });

    test('دستهٔ همه در ابتدای فهرست قرار دارد و هیچ دسته‌ای خالی نیست', () async {
      final repo = LocalCartoonRepository();
      final categories = await repo.fetchCategories();
      final cartoons = await repo.fetchCartoons();
      expect(categories.first.id, 'all');
      expect(categories.length, greaterThanOrEqualTo(10));
      for (final category in categories.where((c) => c.id != 'all')) {
        expect(cartoons.any((c) => c.category == category.name), isTrue,
            reason: category.name);
      }
    });

    test('هر ۱۰۳ کارتون پوستر محلی یکتا دارند؛ ۱۰۲ در asset/posters و پوستر قصه‌های شب حفظ شده', () async {
      final cartoons = await LocalCartoonRepository().fetchCartoons();
      final withPoster =
          cartoons.where((c) => c.artworkAsset != null).toList();
      expect(withPoster.length, 103);
      final assets = withPoster.map((c) => c.artworkAsset!).toList();
      expect(assets.toSet().length, 103);
      final bedtime = cartoons.firstWhere((c) => c.id == 'bedtime');
      expect(bedtime.title, 'قصه‌های شب');
      expect(bedtime.artworkAsset, 'asset/images/posters/bedtime.webp');
      for (final asset in assets) {
        if (asset == bedtime.artworkAsset) continue;
        expect(asset.startsWith('asset/posters/'), isTrue, reason: asset);
        expect(asset.endsWith('.webp'), isTrue, reason: asset);
        expect(File(asset).existsSync(), isTrue, reason: asset);
      }
    });
  });
}
