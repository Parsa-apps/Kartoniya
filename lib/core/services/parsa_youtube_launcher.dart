import 'package:url_launcher/url_launcher.dart';

/// نتیجهٔ تلاش برای بازکردن کانال رسمی یوتیوب پارسا اپس.
enum ParsaYoutubeLaunchResult { opened, failed }

typedef ParsaYoutubeUrlLauncher = Future<bool> Function(
  Uri uri, {
  required LaunchMode mode,
});

/// بازکردن کانال رسمی یوتیوب Parsa Apps با برنامهٔ یوتیوب یا مرورگر.
///
/// نشانی کانال همان نشانی‌ای است که در وب‌سایت رسمی پارسا اپس
/// (`parsa-apps.github.io`) معرفی شده است؛ این لینک فقط یک مقصد خارجی
/// رسمی است و هیچ ویدیوی یوتیوبی داخل برنامه جاسازی یا پخش نمی‌شود.
class ParsaYoutubeLauncher {
  ParsaYoutubeLauncher({ParsaYoutubeUrlLauncher? launch})
      : _launch = launch ?? launchUrl;

  static final Uri channelUri = Uri.parse(
    'https://www.youtube.com/channel/UCYgu0wknOEbdI_zVhU-mhiA',
  );

  final ParsaYoutubeUrlLauncher _launch;

  Future<ParsaYoutubeLaunchResult> open() async {
    try {
      if (await _launch(channelUri, mode: LaunchMode.externalApplication)) {
        return ParsaYoutubeLaunchResult.opened;
      }
    } catch (_) {
      // بعضی سیستم‌ها برای Intent ناموفق exception می‌دهند؛ مرورگر را امتحان کن.
    }

    try {
      if (await _launch(channelUri, mode: LaunchMode.platformDefault)) {
        return ParsaYoutubeLaunchResult.opened;
      }
    } catch (_) {
      // شکست هر دو روش به UI برمی‌گردد تا پیام موفقیت اشتباه نشان داده نشود.
    }

    return ParsaYoutubeLaunchResult.failed;
  }
}
