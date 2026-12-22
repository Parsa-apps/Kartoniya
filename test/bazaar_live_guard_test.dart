import 'package:flutter_test/flutter_test.dart';
import 'package:kartoniya/core/monetization/billing_gateway.dart';
import 'package:kartoniya/core/monetization/catalog.dart';
import 'package:kartoniya/core/monetization/monetization_provider.dart';
import 'package:kartoniya/core/services/store_distribution.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('Paid Bazaar builds cannot restore or enable the QA preview unlock', () async {
    SharedPreferences.setMockInitialValues({
      MonetizationController.previewUnlockExpiryPrefsKey:
          DateTime.now().add(const Duration(hours: 1)).millisecondsSinceEpoch,
    });
    final controller = MonetizationController(
      enabled: false,
      gateway: const NativeBillingGateway(),
      server: const HttpsEntitlementServer(),
    );
    addTearDown(controller.dispose);
    expect(previewUnlockAllowed, isFalse);
    await controller.initialize();
    expect(controller.state.previewUnlocked, isFalse);
    await controller.setPreviewUnlocked(true);
    expect(controller.state.previewUnlocked, isFalse);
    expect(controller.state.fullAccess, isFalse);
  }, skip: !(isBazaarDistribution && paidStoreBuild));
}
