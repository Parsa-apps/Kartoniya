import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../data/models/game_model.dart';
import '../../data/models/cartoon_model.dart';
import 'billing_gateway.dart';
import 'catalog.dart';

/// Store checkout is separate from title-access policy; QA never buys.
final monetizationEnabledProvider = Provider<bool>((ref) =>
    const bool.fromEnvironment('KARTONIYA_ENABLE_MONETIZATION',
        defaultValue: false));
final billingGatewayProvider =
    Provider<BillingGateway>((ref) => const NativeBillingGateway());
final entitlementServerProvider =
    Provider<EntitlementServer>((ref) => const HttpsEntitlementServer());

enum BillingPhase { preview, loading, ready, unavailable, verificationPending }

class MonetizationState {
  const MonetizationState(
      {required this.enabled,
      required this.phase,
      this.store,
      this.offers = const [],
      this.packIds = const {},
      this.purchasableIds = const {},
      this.message,
      this.busy = false,
      this.checkoutAllowed = false,
      this.previewUnlocked = false});
  final bool enabled, busy, checkoutAllowed, previewUnlocked;
  final BillingPhase phase;
  final StoreKind? store;
  final List<StoreOffer> offers;
  final Set<String> packIds, purchasableIds;
  final String? message;
  bool get plusActive => packIds.contains(PlusProduct.lifetime.id);

  /// دسترسی کامل به ۱۰۳ کارتون و ۱۰۰ بازی: یا با خرید دائمی نسخهٔ کامل یا با
  /// پیش‌نمایش آزمایشیِ بازشده از تنظیمات والدین (فقط در بستهٔ غیرفروشگاهی).
  bool get fullAccess => plusActive || previewUnlocked;

  bool canPlay(GameModel game) {
    if (!game.isPlayable) return false;
    return packForGame(game) == null || fullAccess;
  }

  bool canWatch(CartoonModel cartoon) =>
      titleEligible(cartoon) && (isFreeCartoon(cartoon) || fullAccess);

  bool owns(PlusProduct product) =>
      product.id == PlusProduct.lifetime.id && plusActive;

  MonetizationState copyWith(
          {BillingPhase? phase,
          StoreKind? store,
          List<StoreOffer>? offers,
          Set<String>? packIds,
          Set<String>? purchasableIds,
          String? message,
          bool clearMessage = false,
          bool? busy,
          bool? checkoutAllowed,
          bool? previewUnlocked}) =>
      MonetizationState(
          enabled: enabled,
          phase: phase ?? this.phase,
          store: store ?? this.store,
          offers: offers ?? this.offers,
          packIds: packIds ?? this.packIds,
          purchasableIds: purchasableIds ?? this.purchasableIds,
          message: clearMessage ? null : message ?? this.message,
          busy: busy ?? this.busy,
          checkoutAllowed: checkoutAllowed ?? this.checkoutAllowed,
          previewUnlocked: previewUnlocked ?? this.previewUnlocked);
}

final monetizationProvider =
    StateNotifierProvider<MonetizationController, MonetizationState>((ref) {
  final controller = MonetizationController(
      enabled: ref.watch(monetizationEnabledProvider),
      gateway: ref.watch(billingGatewayProvider),
      server: ref.watch(entitlementServerProvider));
  unawaited(controller.initialize());
  return controller;
});

class MonetizationController extends StateNotifier<MonetizationState> {
  MonetizationController(
      {required bool enabled,
      required BillingGateway gateway,
      required EntitlementServer server})
      : _gateway = gateway,
        _server = server,
        super(MonetizationState(
            enabled: enabled,
            phase: enabled ? BillingPhase.loading : BillingPhase.preview));
  final BillingGateway _gateway;
  final EntitlementServer _server;
  BillingConfiguration? _config;
  StoreReceipt? _pendingReceipt;
  bool _initialized = false, _running = false;
  bool _previewChangedLocally = false;

  static const previewUnlockPrefsKey = 'full_version_preview_unlocked';

  Future<void> initialize() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved =
          !storeRelease && (prefs.getBool(previewUnlockPrefsKey) ?? false);
      // A late initial disk read must never overwrite a user's newer toggle.
      if (!_previewChangedLocally &&
          mounted &&
          state.previewUnlocked != saved) {
        state = state.copyWith(previewUnlocked: saved);
      }
    } catch (_) {
      // حافظهٔ محلی هنوز آماده نیست؛ وضعیت پیش‌فرض دسترسی محفوظ می‌ماند.
    }
    if (_initialized || !state.enabled) return;
    _initialized = true;
    await restore();
  }

  /// تغییر حالت «پیش‌نمایش نسخهٔ کامل (آزمایشی)» از پشت قفل ریاضی والدین.
  /// در بستهٔ فروشگاهی (storeRelease) هیچ تغییری اعمال نمی‌شود.
  Future<void> setPreviewUnlocked(bool value) async {
    _previewChangedLocally = true;
    final effective = !storeRelease && value;
    if (state.previewUnlocked != effective && mounted) {
      state = state.copyWith(previewUnlocked: effective);
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(previewUnlockPrefsKey, effective);
    } catch (_) {
      // خطای غیربحرانی نادیده گرفته می‌شود تا اجرای اصلی ادامه یابد.
    }
  }

  void _apply(VerifiedSnapshot grant) {
    if (!mounted) return;
    state = state.copyWith(
        packIds: Set.unmodifiable(
            grant.packIds.intersection({PlusProduct.lifetime.id})),
        purchasableIds: Set.unmodifiable(
            grant.purchasableIds.intersection({PlusProduct.lifetime.id})));
  }

  Future<void> _refresh({StoreReceipt? purchased}) async {
    final config = _config;
    if (config == null) throw const FormatException('Unavailable');
    final receipts = await _gateway.inventory();
    final merged = {for (final receipt in receipts) receipt.token: receipt};
    final pending = purchased ?? _pendingReceipt;
    if (pending != null) merged[pending.token] = pending;
    final signed = await _server.verify(config, merged.values.toList());
    final snapshot = await _gateway.acceptSignedGrant(signed);
    if (!mounted) return;
    _apply(snapshot);
    final pendingProduct =
        pending == null ? null : PlusProduct.lookup(pending.productId);
    if (pendingProduct != null && state.owns(pendingProduct)) {
      _pendingReceipt = null;
    }
    state = state.copyWith(
        phase: _pendingReceipt == null
            ? BillingPhase.ready
            : BillingPhase.verificationPending,
        checkoutAllowed:
            _pendingReceipt == null && state.purchasableIds.isNotEmpty,
        clearMessage: _pendingReceipt == null,
        message: _pendingReceipt == null
            ? null
            : 'رسید خرید قبلی هنوز تأیید نشده؛ دوباره پرداخت نکنید.');
  }

  Future<void> restore() async {
    if (!state.enabled || _running) return;
    _running = true;
    state = state.copyWith(
        busy: true,
        phase: BillingPhase.loading,
        checkoutAllowed: false,
        clearMessage: true);
    try {
      _config = await _gateway.configuration();
      if (!mounted) return;
      if (_config == null) throw const FormatException('Store not configured');
      state = state.copyWith(store: _config!.store);
      final cached = await _gateway.cachedPacks();
      if (!mounted) return;
      // Restore the previously verified permanent entitlement.
      _apply(VerifiedSnapshot(packIds: cached.packIds));
      await _refresh();
      try {
        final offers = await _gateway.offers();
        if (!mounted) return;
        state = state.copyWith(offers: List.unmodifiable(offers));
      } catch (_) {
        if (mounted) {
          state = state.copyWith(offers: const [], checkoutAllowed: false);
        }
      }
      if (mounted && _pendingReceipt == null) {
        state = state.copyWith(message: 'خریدهای معتبر این حساب بررسی شد.');
      }
    } catch (_) {
      if (mounted) {
        state = state.copyWith(
            phase: BillingPhase.unavailable,
            checkoutAllowed: false,
            message:
                'اتصال امن به فروشگاه یا سرویس تأیید برقرار نشد. خرید جدید فعال نیست.');
      }
    } finally {
      _running = false;
      if (mounted) state = state.copyWith(busy: false);
    }
  }

  Future<void> buy(String sku) async {
    if (!state.enabled ||
        _running ||
        !state.checkoutAllowed ||
        _config == null) {
      return;
    }
    final product = PlusProduct.lookup(sku);
    if (product == null ||
        !state.purchasableIds.contains(sku) ||
        state.owns(product) ||
        !state.offers.any((offer) => offer.product.id == sku)) return;
    _running = true;
    state = state.copyWith(busy: true, clearMessage: true);
    var completed = false;
    try {
      // Refresh online proof immediately before opening checkout; no stale authorization.
      await _refresh();
      if (!mounted ||
          !state.checkoutAllowed ||
          state.owns(product) ||
          !state.purchasableIds.contains(sku)) return;
      final result = await _gateway.purchase(product);
      if (!mounted) return;
      if (result.kind == CheckoutResultKind.cancelled) {
        await _refresh();
        if (mounted) state = state.copyWith(message: 'خرید لغو شد.');
        return;
      }
      if (result.receipt == null || result.receipt!.productId != sku) {
        throw const FormatException('No valid receipt');
      }
      _pendingReceipt = result.receipt;
      completed = true;
      state = state.copyWith(
          phase: BillingPhase.verificationPending,
          checkoutAllowed: false,
          message: 'در حال بررسی خرید از فروشگاه…');
      await _refresh(purchased: result.receipt);
      if (mounted) {
        state = state.copyWith(
            message: state.owns(product)
                ? 'خرید معتبر تأیید شد و دسترسی فعال است.'
                : 'هنوز دسترسی از فروشگاه تأیید نشده؛ بازیابی خرید را دوباره امتحان کنید.');
      }
    } catch (_) {
      if (mounted) {
        state = state.copyWith(
            phase: completed
                ? BillingPhase.verificationPending
                : BillingPhase.unavailable,
            checkoutAllowed: false,
            message: completed
                ? 'خرید انجام شده ولی هنوز تأیید نشده است. دوباره پرداخت نکنید؛ بازیابی خرید را بزنید.'
                : 'خرید تأیید نشد. اگر مبلغی کسر شده، دوباره پرداخت نکنید و خریدها را بازیابی کنید.');
      }
    } finally {
      _running = false;
      if (mounted) state = state.copyWith(busy: false);
    }
  }

  Future<void> manage() async {
    if (!state.enabled || _config == null || _running) return;
    try {
      await _gateway.openStoreAccount();
    } catch (_) {
      if (mounted) {
        state = state.copyWith(
            message:
                'برنامهٔ فروشگاه را باز کنید و از حساب خود خرید را بررسی کنید.');
      }
    }
  }
}
