import 'package:url_launcher/url_launcher.dart';

import 'store_distribution.dart';

/// نتیجهٔ تلاش برای بازکردن صفحهٔ رسمی «کارتونیا» در مایکت.
enum KartoniyaStoreLaunchResult { opened, failed }

typedef KartoniyaUrlLauncher = Future<bool> Function(
  Uri uri, {
  required LaunchMode mode,
});

/// بازکردن صفحهٔ خرید «کارتونیا» (`ir.parsaapps.kartoniya`) در مایکت.
///
/// ابتدا deeplink اختصاصی مایکت (`myket://details?id=ir.parsaapps.kartoniya`)
/// با `externalApplication` و سپس `platformDefault` امتحان می‌شود؛ اگر کاربر
/// مایکت نداشته باشد یا باز شدن آن ممکن نباشد، آدرس وب رسمی مایکت باز می‌شود.
/// هیچ پرداختی داخل خودِ اپ انجام نمی‌شود و هیچ لینکی به بستهٔ دیگری ندارد.
class KartoniyaStoreLauncher {
  KartoniyaStoreLauncher({KartoniyaUrlLauncher? launch})
      : _launch = launch ?? launchUrl;

  static const String packageId = 'ir.parsaapps.kartoniya';

  static final Uri storeUri = Uri.parse(isBazaarDistribution
      ? 'bazaar://details?id=$packageId'
      : 'myket://details?id=$packageId');

  static final Uri webStoreUri =
      Uri.parse(isBazaarDistribution
          ? 'https://cafebazaar.ir/app/$packageId'
          : 'https://myket.ir/app/$packageId');

  final KartoniyaUrlLauncher _launch;

  Future<KartoniyaStoreLaunchResult> open() async {
    final attempts = <(Uri, LaunchMode)>[
      (storeUri, LaunchMode.externalApplication),
      (storeUri, LaunchMode.platformDefault),
      (webStoreUri, LaunchMode.externalApplication),
      (webStoreUri, LaunchMode.platformDefault),
    ];
    for (final (uri, mode) in attempts) {
      try {
        if (await _launch(uri, mode: mode)) {
          return KartoniyaStoreLaunchResult.opened;
        }
      } catch (_) {
        // Intent ناموفق یا عدم نصب مایکت: گزینهٔ بعدی امتحان می‌شود.
      }
    }
    return KartoniyaStoreLaunchResult.failed;
  }
}
