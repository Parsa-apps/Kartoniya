import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kartoniya/core/monetization/billing_gateway.dart';
import 'package:kartoniya/core/monetization/catalog.dart';
import 'package:kartoniya/core/monetization/monetization_provider.dart';
import 'package:kartoniya/data/providers/cartoons_provider.dart';
import 'package:kartoniya/core/services/kartoniya_store_launcher.dart';
import 'package:kartoniya/core/theme/app_theme.dart';
import 'package:kartoniya/data/repositories/local_cartoon_repository.dart';
import 'package:kartoniya/presentation/pages/full_version_page.dart';
import 'package:kartoniya/presentation/widgets/cartoon_card.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

class FakeLocalMyketGateway implements BillingGateway {
  bool configured = true;
  bool failInventory = false;
  bool offlineConfiguration = false;
  CheckoutResult? forcedPurchaseResult;
  Object? purchaseError;
  int configurationCalls = 0,
      purchaseCalls = 0,
      inventoryCalls = 0,
      cachedCalls = 0,
      acceptGrantCalls = 0;
  VerifiedSnapshot cached = const VerifiedSnapshot();
  List<StoreReceipt> receipts = const [];
  String formattedPrice = '۲۰۰٬۰۰۰ ریال';

  static const receipt = StoreReceipt(
    productId: 'kartoniya_plus_lifetime',
    token: 'myket-token-test',
    originalJson: '{"productId":"kartoniya_plus_lifetime","purchaseState":0}',
    signature: 'myket-rsa-signature-test',
    kind: PlusProductKind.offlinePack,
  );

  @override
  Future<BillingConfiguration?> configuration() async {
    configurationCalls++;
    if (offlineConfiguration) throw StateError('offline configuration');
    if (!configured) return null;
    return const BillingConfiguration(
      store: StoreKind.myket,
      localReceiptVerification: true,
    );
  }

  @override
  Future<VerifiedSnapshot> cachedPacks() async {
    cachedCalls++;
    return cached;
  }

  @override
  Future<List<StoreOffer>> offers() async => [
        StoreOffer(
          product: PlusProduct.lifetime,
          formattedPrice: formattedPrice,
        ),
      ];

  @override
  Future<List<StoreReceipt>> inventory() async {
    inventoryCalls++;
    if (failInventory) throw StateError('myket offline');
    return receipts;
  }

  @override
  Future<CheckoutResult> purchase(PlusProduct product) async {
    purchaseCalls++;
    if (purchaseError != null) throw purchaseError!;
    if (forcedPurchaseResult != null) return forcedPurchaseResult!;
    receipts = [receipt];
    return const CheckoutResult(CheckoutResultKind.completed, receipt);
  }

  @override
  Future<VerifiedSnapshot> acceptSignedGrant(String token) async {
    acceptGrantCalls++;
    throw StateError('local receipt mode must not use server grants');
  }

  @override
  Future<void> openStoreAccount() async {}
}

class SpyEntitlementServer implements EntitlementServer {
  int calls = 0;
  @override
  Future<String> verify(
      BillingConfiguration config, List<StoreReceipt> receipts) async {
    calls++;
    throw StateError('local Myket verification must never call server verify');
  }
}

Future<void> settleFrames(WidgetTester tester, [int count = 16]) async {
  for (var i = 0; i < count; i++) {
    await tester.pump(const Duration(milliseconds: 150));
  }
}

Widget localApp(Widget child) => MaterialApp(
      theme: AppTheme.lightTheme,
      locale: const Locale('fa', 'IR'),
      supportedLocales: const [Locale('fa', 'IR'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: child,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('default disabled monetization keeps 21 free and 82 locked', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final cartoons = await LocalCartoonRepository().fetchCartoons();
    final gw = FakeLocalMyketGateway();
    final server = SpyEntitlementServer();
    final m = MonetizationController(
        enabled: false, gateway: gw, server: server);
    addTearDown(m.dispose);
    await m.initialize();
    expect(cartoons, hasLength(103));
    expect(cartoons.where(m.state.canWatch), hasLength(21));
    expect(gw.purchaseCalls, 0);
    expect(server.calls, 0);
  });

  test(
      'Myket local IAP buy unlocks all 82 remaining cartoons immediately '
      'without server grant and survives offline restart from verified cache',
      () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final cartoons = await LocalCartoonRepository().fetchCartoons();
    final gw = FakeLocalMyketGateway();
    final server = SpyEntitlementServer();
    final m = MonetizationController(enabled: true, gateway: gw, server: server);
    addTearDown(m.dispose);
    await m.initialize();

    expect(m.state.enabled, isTrue);
    expect(m.state.offers.single.formattedPrice, '۲۰۰٬۰۰۰ ریال');
    expect(m.state.plusActive, isFalse);
    expect(cartoons.where(m.state.canWatch), hasLength(21));

    await m.buy(PlusProduct.lifetime.id);

    expect(gw.purchaseCalls, 1);
    expect(gw.acceptGrantCalls, 0);
    expect(server.calls, 0);
    expect(m.state.plusActive, isTrue);
    expect(m.state.fullAccess, isTrue);
    expect(cartoons.where(m.state.canWatch), hasLength(103));
    expect(m.state.canWatch(cartoons.firstWhere((c) => c.releaseFree == false)),
        isTrue);

    // Simulate fresh app process while completely offline: Kotlin's
    // LocalReceiptStore (re-verifying RSA on read) hands back verified packs.
    final offlineGw = FakeLocalMyketGateway()
      ..failInventory = true
      ..cached = const VerifiedSnapshot(packIds: {'kartoniya_plus_lifetime'})
      ..forcedPurchaseResult =
          const CheckoutResult(CheckoutResultKind.completed, null);
    final m2 = MonetizationController(
        enabled: true, gateway: offlineGw, server: SpyEntitlementServer());
    addTearDown(m2.dispose);
    await m2.initialize();
    expect(m2.state.plusActive, isTrue);
    expect(cartoons.where(m2.state.canWatch), hasLength(103));

    // Buying again when already owned is a no-op and does not charge twice.
    await m2.buy(PlusProduct.lifetime.id);
    expect(offlineGw.purchaseCalls, 0);
    expect(m2.state.plusActive, isTrue);
  });

  test('Myket error codes produce Persian guidance and never unlock on error',
      () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final cartoons = await LocalCartoonRepository().fetchCartoons();

    final cancelGw = FakeLocalMyketGateway()
      ..forcedPurchaseResult =
          const CheckoutResult(CheckoutResultKind.cancelled);
    final mc = MonetizationController(
        enabled: true, gateway: cancelGw, server: SpyEntitlementServer());
    addTearDown(mc.dispose);
    await mc.initialize();
    await mc.buy(PlusProduct.lifetime.id);
    expect(mc.state.plusActive, isFalse);
    expect(mc.state.message, 'خرید لغو شد.');

    final itemMissingGw = FakeLocalMyketGateway()
      ..purchaseError = const BillingFlowException('store_4');
    final mm = MonetizationController(
        enabled: true, gateway: itemMissingGw, server: SpyEntitlementServer());
    addTearDown(mm.dispose);
    await mm.initialize();
    await mm.buy(PlusProduct.lifetime.id);
    expect(mm.state.plusActive, isFalse);
    expect(mm.state.checkoutAllowed, isTrue);
    expect(mm.state.message, contains('مایکت'));
    expect(cartoons.where(mm.state.canWatch), hasLength(21));

    final alreadyGw = FakeLocalMyketGateway()
      ..forcedPurchaseResult =
          const CheckoutResult(CheckoutResultKind.alreadyOwned)
      ..receipts = const [FakeLocalMyketGateway.receipt];
    final ma = MonetizationController(
        enabled: true, gateway: alreadyGw, server: SpyEntitlementServer());
    addTearDown(ma.dispose);
    await ma.initialize();
    await ma.buy(PlusProduct.lifetime.id);
    expect(ma.state.plusActive, isTrue);
    expect(cartoons.where(ma.state.canWatch), hasLength(103));

    final restoreGw = FakeLocalMyketGateway()
      ..receipts = const [FakeLocalMyketGateway.receipt];
    final mr = MonetizationController(
        enabled: true, gateway: restoreGw, server: SpyEntitlementServer());
    addTearDown(mr.dispose);
    await mr.initialize();
    expect(mr.state.plusActive, isTrue);
    expect(cartoons.where(mr.state.canWatch), hasLength(103));
  });

  testWidgets(
      'FullVersionPage in Myket IAP mode buys via gateway, never opens store '
      'page to pay and switches to active state', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();
    final gw = FakeLocalMyketGateway();
    final launched = <Uri>[];

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          monetizationEnabledProvider.overrideWithValue(true),
          billingGatewayProvider.overrideWithValue(gw),
        ],
        child: localApp(
          FullVersionPage(
            storeLauncher: KartoniyaStoreLauncher(
              launch: (uri, {required LaunchMode mode}) async {
                launched.add(uri);
                return true;
              },
            ),
          ),
        ),
      ),
    );
    await settleFrames(tester, 20);

    expect(find.text('۱۰۳ کارتون'), findsOneWidget);
    expect(find.text('۲۱ رایگان + ۸۲ کامل'), findsOneWidget);
    expect(find.text('یک‌بار برای همیشه'), findsOneWidget);
    expect(find.text('برای دسترسی دائمی'), findsOneWidget);
    expect(find.text('فقط ۲۰ هزار تومان'), findsOneWidget);
    expect(find.textContaining('۲۰۰٬۰۰۰ ریال'), findsOneWidget);
    expect(find.textContaining('پلاس'), findsNothing);
    expect(find.textContaining('بازی'), findsNothing);

    final buyButton = find.text('دریافت نسخهٔ کامل');
    await tester.ensureVisible(buyButton);
    await settleFrames(tester, 3);
    await tester.tap(buyButton);
    await settleFrames(tester, 10);

    expect(gw.purchaseCalls, 1);
    expect(launched, isEmpty, reason: 'Myket IAP must pay in-app, not via URL');
    final container = ProviderScope.containerOf(
        tester.element(find.byType(FullVersionPage)),
        listen: false);
    expect(container.read(monetizationProvider).plusActive, isTrue);
    expect(find.text('نسخهٔ کامل فعال است'), findsOneWidget);
    expect(find.text('دریافت نسخهٔ کامل'), findsNothing);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('CartoonCard hides gold lock once lifetime SKU is unlocked',
      (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();
    final cartoons = await LocalCartoonRepository().fetchCartoons();
    final locked =
        cartoons.firstWhere((c) => c.releaseFree == false && !isFreeCartoon(c));
    final gw = FakeLocalMyketGateway();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          monetizationEnabledProvider.overrideWithValue(true),
          billingGatewayProvider.overrideWithValue(gw),
        ],
        child: localApp(
          Scaffold(
            body: Center(
              child: SizedBox(
                width: 200,
                height: 260,
                child: CartoonCard(cartoon: locked, onTap: () {}),
              ),
            ),
          ),
        ),
      ),
    );
    await settleFrames(tester, 8);

    expect(find.byIcon(Icons.lock_rounded), findsOneWidget);
    expect(find.text('فعال'), findsNothing);

    final container = ProviderScope.containerOf(
        tester.element(find.byType(CartoonCard)),
        listen: false);
    await container
        .read(monetizationProvider.notifier)
        .buy(PlusProduct.lifetime.id);
    await settleFrames(tester, 6);

    expect(container.read(monetizationProvider).canWatch(locked), isTrue);
    expect(find.byIcon(Icons.lock_rounded), findsNothing);
    expect(find.text('فعال'), findsOneWidget);
    expect(find.byType(FullVersionPage), findsNothing);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}
