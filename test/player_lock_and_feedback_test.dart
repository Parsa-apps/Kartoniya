import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kartoniya/data/models/cartoon_model.dart';
import 'package:kartoniya/data/providers/cartoons_provider.dart';
import 'package:kartoniya/presentation/widgets/aparat_player.dart';
import 'package:kartoniya/presentation/widgets/player_brand_overlay.dart';
import 'package:kartoniya/presentation/widgets/player_feedback_bar.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _ep1 = EpisodeModel(
  id: 'ep1',
  title: 'قسمت یک',
  durationSeconds: 120,
  videoUrl: 'https://www.aparat.com/v/invalid!one',
);

const _ep2 = EpisodeModel(
  id: 'ep2',
  title: 'قسمت دو',
  durationSeconds: 120,
  videoUrl: 'https://www.aparat.com/v/invalid!two',
);

const _cartoon = CartoonModel(
  id: 'cartoon_sample',
  title: 'کارتون پاندای فندقی',
  description: 'تست پخش',
  category: 'سرگرمی',
  duration: 4,
  rating: 4,
  ageRange: '۳ تا ۶',
  artworkEmoji: '🐼',
  artworkColorValue: 0xFF123456,
  episodes: [_ep1, _ep2],
);

const _faDigits = <String, String>{
  '۰': '0', '۱': '1', '۲': '2', '۳': '3', '۴': '4',
  '۵': '5', '۶': '6', '۷': '7', '۸': '8', '۹': '9',
};

Widget _wrap(Widget home, SharedPreferences prefs) => ProviderScope(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      child: MaterialApp(
        locale: const Locale('fa', 'IR'),
        supportedLocales: const [Locale('fa', 'IR'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: home,
      ),
    );

Future<void> _step(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 220));
  await tester.pump(const Duration(milliseconds: 220));
}

int _promptAnswer(WidgetTester tester) {
  final prompts = tester
      .widgetList<Text>(find.byType(Text))
      .map((w) => w.data)
      .whereType<String>()
      .where((t) => t.contains('×') && t.contains('؟'))
      .toList();
  expect(prompts, hasLength(1));
  final match = RegExp(r'([۰-۹]+)\s*×\s*([۰-۹]+)').firstMatch(prompts.single);
  expect(match, isNotNull);
  int toInt(String s) =>
      int.parse(s.split('').map((ch) => _faDigits[ch] ?? ch).join());
  return toInt(match!.group(1)!) * toInt(match.group(2)!);
}

void main() {
  testWidgets('پخش فقط دکمهٔ قلب علاقه‌مندی دارد و لایک و ستاره ندارد',
      (tester) async {
    tester.view.physicalSize = const Size(640, 360);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();

    await tester.pumpWidget(_wrap(
      AparatPlayer(
        cartoon: _cartoon,
        initialEpisode: _ep1,
        onEpisodeOpened: (_) {},
      ),
      prefs,
    ));
    await _step(tester);

    expect(find.byType(PlayerBrandOverlay), findsNothing);
    expect(find.byType(PlayerFeedbackBar), findsOneWidget);
    expect(find.byTooltip('قفل صفحه برای کودک'), findsOneWidget);

    // نوار بازخورد کاملاً بیرون و بعد از کادر ویدیو قرار گرفته است.
    final videoBottom = tester.getBottomLeft(find.byType(AspectRatio)).dy;
    final barTop = tester.getTopLeft(find.byType(PlayerFeedbackBar)).dy;
    expect(barTop, greaterThanOrEqualTo(videoBottom));

    // فقط قلب وجود دارد؛ لایک/دیس‌لایک و ستاره حذف شده‌اند.
    expect(find.byIcon(Icons.thumb_up_rounded), findsNothing);
    expect(find.byIcon(Icons.thumb_down_rounded), findsNothing);
    expect(find.byIcon(Icons.star_rounded), findsNothing);
    expect(find.byIcon(Icons.star_border_rounded), findsNothing);

    expect(find.byIcon(Icons.favorite_border_rounded), findsOneWidget);
    await tester.tap(
      find.byKey(const ValueKey<String>('player_favorite_only_button')),
    );
    await _step(tester);
    expect(find.byIcon(Icons.favorite_rounded), findsOneWidget);

    final container =
        ProviderScope.containerOf(
      tester.element(find.byType(PlayerFeedbackBar)),
      listen: false,
    );
    expect(container.read(favoritesProvider), contains(_cartoon.id));
    expect(prefs.getStringList('favorite_cartoon_ids'), contains(_cartoon.id));

    // دوباره لمس = حذف از علاقه‌مندی‌ها.
    await tester.tap(
      find.byKey(const ValueKey<String>('player_favorite_only_button')),
    );
    await _step(tester);
    expect(find.byIcon(Icons.favorite_border_rounded), findsOneWidget);
    expect(container.read(favoritesProvider), isNot(contains(_cartoon.id)));

    expect(tester.takeException(), isNull);
  });

  testWidgets('قفل صفحه لمس‌های کودک را کاملاً بی‌اثر می‌کند و با ریاضی باز می‌شود',
      (tester) async {
    tester.view.physicalSize = const Size(640, 360);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();

    await tester.pumpWidget(_wrap(Builder(
      builder: (ctx) => Scaffold(
        body: Center(
          child: ElevatedButton(
            onPressed: () => Navigator.of(ctx).push(MaterialPageRoute<void>(
              builder: (_) => AparatPlayer(
                cartoon: _cartoon,
                initialEpisode: _ep1,
                onEpisodeOpened: (_) {},
              ),
            )),
            child: const Text('رفتن به پخش'),
          ),
        ),
      ),
    ), prefs));

    await tester.tap(find.text('رفتن به پخش'));
    await _step(tester);
    expect(find.byType(AparatPlayer), findsOneWidget);

    await tester.tap(find.byTooltip('قفل صفحه برای کودک'));
    await _step(tester);

    expect(
      tester.widget<PlayerFeedbackBar>(find.byType(PlayerFeedbackBar)).enabled,
      isFalse,
    );

    // لمس‌های تصادفی روی خود تصویر ویدیو پنجره‌ای باز نمی‌کنند و هیچ تغییری نمی‌دهند.
    await tester.tapAt(const Offset(320, 150));
    await tester.tapAt(const Offset(150, 170));
    await tester.tapAt(const Offset(480, 140));
    await _step(tester);
    expect(find.text('فقط برای والدین'), findsNothing);

    // در حالت قفل لمس قلب هم تغییری ایجاد نمی‌کند و قسمت‌ها هم عوض نمی‌شوند.
    final heartKey =
        find.byKey(const ValueKey<String>('player_favorite_only_button'));
    await tester.tap(heartKey, warnIfMissed: false);
    await tester.tap(find.text('قسمت دو'), warnIfMissed: false);
    await _step(tester);
    expect(find.byIcon(Icons.favorite_rounded), findsNothing);
    expect(find.byIcon(Icons.favorite_border_rounded), findsOneWidget);
    expect(tester.widget<ChoiceChip>(find.byType(ChoiceChip).at(0)).selected, isTrue);
    expect(tester.widget<ChoiceChip>(find.byType(ChoiceChip).at(1)).selected, isFalse);

    // بازگشت با دکمه و با سیستم (PopScope) هم مسدود است.
    await tester.tap(find.byTooltip('بستن پخش‌کننده'), warnIfMissed: false);
    await _step(tester);
    expect(find.byType(AparatPlayer), findsOneWidget);

    final nav = tester.state<NavigatorState>(find.byType(Navigator).first);
    await nav.maybePop();
    await _step(tester);
    expect(find.byType(AparatPlayer), findsOneWidget);

    // باز کردن قفل فقط با دکمهٔ قفل و پاسخ درست به پرسش ریاضی فارسی.
    await tester.tap(find.byTooltip('باز کردن قفل والدین'));
    await _step(tester);
    expect(find.text('فقط برای والدین'), findsOneWidget);

    final firstAnswer = _promptAnswer(tester);
    final optionFinder = find.byWidgetPredicate((w) {
      final k = w.key;
      return k is ValueKey<String> &&
          k.value.startsWith('parental_option_');
    });
    expect(optionFinder, findsNWidgets(4));

    final wrongButton = tester
        .widgetList(optionFinder)
        .map((w) =>
            (w.key! as ValueKey<String>).value.split('_').last)
        .map(int.parse)
        .firstWhere((v) => v != firstAnswer);
    await tester.tap(find.byKey(ValueKey<String>('parental_option_$wrongButton')));
    await _step(tester);
    expect(find.text('فقط برای والدین'), findsOneWidget);
    expect(
      tester.widget<PlayerFeedbackBar>(find.byType(PlayerFeedbackBar)).enabled,
      isFalse,
    );

    final rightAnswer = _promptAnswer(tester);
    await tester.tap(find.byKey(ValueKey<String>('parental_option_$rightAnswer')));
    await _step(tester);

    expect(find.text('فقط برای والدین'), findsNothing);
    expect(
      tester.widget<PlayerFeedbackBar>(find.byType(PlayerFeedbackBar)).enabled,
      isTrue,
    );

    // بعد از باز شدن قفل، قسمت‌ها دوباره انتخاب می‌شوند و قلب هم کار می‌کند.
    await tester.tap(find.text('قسمت دو'));
    await _step(tester);
    expect(tester.widget<ChoiceChip>(find.byType(ChoiceChip).at(1)).selected, isTrue);

    await tester.tap(heartKey);
    await _step(tester);
    expect(find.byIcon(Icons.favorite_rounded), findsOneWidget);

    expect(tester.takeException(), isNull);
  });
}
