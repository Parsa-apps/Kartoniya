import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/services/app_haptics.dart';
import 'core/services/app_preferences.dart';
import 'core/theme/app_motion.dart';
import 'core/theme/app_theme.dart';
import 'data/models/cartoon_model.dart';
import 'data/models/game_model.dart';
import 'data/providers/cartoons_provider.dart';
import 'data/providers/games_provider.dart';
import 'presentation/pages/splash_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final preferences = await SharedPreferences.getInstance();
  final appPreferences = AppPreferences(preferences);
  await appPreferences.clearLegacyParentName();
  AppHaptics.setEnabled(appPreferences.hapticsEnabled);

  await SystemChrome.setPreferredOrientations(const [
    DeviceOrientation.portraitUp,
  ]);
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);

  runApp(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(preferences),
      ],
      child: const KartoniyaApp(),
    ),
  );
}

/// نقطهٔ ورود اپ؛ تم، RTL، MotionScope و providerهای سراسری تنها در این
/// لایه تنظیم می‌شوند.
class KartoniyaApp extends ConsumerStatefulWidget {
  const KartoniyaApp({super.key});

  @override
  ConsumerState<KartoniyaApp> createState() => _KartoniyaAppState();
}

class _KartoniyaAppState extends ConsumerState<KartoniyaApp> {
  void _syncLocalData(List<CartoonModel>? cartoons) {
    if (cartoons == null) return;
    final cartoonIds = cartoons.map((cartoon) => cartoon.id).toSet();
    final episodeIds = {
      for (final cartoon in cartoons)
        for (final episode in cartoon.episodes) episode.id,
    };
    ref.read(favoritesProvider.notifier).pruneTo(cartoonIds);
    ref.read(watchHistoryProvider.notifier).pruneTo(episodeIds);
    ref.read(recentAparatEpisodesProvider.notifier).pruneTo(episodeIds);
  }

  void _syncGameData(List<GameModel>? games) {
    if (games == null) return;
    final gameIds = games.map((g) => g.id).toSet();
    ref.read(favoriteGamesProvider.notifier).pruneTo(gameIds);
    ref.read(recentGamesProvider.notifier).pruneTo(gameIds);
  }

  @override
  Widget build(BuildContext context) {
    final themeMode = ref.watch(themeModeProvider);
    // هم‌سازی داده‌های محلی با کاتالوگ: شناسه‌های نامعتبر (محتوای حذف‌شده)
    // نباید در شمارنده‌ها یا فهرست‌ها باقی بمانند.
    // valueOrNull: در حالت AsyncError دسترسی به .value همان خطا را دوباره
    // پرتاب می‌کند و build کرش می‌کرد؛ خطای کاتالوگ فقط در مقصد نمایش داده
    // می‌شود و هم‌سازی دادهٔ محلی بی‌خطر رد می‌شود.
    ref.listen(cartoonsProvider, (_, next) {
      _syncLocalData(next.valueOrNull);
    });
    ref.listen(gamesProvider, (_, next) {
      _syncGameData(next.valueOrNull);
    });
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'کارتونیا',
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: themeMode,
      locale: const Locale('fa', 'IR'),
      supportedLocales: const [Locale('fa', 'IR'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: const SplashPage(),
      builder: (context, child) {
        final brightness = Theme.of(context).brightness;
        final systemReduceMotion =
            MediaQuery.maybeOf(context)?.disableAnimations ?? false;
        // فقط تنظیم دسترس‌پذیری سیستم بر حرکت اثر می‌گذارد. نسخهٔ ایستا برای
        // کنترلرهایی است که هنگام initState به InheritedWidget دسترسی ندارند.
        MotionScope.applyGlobal(systemReduce: systemReduceMotion);
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: brightness == Brightness.dark
              ? SystemUiOverlayStyle.light
              : SystemUiOverlayStyle.dark,
          child: Directionality(
            textDirection: TextDirection.rtl,
            child: AppLifecycleTickerMode(
              child: MotionScope(
                info: MotionInfo(reduced: systemReduceMotion),
                child: child ?? const SizedBox.shrink(),
              ),
            ),
          ),
        );
      },
    );
  }
}
