// ignore_for_file: unused_import, unused_local_variable, unused_field, prefer_final_fields, dangling_library_doc_comments, deprecated_member_use, curly_braces_in_flow_control_structures, prefer_const_constructors, prefer_const_literals_to_create_immutables, prefer_const_declarations, unnecessary_null_comparison, invalid_constant, undefined_method, missing_required_argument, undefined_named_parameter
import 'package:flutter_test/flutter_test.dart';
import 'package:kartoniya/data/repositories/local_cartoon_repository.dart';
import 'package:kartoniya/data/models/content_source.dart';

void main() {
  group('LocalCartoonRepository', () {
    test('کاتالوگ دارای شناسه‌های یکتا و قسمت قابل پخش است', () async {
      final repository = LocalCartoonRepository();
      final cartoons = await repository.fetchCartoons();

      expect(cartoons, isNotEmpty);
      expect(cartoons.map((item) => item.id).toSet().length, cartoons.length);
      expect(
        cartoons.every(
          (cartoon) =>
              cartoon.episodes.isNotEmpty &&
              cartoon.episodes
                  .every((episode) => episode.videoUrl.startsWith('https://')),
        ),
        isTrue,
      );
    });

    test('۱۰۳ کارت و ۱۱۱ ویدئو با تفکیک محتوای تأییدشده و آزمایشی', () async {
      final cartoons =
          await LocalCartoonRepository(storeRelease: false).fetchCartoons();
      expect(cartoons.length, 103);
      final verified =
          cartoons.where((c) => c.verification.isReviewed).toList();
      final previews = cartoons
          .where((c) => c.verification == VerificationStatus.preview)
          .toList();
      expect(verified.length, 8);
      expect(previews.length, 95);
      expect(verified.every((c) => c.episodes.length == 2), isTrue);
      final episodes = cartoons.expand((c) => c.episodes).toList();
      expect(episodes.length, 111);
      expect(episodes.map((e) => e.id).toSet().length, 111);
      expect(episodes.map((e) => e.aparatVideoHash).toSet().length, 111);
      expect(episodes.every((e) => e.aparatEmbedUri != null), isTrue);
      expect(episodes.every((e) => e.durationSeconds >= 30), isTrue);
      expect(episodes.every((e) => e.description.isNotEmpty), isTrue);
      expect(episodes.every((e) => e.isActive && e.verification.isPlayable),
          isTrue);
      expect(episodes.any((e) => e.description.contains('منبع:')), isFalse);
      expect(episodes.any((e) => e.videoUrl.contains('example.com')), isFalse);
      expect(
          previews.every((c) =>
              c.isActive &&
              c.verification.isPlayable &&
              c.license == ContentLicense.unknown &&
              c.source == ContentSource.aparat &&
              c.rating == 0 &&
              c.ageRange.isEmpty &&
              !c.isFeatured &&
              c.episodes.length == 1 &&
              c.firstEpisode.license == ContentLicense.unknown &&
              c.firstEpisode.verification == VerificationStatus.preview),
          isTrue);
      expect(previews.map((c) => c.id).toSet(), {
        'paw_patrol',
        'super_why',
        'minions',
        for (var n = 1; n <= 92; n++) 'pending_${n.toString().padLeft(3, '0')}',
      });
    });

    test('ساخت فروشگاهی محتوای بدون بازبینی و مجوز را حذف می‌کند', () async {
      final approved =
          await LocalCartoonRepository(storeRelease: true).fetchCartoons();
      expect(approved.length, 8);
      expect(approved.expand((c) => c.episodes).length, 16);
      expect(
          approved.every((c) =>
              c.verification.isReviewed &&
              c.license == ContentLicense.licensed &&
              c.episodes.every((e) =>
                  e.verification.isReviewed &&
                  e.license == ContentLicense.licensed)),
          isTrue);
    });

    test('ویرایش مدل، مجوز نامشخص آزمایشی را حفظ می‌کند', () async {
      final cartoons =
          await LocalCartoonRepository(storeRelease: false).fetchCartoons();
      final preview = cartoons
          .firstWhere((c) => c.verification == VerificationStatus.preview);
      expect(preview.copyWith(title: 'عنوان جدید').license,
          ContentLicense.unknown);
    });

    test('دستهٔ همه در ابتدای فهرست قرار دارد', () async {
      final categories = await LocalCartoonRepository().fetchCategories();
      expect(categories.first.id, 'all');
    });

    test('کارتون‌های تأییدشده تصویر پوستر محلی یکتا دارند', () async {
      final cartoons = await LocalCartoonRepository().fetchCartoons();
      final verified =
          cartoons.where((c) => c.verification.isReviewed).toList();
      final assets = verified.map((c) => c.artworkAsset).toList();
      expect(assets.every((a) => a != null), isTrue);
      expect(assets.toSet().length, verified.length);
      expect(
        assets.every((a) =>
            a!.startsWith('asset/images/posters/') && a.endsWith('.webp')),
        isTrue,
      );
    });

    test('ظرفیت کامل: تعداد واقعی و وضعیت داخلی گزارش‌پذیر است', () async {
      final repo = LocalCartoonRepository();
      final all = await repo.fetchCartoons();
      final cats = await repo.fetchCategories();
      // گزارش فنی داخلی: منبع و وضعیت تأیید باید قابل دسترس باشد
      expect(all.every((c) => c.source != null), isTrue);
      expect(all.every((c) => c.verification != null), isTrue);
      expect(cats.length, greaterThanOrEqualTo(10)); // دسته‌های جدید اضافه شده
      expect(cats.first.id, 'all');
    });
  });
}
