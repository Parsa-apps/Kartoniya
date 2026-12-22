import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';

import 'catalog.dart';

enum StoreKind { bazaar, myket }

class BillingConfiguration {
  const BillingConfiguration(
      {required this.store,
      this.installationId = '',
      this.endpoint,
      this.localReceiptVerification = false});
  final StoreKind store;
  final String installationId;
  final Uri? endpoint;

  /// When true, native verifies every Myket receipt RSA signature locally with
  /// the app's Myket Public RSA Key; no external verifier server is needed.
  final bool localReceiptVerification;
}

/// Store/channel failure with a stable machine code (e.g. `store_4` = item
/// unavailable on Myket, `store_3` = billing unavailable, `timeout`, `busy`).
class BillingFlowException implements Exception {
  const BillingFlowException(this.code, [this.detail]);
  final String code;
  final String? detail;
  @override
  String toString() => 'BillingFlowException(\$code)';
}

class StoreOffer {
  const StoreOffer({required this.product, required this.formattedPrice});
  final PlusProduct product;

  /// Store-owned, localized display price. Never infer currency or discounts.
  final String formattedPrice;
}

class StoreReceipt {
  const StoreReceipt({
    required this.productId,
    required this.token,
    required this.originalJson,
    required this.signature,
    required this.kind,
  });
  final String productId, token, originalJson, signature;
  final PlusProductKind kind;
  Map<String, Object> toJson() => {
        'productId': productId,
        'token': token,
        'originalJson': originalJson,
        'signature': signature,
        'kind': 'inapp',
      };
}

enum CheckoutResultKind { completed, cancelled, alreadyOwned }

class CheckoutResult {
  const CheckoutResult(this.kind, [this.receipt]);
  final CheckoutResultKind kind;
  final StoreReceipt? receipt;
}

/// Returned only by native signature verifier. The pack grant is locally
/// verifiable; only permanent unlocks are accepted.
class VerifiedSnapshot {
  const VerifiedSnapshot(
      {this.packIds = const {},
      this.purchasableIds = const {},
      this.plusValidFor = Duration.zero});
  final Set<String> packIds, purchasableIds;
  final Duration plusValidFor;
}

abstract interface class BillingGateway {
  Future<BillingConfiguration?> configuration();
  Future<VerifiedSnapshot> cachedPacks();
  Future<List<StoreOffer>> offers();
  Future<List<StoreReceipt>> inventory();
  Future<CheckoutResult> purchase(PlusProduct product);
  Future<VerifiedSnapshot> acceptSignedGrant(String token);
  Future<void> openStoreAccount();
}

/// Server must check real purchase state with the relevant store and sign
/// the resulting complete entitlement snapshot. Unverified client receipts
/// can never unlock functionality on their own.
abstract interface class EntitlementServer {
  Future<String> verify(
      BillingConfiguration config, List<StoreReceipt> receipts);
}

class HttpsEntitlementServer implements EntitlementServer {
  const HttpsEntitlementServer();
  @override
  Future<String> verify(
      BillingConfiguration config, List<StoreReceipt> receipts) async {
    final uri = config.endpoint;
    if (uri == null ||
        uri.scheme != 'https' ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        uri.hasFragment) {
      throw const FormatException('Invalid verification endpoint');
    }
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 12);
    try {
      final request =
          await client.postUrl(uri).timeout(const Duration(seconds: 15));
      request.followRedirects = false;
      request.headers.contentType = ContentType.json;
      request.write(jsonEncode({
        'protocolVersion': 1,
        'store': config.store.name,
        'package': 'ir.parsaapps.kartoniya',
        'installationId': config.installationId,
        'receipts': receipts.map((r) => r.toJson()).toList(),
      }));
      final response =
          await request.close().timeout(const Duration(seconds: 15));
      if (response.statusCode != 200) {
        throw const FormatException('Verification rejected');
      }
      final bytes = <int>[];
      await for (final part in response.timeout(const Duration(seconds: 15))) {
        bytes.addAll(part);
        if (bytes.length > 32768) {
          throw const FormatException('Verification too large');
        }
      }
      final value = jsonDecode(utf8.decode(bytes));
      if (value is! Map ||
          value['signedGrant'] is! String ||
          (value['signedGrant'] as String).length > 24576) {
        throw const FormatException('Missing signed grant');
      }
      return value['signedGrant'] as String;
    } finally {
      client.close(force: true);
    }
  }
}

class NativeBillingGateway implements BillingGateway {
  const NativeBillingGateway();
  static const _channel = MethodChannel('ir.parsaapps.kartoniya/billing_v1');

  @override
  Future<BillingConfiguration?> configuration() async {
    try {
      final result =
          await _channel.invokeMapMethod<String, dynamic>('configuration');
      if (result?['enabled'] != true) return null;
      StoreKind? store;
      for (final value in StoreKind.values) {
        if (value.name == result?['store']) store = value;
      }
      if (store == null) return null;
      if (result?['mode'] == 'local_receipt') {
        return BillingConfiguration(
            store: store, localReceiptVerification: true);
      }
      final id = result?['installationId'];
      final url = result?['endpoint'];
      if (id is! String || id.isEmpty || url is! String) {
        return null;
      }
      final uri = Uri.tryParse(url);
      if (uri == null ||
          uri.scheme != 'https' ||
          uri.host.isEmpty ||
          uri.userInfo.isNotEmpty ||
          uri.hasFragment) return null;
      return BillingConfiguration(
          store: store, installationId: id, endpoint: uri);
    } on MissingPluginException {
      return null;
    }
  }

  VerifiedSnapshot _snapshot(Map? map) {
    final raw = map?['packIds'];
    final ids = <String>{};
    if (raw is List) {
      for (final id in raw) {
        if (id is String &&
            PlusProduct.lookup(id)?.kind == PlusProductKind.offlinePack) {
          ids.add(id);
        }
      }
    }
    // Native validates the signed server expiry. Cap the in-memory lease even
    // if the method channel is mistakenly configured with a longer value.
    final seconds = map?['plusValidForSeconds'];
    final purchasable = <String>{};
    final rawPurchasable = map?['purchasableIds'];
    if (rawPurchasable is List) {
      for (final id in rawPurchasable) {
        if (id is String && PlusProduct.lookup(id) != null) {
          purchasable.add(id);
        }
      }
    }
    return VerifiedSnapshot(
        packIds: Set.unmodifiable(ids),
        purchasableIds: Set.unmodifiable(purchasable),
        plusValidFor: Duration(
            seconds: seconds is int ? seconds.clamp(0, 600).toInt() : 0));
  }

  Future<T> _invoke<T>(Future<T> Function() fn) async {
    try {
      return await fn();
    } on PlatformException catch (e) {
      throw BillingFlowException(e.code, e.message);
    } on MissingPluginException {
      throw const BillingFlowException('unavailable');
    }
  }

  @override
  Future<VerifiedSnapshot> cachedPacks() async => _invoke(() async =>
      _snapshot(await _channel.invokeMapMethod('cachedPacks')));

  @override
  Future<List<StoreOffer>> offers() async => _invoke(() async {
    final values = await _channel.invokeListMethod<dynamic>('products') ?? [];
    final offers = <String, StoreOffer>{};
    for (final value in values) {
      if (value is! Map) continue;
      final id = value['sku'];
      final product = id is String ? PlusProduct.lookup(id) : null;
      final price = value['formattedPrice'];
      if (product == null ||
          price is! String ||
          price.trim().isEmpty ||
          price.length > 100) continue;
      const expected = 'inapp';
      if (value['kind'] != expected) continue;
      offers[id as String] =
          StoreOffer(product: product, formattedPrice: price.trim());
    }
    return offers.values.toList(growable: false);
  });

  StoreReceipt? _parseReceipt(dynamic v) {
    if (v is! Map) return null;
    final id = v['sku'],
        token = v['token'],
        json = v['originalJson'],
        signature = v['signature'];
    if (id is! String ||
        token is! String ||
        token.isEmpty ||
        json is! String ||
        json.isEmpty ||
        signature is! String ||
        signature.isEmpty) return null;
    final product = PlusProduct.lookup(id);
    if (product == null) return null;
    const expected = 'inapp';
    if (v['kind'] != expected) return null;
    return StoreReceipt(
        productId: id,
        token: token,
        originalJson: json,
        signature: signature,
        kind: product.kind);
  }

  @override
  Future<List<StoreReceipt>> inventory() async => _invoke(() async {
    final list = await _channel.invokeListMethod<dynamic>('inventory') ?? [];
    final receipts = <StoreReceipt>[];
    for (final item in list) {
      final receipt = _parseReceipt(item);
      if (receipt == null) throw const FormatException('Invalid inventory');
      receipts.add(receipt);
    }
    return receipts;
  });

  @override
  Future<CheckoutResult> purchase(PlusProduct product) async =>
      _invoke(() async {
    final result = await _channel
        .invokeMapMethod<String, dynamic>('purchase', {'sku': product.id});
    if (result?['status'] == 'cancelled') {
      return const CheckoutResult(CheckoutResultKind.cancelled);
    }
    if (result?['status'] == 'alreadyOwned') {
      return const CheckoutResult(CheckoutResultKind.alreadyOwned);
    }
    final receipt = _parseReceipt(result?['receipt']);
    if (result?['status'] != 'completed' ||
        receipt == null ||
        receipt.productId != product.id) {
      throw const FormatException('Unverified purchase response');
    }
    return CheckoutResult(CheckoutResultKind.completed, receipt);
  });

  @override
  Future<VerifiedSnapshot> acceptSignedGrant(String token) async =>
      _invoke(() async => _snapshot(
          await _channel.invokeMapMethod('acceptSignedGrant', {'grant': token})));

  @override
  Future<void> openStoreAccount() async =>
      _invoke(() => _channel.invokeMethod<void>('openStoreAccount'));
}
