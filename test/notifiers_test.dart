import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kartoniya/domain/cartoon_popularity.dart';
import 'package:kartoniya/core/services/app_haptics.dart';
import 'package:kartoniya/data/providers/cartoons_provider.dart';
import 'package:kartoniya/data/models/child_profile_model.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<ProviderContainer> _container([
  Map<String, Object> initialValues = const {},
]) async {
  SharedPreferences.setMockInitialValues(initialValues);
  final prefs = await SharedPreferences.getInstance();
  final container = ProviderContainer(
    overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
  );
  addTearDown(container.dispose);
  return container;
}

void main() {
  group('FavoritesNotifier', () {
    test('toggle افزودن/حذف را ذخیره می‌کند', () async {
      final container = await _container();
      final notifier = container.read(favoritesProvider.notifier);

      notifier.toggle('felak');
      expect(container.read(favoritesProvider), {'felak'});

      notifier.toggle('felak');
      expect(container.read(favoritesProvider), isEmpty);
      await Future<void>.delayed(Duration.zero);
    });

    test('pruneTo شناسه‌های نامعتبر را دور می‌ریزد', () async {
      final container = await _container({
        'favorite_cartoon_ids': <String>['felak', 'ghost'],
      });
      expect(container.read(favoritesProvider), {'felak', 'ghost'});

      container.read(favoritesProvider.notifier).pruneTo({'felak', 'alefba'});
      expect(container.read(favoritesProvider), {'felak'});
      await Future<void>.delayed(Duration.zero);
    });

    test('pruneTo بدون تغییر، نوشتن مجدد نمی‌کند', () async {
      final container = await _container({
        'favorite_cartoon_ids': <String>['felak'],
      });
      final before = container.read(favoritesProvider);
      container.read(favoritesProvider.notifier).pruneTo({'felak'});
      expect(identical(container.read(favoritesProvider), before), isTrue);
    });
  });

  group('WatchHistoryNotifier', () {
    test('درصد کم ذخیره و صد درصد پاک می‌شود', () async {
      final container = await _container();
      final notifier = container.read(watchHistoryProvider.notifier);

      notifier.saveProgress('e1', .005);
      expect(container.read(watchHistoryProvider), isEmpty);

      notifier.saveProgress('e1', .3);
      expect(container.read(watchHistoryProvider)['e1'], .3);

      notifier.saveProgress('e1', 1.0);
      expect(container.read(watchHistoryProvider), isEmpty);
      await Future<void>.delayed(Duration.zero);
    });

    test('pruneTo فقط شناسه‌های معتبر را نگه می‌دارد', () async {
      final container = await _container({
        'watch_progress': '{"felak-1":0.4,"ghost-1":0.9}',
      });
      final history = container.read(watchHistoryProvider);
      expect(history.keys, containsAll(['felak-1', 'ghost-1']));

      container
          .read(watchHistoryProvider.notifier)
          .pruneTo({'felak-1', 'felak-2'});
      expect(container.read(watchHistoryProvider).keys, ['felak-1']);
    });
  });

  group('ChildProfileNotifier', () {
    test('نام و سن کودک ذخیره و ایندکس آواتار در بازه نگه داشته می‌شود',
        () async {
      final container = await _container();
      final notifier = container.read(childProfileProvider.notifier);

      await notifier.updateProfile(
        name: '  آرش  ',
        ageYears: 8,
        avatarIndex: 4,
      );
      expect(container.read(childProfileProvider).name, 'آرش');
      expect(container.read(childProfileProvider).ageYears, 8);

      await notifier.setAvatar(99);
      expect(
        container.read(childProfileProvider).avatarIndex,
        lessThan(ChildProfileModel.avatars.length),
      );
      expect(container.read(childProfileProvider).ageYears, 8);
    });
  });

  group('Theme / Haptics', () {
    test('تم از SharedPreferences خوانده و ذخیره می‌شود', () async {
      final container = await _container({'theme_mode': 'dark'});

      expect(container.read(themeModeProvider), ThemeMode.dark);

      await container.read(themeModeProvider.notifier).setMode(ThemeMode.light);
      expect(container.read(themeModeProvider), ThemeMode.light);
    });

    test('تنظیم هپتیک همهٔ تعامل‌های رابط را همگام می‌کند', () async {
      addTearDown(() => AppHaptics.setEnabled(true));
      final container = await _container({'haptics_enabled': false});

      expect(container.read(hapticsProvider), isFalse);
      expect(AppHaptics.enabled, isFalse);

      await container.read(hapticsProvider.notifier).setEnabled(true);
      expect(container.read(hapticsProvider), isTrue);
      expect(AppHaptics.enabled, isTrue);
    });
  });

  group('Recent Aparat episodes', () {
    test('records in most-recent order, prunes missing, persists and clears',
        () async {
      final container = await _container();
      final notifier = container.read(recentAparatEpisodesProvider.notifier);
      notifier.record('felak-1');
      notifier.record('felak-2');
      notifier.record('felak-1');
      notifier.record('missing-id');
      expect(container.read(recentAparatEpisodesProvider),
          ['missing-id', 'felak-1', 'felak-2']);
      final entries = await container.read(recentAparatEntriesProvider.future);
      expect(entries.map((e) => e.episode.id), ['felak-1', 'felak-2']);
      notifier.pruneTo({'felak-1'});
      expect(container.read(recentAparatEpisodesProvider), ['felak-1']);
      expect(container.read(appPreferencesProvider).recentAparatEpisodeIds,
          ['felak-1']);
      await notifier.clear();
      expect(container.read(recentAparatEpisodesProvider), isEmpty);
      expect(container.read(appPreferencesProvider).recentAparatEpisodeIds,
          isEmpty);
    });

    test('history is bounded to twelve unique entries', () async {
      final container = await _container();
      final notifier = container.read(recentAparatEpisodesProvider.notifier);
      for (var i = 0; i < 20; i++) {
        notifier.record('episode-$i');
      }
      expect(container.read(recentAparatEpisodesProvider).length, 12);
      expect(container.read(recentAparatEpisodesProvider).first, 'episode-19');
    });
  });

  group('جست‌وجو و فیلتر', () {
    test('حروف عربی و فارسی یک نتیجه می‌دهند', () async {
      final container = await _container();
      container.read(searchQueryProvider.notifier).state = 'ماجراجوي';
      final results = await container.read(searchResultsProvider.future);
      expect(results.map((c) => c.id), contains('felak'));
    });

    test('جست‌وجو عنوان قسمت و واژه‌های جابه‌جا را پیدا می‌کند', () async {
      final container = await _container();
      container.read(searchQueryProvider.notifier).state = 'مارمولک اسکار';
      final results = await container.read(searchResultsProvider.future);
      expect(results.map((c) => c.id), contains('felak'));
    });

    test('مرت‌سازی بر اساس مرتبط‌بودن و امتیاز', () async {
      final container = await _container();
      container.read(searchQueryProvider.notifier).state = 'آموزشی';
      final results = await container.read(searchResultsProvider.future);
      expect(results.length, greaterThanOrEqualTo(2));
      // هر دو آموزشی‌اند و کارتونی با امتیاز بالاتر اول است.
      for (var i = 1; i < results.length; i++) {
        final a = searchRelevanceScore(results[i - 1], 'آموزشی');
        final b = searchRelevanceScore(results[i], 'آموزشی');
        expect(a, lessThanOrEqualTo(b));
        if (a == b) {
          expect(comparePopularity(results[i - 1], results[i]),
              lessThanOrEqualTo(0));
        }
      }
    });

    test('continueWatching فقط قسمت‌های معتبر و نیمه‌تمام را نشان می‌دهد',
        () async {
      final container = await _container({
        'watch_progress': '{"felak-1":0.5,"felak-99":0.5,"math-1":0.999}',
      });
      final entries = await container.read(continueWatchingProvider.future);
      expect(entries.map((e) => e.episode.id), ['felak-1']);
    });
  });
}
