import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../data/models/cartoon_model.dart';
import '../services/store_distribution.dart';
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
      this.previewUnlocked = false,
      this.previewExpiresAtMs});
  final bool enabled, busy, checkoutAllowed, previewUnlocked;
  final int? previewExpiresAtMs;
  final BillingPhase phase;
  final StoreKind? store;
  final List<StoreOffer> offers;
  final Set<String> packIds, purchasableIds;
  final String? message;
  bool get plusActive => packIds.contains(PlusProduct.lifetime.id);

  /// دسترسی کامل به هر ۱۰۳ کارتون: یا با خرید دائمی نسخهٔ کامل یا با
  /// پیش‌نمایش آزمایشیِ بازشده از تنظیمات والدین که فقط یک ساعت اعتبار دارد
  /// (فقط در بستهٔ غیرفروشگاهی).
  bool get _previewWindowOpen =>
      previewUnlocked &&
      (previewExpiresAtMs == null ||
          DateTime.now().millisecondsSinceEpoch < previewExpiresAtMs!);

  bool get fullAccess => plusActive || _previewWindowOpen;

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
          bool? previewUnlocked,
          int? previewExpiresAtMs,
          bool clearPreviewExpiry = false}) =>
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
          previewUnlocked: previewUnlocked ?? this.previewUnlocked,
          previewExpiresAtMs: clearPreviewExpiry
              ? null
              : previewExpiresAtMs ?? this.previewExpiresAtMs);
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

  /// کلید قدیمی bool که قبلاً پیش‌نمایش را دائمی نگه می‌داشت؛ دیگر اعتبار
  /// دائمی ندارد و هنگام شروع برنامه پاک می‌شود تا هیچ باز شدن دائمی باقی نماند.
  static const previewUnlockPrefsKey = 'full_version_preview_unlocked';

  /// زمان انقضای پیش‌نمایش به میلی‌ثانیه از Epoch (فقط یک ساعت اعتبار دارد).
  static const previewUnlockExpiryPrefsKey =
      'full_version_preview_expires_at_ms';

  /// مدت اعتبار پیش‌نمایش نسخهٔ کامل: دقیقاً یک ساعت (۶۰ دقیقه).
  static const Duration previewDuration = Duration(hours: 1);

  Timer? _previewExpiryTimer;

  Future<void> initialize() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(previewUnlockPrefsKey);
      final expiresAtMs = prefs.getInt(previewUnlockExpiryPrefsKey);
      final nowMs = DateTime.now().millisecondsSinceEpoch;
      final saved = previewUnlockAllowed &&
          expiresAtMs != null &&
          expiresAtMs > nowMs;
      if (!saved) {
        await prefs.remove(previewUnlockExpiryPrefsKey);
      }
      // A late initial disk read must never overwrite a user's newer toggle.
      if (!_previewChangedLocally) {
        if (saved) {
          _schedulePreviewExpiry(Duration(milliseconds: expiresAtMs - nowMs));
        }
        if (mounted) {
          state = state.copyWith(
            previewUnlocked: saved,
            previewExpiresAtMs: saved ? expiresAtMs : null,
            clearPreviewExpiry: !saved,
          );
        }
      }
    } catch (_) {
      // حافظهٔ محلی هنوز آماده نیست؛ وضعیت پیش‌فرض دسترسی محفوظ می‌ماند.
    }
    if (_initialized || !state.enabled) return;
    _initialized = true;
    await restore();
  }

  /// تغییر حالت «پیش‌نمایش نسخهٔ کامل (آزمایشی)» از پشت قفل ریاضی والدین.
  /// با هر بار روشن کردن فقط برای یک ساعت (۶۰ دقیقه) فعال می‌شود و پس از پایان
  /// این مدت خودکار خاموش و قفل می‌شود. در بستهٔ فروشگاهی (storeRelease) اعمال نمی‌شود.
  Future<void> setPreviewUnlocked(bool value) async {
    _previewChangedLocally = true;
    final effective = previewUnlockAllowed && value;
    if (effective) {
      final expiresAtMs =
          DateTime.now().millisecondsSinceEpoch + previewDuration.inMilliseconds;
      _schedulePreviewExpiry(previewDuration);
      if (mounted) {
        state = state.copyWith(
            previewUnlocked: true, previewExpiresAtMs: expiresAtMs);
      }
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setInt(previewUnlockExpiryPrefsKey, expiresAtMs);
        await prefs.remove(previewUnlockPrefsKey);
      } catch (_) {
        // خطای ذخیرهٔ زمان انقضا در اجرای جاری اعتبار یک‌ساعتهٔ حافظه را باطل نمی‌کند.
      }
    } else {
      await _clearPreview();
    }
  }

  void _schedulePreviewExpiry(Duration remaining) {
    _previewExpiryTimer?.cancel();
    _previewExpiryTimer = Timer(remaining, () {
      unawaited(_expirePreview());
    });
  }

  Future<void> _expirePreview() async {
    _previewExpiryTimer?.cancel();
    _previewExpiryTimer = null;
    if (mounted) {
      state = state.copyWith(
          previewUnlocked: false,
          previewExpiresAtMs: null,
          clearPreviewExpiry: true);
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(previewUnlockExpiryPrefsKey);
      await prefs.remove(previewUnlockPrefsKey);
    } catch (_) {
      // اگر ذخیرهٔ محلی در دسترس نبود، وضعیت درون‌حافظهٔ برنامه خاموش باقی می‌ماند.
    }
  }

  Future<void> _clearPreview() async {
    _previewExpiryTimer?.cancel();
    _previewExpiryTimer = null;
    if (mounted) {
      state = state.copyWith(
          previewUnlocked: false,
          previewExpiresAtMs: null,
          clearPreviewExpiry: true);
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(previewUnlockExpiryPrefsKey);
      await prefs.remove(previewUnlockPrefsKey);
    } catch (_) {
      // خطای غیربحرانی نادیده گرفته می‌شود تا اجرای اصلی ادامه یابد.
    }
  }

  @override
  void dispose() {
    _previewExpiryTimer?.cancel();
    super.dispose();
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
    var localMode = false;
    try {
      _config = await _gateway.configuration();
      if (!mounted) return;
      if (_config == null) throw const FormatException('Store not configured');
      localMode = _config!.localReceiptVerification;
      state = state.copyWith(store: _config!.store);
      final cached = await _gateway.cachedPacks();
      if (!mounted) return;
      // Restore the previously verified permanent entitlement.
      _apply(VerifiedSnapshot(packIds: cached.packIds));
      if (localMode) {
        await _syncLocalInventory();
        return;
      }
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
            phase: state.plusActive ? BillingPhase.ready : BillingPhase.unavailable,
            checkoutAllowed: localMode && !state.plusActive,
            message: state.plusActive
                ? null
                : (localMode
                    ? 'اتصال به برنامهٔ $distributionStoreName برقرار نشد. لطفاً اتصال اینترنت و نصب برنامهٔ رسمی $distributionStoreName را بررسی کنید.'
                    : 'اتصال امن به فروشگاه یا سرویس تأیید برقرار نشد. خرید جدید فعال نیست.'),
            clearMessage: state.plusActive);
      }
    } finally {
      _running = false;
      if (mounted) state = state.copyWith(busy: false);
    }
  }

  /// Local Myket mode: `inventory()` returns ONLY receipts whose SHA1withRSA
  /// signature was verified natively with Myket's Public RSA Key (and Kotlin
  /// persists them for offline launches). Full snapshot replaces packIds so
  /// refunded/non-owned items are revoked when online; on offline failure the
  /// already verified local entitlement from `cachedPacks()` is preserved.
  Future<void> _syncLocalInventory({String? extraProductId}) async {
    try {
      final receipts = await _gateway.inventory();
      if (!mounted) return;
      final owned = <String>{
        ...receipts.map((r) => r.productId),
        if (extraProductId != null) extraProductId,
      }.intersection({PlusProduct.lifetime.id});
      state = state.copyWith(
          packIds: Set.unmodifiable(owned),
          purchasableIds: Set.unmodifiable(
              PlusProduct.all.map((p) => p.id).where((id) => !owned.contains(id))),
          phase: BillingPhase.ready,
          checkoutAllowed: owned.isEmpty);
    } catch (_) {
      if (!mounted) return;
      state = state.copyWith(
          phase: BillingPhase.ready,
          checkoutAllowed: !state.plusActive,
          clearMessage: true);
    }
    await refreshOffers();
  }

  /// Loads fresh formatted prices from Myket's getSkuDetails without blocking UI.
  Future<void> refreshOffers() async {
    if (!state.enabled) return;
    try {
      final offers = await _gateway.offers();
      if (!mounted) return;
      state = state.copyWith(offers: List.unmodifiable(offers));
    } catch (_) {
      // Keep last known/fallback label when price lookup is offline.
    }
  }

  Future<void> buy(String sku) async {
    if (!state.enabled || _running) return;
    final product = PlusProduct.lookup(sku);
    if (product == null) return;
    final cfg = _config ?? await _gateway.configuration();
    if (!mounted || cfg == null || !state.enabled || _running) return;
    if (cfg.localReceiptVerification) {
      _config = cfg;
      await _buyWithLocalReceipts(product);
    } else {
      _config = cfg;
      await _buyWithServerGrant(product);
    }
  }

  Future<void> _buyWithLocalReceipts(PlusProduct product) async {
    if (product.id != PlusProduct.lifetime.id) return;
    if (state.plusActive) {
      state = state.copyWith(
          message: 'نسخهٔ کامل قبلاً برای شما خریداری شده و فعال است.');
      return;
    }
    _running = true;
    state = state.copyWith(
        busy: true,
        phase: BillingPhase.loading,
        clearMessage: true);
    try {
      final result = await _gateway.purchase(product);
      if (!mounted) return;
      if (result.kind == CheckoutResultKind.cancelled) {
        state = state.copyWith(
            phase: BillingPhase.ready,
            checkoutAllowed: true,
            message: 'خرید لغو شد.');
        return;
      }
      if (result.kind == CheckoutResultKind.alreadyOwned) {
        await _syncLocalInventory();
        if (mounted) {
          state = state.copyWith(
              phase: BillingPhase.ready,
              checkoutAllowed: !state.plusActive,
              message: state.plusActive
                  ? 'شما قبلاً نسخهٔ کامل را خریده‌اید؛ دسترسی دائمی برای شما فعال شد.'
                  : 'خرید قبلی در $distributionStoreName دیده شد ولی هنوز همگام نشده؛ «بازگردانی خرید» را بزنید.');
        }
        return;
      }
      final receipt = result.receipt;
      if (receipt == null || receipt.productId != PlusProduct.lifetime.id) {
        throw const BillingFlowException('invalid_receipt');
      }
      // Verified Myket receipt (RSA signature checked natively): unlock now.
      state = state.copyWith(
          packIds: Set.unmodifiable({PlusProduct.lifetime.id}),
          purchasableIds: const {},
          phase: BillingPhase.ready,
          checkoutAllowed: false,
          message: 'پرداخت تأیید شد؛ نسخهٔ کامل برای همیشه فعال شد!');
      try {
        final inv = await _gateway.inventory();
        if (mounted) {
          // Extra verified receipt returned by getBuyIntent still counts for
          // this transaction even if Myket's cache lags behind by milliseconds.
          final owned = {...inv.map((r) => r.productId), receipt.productId}
              .intersection({PlusProduct.lifetime.id});
          state = state.copyWith(packIds: Set.unmodifiable(owned));
        }
      } catch (_) {
        // Never revoke a freshly verified purchase on a post-checkout hiccup.
      }
    } catch (e) {
      if (!mounted) return;
      state = state.copyWith(
          phase: BillingPhase.ready,
          checkoutAllowed: !state.plusActive,
          message: state.plusActive
              ? 'نسخهٔ کامل برای شما فعال است.'
              : _localErrorMessage(e));
    } finally {
      _running = false;
      if (mounted) state = state.copyWith(busy: false);
    }
  }

  String _localErrorMessage(Object error) {
    final code = error is BillingFlowException ? error.code : '';
    switch (code) {
      case 'store_4':
        return 'محصول «نسخهٔ کامل» هنوز در بخش محصولات درون‌برنامه‌ای $distributionStoreName فعال نشده است. لطفاً کمی بعد دوباره امتحان کنید.';
      case 'store_3':
        return 'پرداخت درون‌برنامه‌ای در دسترس نیست. لطفاً از نصب و به‌روز بودن برنامهٔ رسمی $distributionStoreName و اتصال اینترنت مطمئن شوید.';
      case 'store_5':
        return 'اطلاعات خرید در فروشگاه معتبر نیست؛ لطفاً نسخهٔ رسمی کارتونیا را از $distributionStoreName دریافت کنید.';
      case 'store_6':
        return 'ارتباط با سرور $distributionStoreName برقرار نشد. لطفاً اینترنت دستگاه را بررسی کرده و دوباره امتحان کنید.';
      case 'timeout':
        return 'پاسخ $distributionStoreName بیش از حد معمول طول کشید. اگر پرداختی کرده‌اید دوباره پرداخت نکنید و «بازگردانی خرید» را بزنید.';
      case 'busy':
        return 'یک عملیات خرید دیگر در جریان است؛ لطفاً چند لحظه صبر کنید.';
      default:
        return 'وضعیت خرید تأیید نشد. اگر پرداخت کرده‌اید، دوباره پرداخت نکنید و بازگردانی خرید را بزنید. لطفاً اتصال اینترنت و برنامهٔ $distributionStoreName را بررسی کرده و دوباره امتحان کنید.';
    }
  }

  Future<void> _buyWithServerGrant(PlusProduct product) async {
    if (!state.enabled ||
        _running ||
        !state.checkoutAllowed ||
        _config == null) {
      return;
    }
    final sku = product.id;
    if (!state.purchasableIds.contains(sku) ||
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
                : 'هنوز دسترسی از فروشگاه تأیید نشده؛ بازگردانی خرید را دوباره امتحان کنید.');
      }
    } catch (_) {
      if (mounted) {
        state = state.copyWith(
            phase: completed
                ? BillingPhase.verificationPending
                : BillingPhase.unavailable,
            checkoutAllowed: false,
            message: completed
                ? 'خرید انجام شده ولی هنوز تأیید نشده است. دوباره پرداخت نکنید؛ بازگردانی خرید را بزنید.'
                : 'خرید تأیید نشد. اگر مبلغی کسر شده، دوباره پرداخت نکنید و بازگردانی خرید را بزنید.');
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
