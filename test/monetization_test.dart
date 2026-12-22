import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kartoniya/core/monetization/billing_gateway.dart';
import 'package:kartoniya/core/monetization/catalog.dart';
import 'package:kartoniya/core/monetization/monetization_provider.dart';
import 'package:kartoniya/core/theme/app_theme.dart';
import 'package:kartoniya/data/models/game_model.dart';
import 'package:kartoniya/data/repositories/local_cartoon_repository.dart';
import 'package:kartoniya/presentation/pages/player_page.dart';
import 'package:kartoniya/presentation/widgets/aparat_player.dart';
import 'package:kartoniya/data/providers/cartoons_provider.dart';
import 'package:kartoniya/data/providers/games_provider.dart';
import 'package:kartoniya/data/repositories/local_game_repository.dart';
import 'package:kartoniya/presentation/pages/game_detail_page.dart';
import 'package:kartoniya/core/services/app_preferences.dart';
import 'package:shared_preferences/shared_preferences.dart';

class TestGateway implements BillingGateway {
  bool configured = true,
      failQuery = false,
      invalidGrant = false,
      cancelled = false;
  VerifiedSnapshot cached = const VerifiedSnapshot();
  VerifiedSnapshot approved =
      const VerifiedSnapshot(purchasableIds: {'kartoniya_plus_lifetime'});
  int configurationCalls = 0,
      purchaseCalls = 0,
      verifyCalls = 0,
      inventoryCalls = 0,
      manageCalls = 0;
  List<StoreReceipt> receipts = [];
  static const sample = StoreReceipt(
      productId: 'kartoniya_plus_lifetime',
      token: 'test-only',
      originalJson: '{"testFixture":true}',
      signature: 'test-only',
      kind: PlusProductKind.offlinePack);
  @override
  Future<BillingConfiguration?> configuration() async {
    configurationCalls++;
    return configured
        ? BillingConfiguration(
            store: StoreKind.myket,
            installationId: 'test-fixture',
            endpoint: Uri.parse('https://example.invalid/verify'))
        : null;
  }

  @override
  Future<VerifiedSnapshot> cachedPacks() async => cached;
  @override
  Future<List<StoreOffer>> offers() async => const [
        StoreOffer(
            product: PlusProduct.lifetime, formattedPrice: '۱۲۳٬۰۰۰ ریال'),
      ];
  @override
  Future<List<StoreReceipt>> inventory() async {
    inventoryCalls++;
    if (failQuery) throw StateError('offline');
    return receipts;
  }

  @override
  Future<CheckoutResult> purchase(PlusProduct product) async {
    purchaseCalls++;
    if (cancelled) return const CheckoutResult(CheckoutResultKind.cancelled);
    receipts = [sample];
    return const CheckoutResult(CheckoutResultKind.completed, sample);
  }

  @override
  Future<VerifiedSnapshot> acceptSignedGrant(String token) async {
    verifyCalls++;
    if (invalidGrant) throw StateError('bad signature');
    return approved;
  }

  @override
  Future<void> openStoreAccount() async {
    manageCalls++;
  }
}

class TestServer implements EntitlementServer {
  List<StoreReceipt> last = [];
  bool fail = false;
  @override
  Future<String> verify(
      BillingConfiguration config, List<StoreReceipt> receipts) async {
    last = receipts;
    if (fail) throw StateError('verification rejected');
    return 'fixture-only-signed-token';
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late List<GameModel> games;
  setUpAll(() async {
    games = await LocalGameRepository().fetchGames();
  });
  GameModel gameIn(OfflinePack pack) =>
      games.firstWhere((g) => packForGame(g) == pack);
  MonetizationController controller(TestGateway gateway, TestServer server,
          {bool enabled = true}) =>
      MonetizationController(
          enabled: enabled, gateway: gateway, server: server);

  test(
      'free tier balanced across all 15 categories; catalog has no invalid ids',
      () {
    final ids = games.map((g) => g.id).toSet();
    expect(ids.containsAll(basicGameIds), isTrue);
    expect(basicGameIds.length, 20);
    final free = games.where((g) => packForGame(g) == null).toList();
    expect(free.map((g) => g.category).toSet(), GameCategory.values.toSet());
    expect(PlusProduct.all.map((p) => p.id).toSet().length, 1);
    expect(games.where((g) => packForGame(g) != null).length,
        100 - basicGameIds.length);
  });
  test('QA keeps all 100 games free and never contacts billing gateway',
      () async {
    final gw = TestGateway(),
        server = TestServer(),
        m = controller(gw, server, enabled: false);
    addTearDown(m.dispose);
    await m.initialize();
    expect(games.where(m.state.canPlay).length, basicGameIds.length);
    await m.setPreviewUnlocked(true);
    expect(games.every(m.state.canPlay), isTrue);
    expect(m.state.phase, BillingPhase.preview);
    expect(gw.configurationCalls, 0);
    expect(gw.purchaseCalls, 0);
  });
  test('explicit paid build with unavailable native config fails closed',
      () async {
    final gw = TestGateway()..configured = false;
    final m = controller(gw, TestServer());
    addTearDown(m.dispose);
    await m.initialize();
    expect(m.state.phase, BillingPhase.unavailable);
    expect(games.where(m.state.canPlay).length, basicGameIds.length);
    expect(m.state.checkoutAllowed, isFalse);
  });
  test('offline preserves permanent verified purchase, all 100 playable',
      () async {
    final gw = TestGateway()
      ..cached = const VerifiedSnapshot(
          packIds: {'kartoniya_plus_lifetime'},
          plusValidFor: Duration(hours: 5))
      ..failQuery = true;
    final m = controller(gw, TestServer());
    addTearDown(m.dispose);
    await m.initialize();
    expect(m.state.canPlay(gameIn(OfflinePack.lifetime)), isTrue);
    expect(games.every(m.state.canPlay), isTrue);
    expect(m.state.plusActive, isTrue);
    expect(m.state.checkoutAllowed, isFalse);
  });
  test('only lifetime SKU can be purchased; obsolete and unknown rejected',
      () async {
    final gw = TestGateway();
    final m = controller(gw, TestServer());
    addTearDown(m.dispose);
    await m.initialize();
    expect(m.state.purchasableIds, {'kartoniya_plus_lifetime'});
    expect(m.state.offers.first.formattedPrice, '۱۲۳٬۰۰۰ ریال');
    await m.buy('kartoniya_plus_monthly');
    await m.buy('unknown');
    expect(gw.purchaseCalls, 0);
  });
  test('buy result alone is not entitlement; invalid grant fails closed',
      () async {
    final gw = TestGateway();
    final server = TestServer();
    final m = controller(gw, server);
    addTearDown(m.dispose);
    await m.initialize();
    // Real purchase callback followed by backend response lacking valid grant.
    await m.buy(PlusProduct.lifetime.id);
    expect(gw.purchaseCalls, 1);
    expect(server.last.single.productId, PlusProduct.lifetime.id);
    expect(m.state.canPlay(gameIn(OfflinePack.lifetime)), isFalse);
    expect(m.state.checkoutAllowed, isFalse);
    expect(m.state.phase, BillingPhase.verificationPending);
    await m.buy(PlusProduct.lifetime.id);
    expect(gw.purchaseCalls, 1);
    gw.approved = const VerifiedSnapshot(
        packIds: {'kartoniya_plus_lifetime'},
        purchasableIds: {'kartoniya_plus_lifetime'});
    await m.restore();
    expect(m.state.canPlay(gameIn(OfflinePack.lifetime)), isTrue);
    expect(games.every(m.state.canPlay), isTrue);
  });
  test('cancellation changes no access and verified prices stay available',
      () async {
    final gw = TestGateway()..cancelled = true;
    final m = controller(gw, TestServer());
    addTearDown(m.dispose);
    await m.initialize();
    await m.buy(PlusProduct.lifetime.id);
    expect(m.state.packIds, isEmpty);
    expect(m.state.plusActive, isFalse);
    expect(m.state.checkoutAllowed, isTrue);
  });
  test('successful full snapshot removes revoked lifetime entitlement',
      () async {
    final gw = TestGateway()
      ..cached = const VerifiedSnapshot(packIds: {'kartoniya_plus_lifetime'})
      ..approved =
          const VerifiedSnapshot(purchasableIds: {'kartoniya_plus_lifetime'});
    final m = controller(gw, TestServer());
    addTearDown(m.dispose);
    await m.initialize();
    expect(m.state.packIds, isEmpty);
    expect(m.state.canPlay(gameIn(OfflinePack.lifetime)), isFalse);
  });
  Future<SharedPreferences> prefs() async {
    SharedPreferences.setMockInitialValues({});
    return SharedPreferences.getInstance();
  }

  Widget host(SharedPreferences storage, Widget home,
          {List<Override> extra = const []}) =>
      ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(storage),
            ...extra
          ],
          child: MaterialApp(
              home: home,
              locale: const Locale('fa', 'IR'),
              supportedLocales: const [Locale('fa', 'IR'), Locale('en')],
              localizationsDelegates: GlobalMaterialLocalizations.delegates,
              theme: AppTheme.lightTheme));

  testWidgets(
      'game detail never shows Plus or purchase labels even if monetization flag is on',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final storage = await prefs();
    final gw = TestGateway()..configured = false;
    await tester.pumpWidget(host(
        storage, GameDetailPage(game: gameIn(OfflinePack.lifetime)),
        extra: [
          monetizationEnabledProvider.overrideWithValue(true),
          billingGatewayProvider.overrideWithValue(gw),
          entitlementServerProvider.overrideWithValue(TestServer())
        ]));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('شروع بازی'), findsOneWidget);
    expect(find.textContaining('پلاس'), findsNothing);
    expect(find.textContaining('خرید'), findsNothing);
    expect(tester.takeException(), isNull);
  });
  test(
      'available game provider keeps QA 100 and blocks paid games when opt-in unconfigured',
      () async {
    final gw = TestGateway()..configured = false;
    final container = ProviderContainer(overrides: [
      monetizationEnabledProvider.overrideWithValue(true),
      billingGatewayProvider.overrideWithValue(gw),
      entitlementServerProvider.overrideWithValue(TestServer())
    ]);
    addTearDown(container.dispose);
    final sub = container.listen(playableGamesProvider, (_, __) {});
    addTearDown(sub.close);
    await container.read(gamesProvider.future);
    await container.pump();
    final visible = await container.read(playableGamesProvider.future);
    expect(visible.length, basicGameIds.length);
    expect(visible.every((g) => basicGameIds.contains(g.id)), isTrue);
  });
  test(
      '21 of 103 Aparat titles are free and preview/full access unlocks all 103 in both modes',
      () async {
    final qa =
        await LocalCartoonRepository(storeRelease: false).fetchCartoons();
    final store =
        await LocalCartoonRepository(storeRelease: true).fetchCartoons();
    const basic =
        MonetizationState(enabled: false, phase: BillingPhase.preview);
    const full = MonetizationState(
        enabled: false, phase: BillingPhase.preview, previewUnlocked: true);
    expect(qa.length, 103);
    expect(store.length, 103);
    expect(qa.where(basic.canWatch).length, 21);
    expect(store.where(basic.canWatch).length, 21);
    expect(qa.where(full.canWatch).length, 103);
    expect(store.where(full.canWatch).length, 103);
    expect(qa.where(isFreeCartoon).length, 21);
    expect(store.where(isFreeCartoon).length, 21);
    expect(store.every((t) => t.verification.isReviewed), isTrue);
  });

  testWidgets(
      'Aparat title opens player budget gate directly without Plus or preview locks',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final day = AppPreferences.watchDay(DateTime.now());
    SharedPreferences.setMockInitialValues({
      'daily_watch_limit_minutes': 15,
      'daily_watch_time': '$day:900',
    });
    final storage = await SharedPreferences.getInstance();

    final cartoons = await LocalCartoonRepository().fetchCartoons();
    final cartoon = cartoons.firstWhere((c) => c.id == 'pending_001');
    await tester.pumpWidget(
      host(storage,
          PlayerPage(cartoon: cartoon, episode: cartoon.firstEpisode)),
    );
    expect(find.text('وقت استراحت رسیده!'), findsOneWidget);
    expect(find.text('عنوان کارتونیا پلاس'), findsNothing);
    expect(find.text('این قسمت آزمایشی است'), findsNothing);
    expect(find.text('بازبینی آزمایشی بدون خرید'), findsNothing);
    expect(find.byType(AparatPlayer), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}
