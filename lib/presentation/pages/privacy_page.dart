import 'package:flutter/material.dart';

import '../../core/services/store_distribution.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../widgets/kartoniya_story_banner.dart';

/// In-product privacy explanation. It distinguishes on-device preferences
/// from the network connection required by third-party video providers.
class PrivacyPage extends StatelessWidget {
  const PrivacyPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('حریم خصوصی'),
        leading: IconButton(
          tooltip: 'بازگشت',
          onPressed: () => Navigator.of(context).maybePop(),
          icon: const Icon(Icons.arrow_forward_rounded),
        ),
      ),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 36),
              children: [
                const KartoniyaStoryBanner(
                  scene: KartoniyaScene.twilight,
                  height: 226,
                  eyebrow: 'برای والدین، با شفافیت',
                  title: 'اطلاعات خانواده مهم است',
                  subtitle: 'تنظیمات کارتونیا روی دستگاه شما می‌ماند.',
                  semanticLabel: 'پاندای فندقی در کتابخانهٔ مهتابی',
                ),
                const SizedBox(height: 18),
                Text(
                  'کارتونیا حساب کاربری یا همگام‌سازی ابری ندارد. '
                  'جست‌وجوی کارتون‌ها محلی است؛ برای پخش ویدئو، اتصال اینترنت و '
                  'سرویس آپارات لازم است.',
                  style: Theme.of(context).textTheme.bodyLarge,
                ),
                const SizedBox(height: 18),
                const _PrivacyCard(
                  icon: Icons.phone_android_rounded,
                  color: AppColors.sky,
                  title: 'چه چیزهایی روی همین دستگاه می‌ماند؟',
                  body: 'نام نمایشی اختیاری کودک، سن به سال (نه تاریخ تولد)، شمارهٔ '
                      'آواتار، حالت روشن/تاریک، تنظیم پخش خودکار، وضعیت آشنایی '
                      'اولیه، علاقه‌مندی‌ها، شناسهٔ قسمت‌های اخیراً بازشده، زمان '
                      'حضور روزانه در صفحهٔ پخش و سقف تماشای انتخابی والدین فقط '
                      'در حافظهٔ محلی دستگاه ذخیره می‌شوند. نام والد، عکس یا '
                      'تاریخ تولد کودک درخواست یا ذخیره نمی‌شود و کارتونیا این '
                      'داده‌ها را به سرور خودش نمی‌فرستد.',
                ),
                const SizedBox(height: 12),
                const _PrivacyCard(
                  icon: Icons.play_circle_outline_rounded,
                  color: AppColors.coral,
                  title: 'هنگام پخش چه ارتباطی برقرار می‌شود؟',
                  body:
                      'ویدئوهای این کاتالوگ از آپارات پخش می‌شوند. هنگام تماشا، '
                      'پخش‌کنندهٔ برنامه WebView اندروید را به صفحهٔ رسمی پخش '
                      'ویدئو در آپارات متصل می‌کند؛ بنابراین سرویس میزبان ممکن '
                      'است نشانی IP و اطلاعات فنی معمول اتصال را برای ارائهٔ '
                      'ویدئو دریافت کند و سیاست کوکی یا نمایش تبلیغ خودش را '
                      'اعمال نماید. نمایش تبلیغ در صفحهٔ پخش آپارات توسط همان '
                      'سرویس انجام می‌شود و در اختیار کارتونیا نیست.',
                ),
                const SizedBox(height: 12),
                const _PrivacyCard(
                  icon: Icons.shield_outlined,
                  color: AppColors.teal,
                  title: 'حفاظت و حذف داده‌ها',
                  body:
                      'از صفحهٔ «تنظیمات والدین» می‌توانید فهرست ادامهٔ تماشا '
                      '(به‌همراه قسمت‌های اخیراً بازشده) و علاقه‌مندی‌ها را با یک '
                      'لمس پاک کنید. با پاک‌کردن داده‌های برنامه از تنظیمات '
                      'Android یا حذف برنامه، همهٔ تنظیمات و داده‌های محلی '
                      'کارتونیا هم حذف می‌شوند.',
                ),
                const SizedBox(height: 12),
                const _PrivacyCard(
                  icon: Icons.favorite_outline_rounded,
                  color: AppColors.sky,
                  title: 'تماشا و دریافت نسخهٔ کامل',
                  body: isBazaarDistribution
                      ? 'خرید یک‌باره و دائمی نسخهٔ کامل از طریق پرداخت درون‌برنامه‌ای رسمی بازار انجام می‌شود. اطلاعات کارت بانکی یا رمز بانکی در کارتونیا دریافت یا ذخیره نمی‌شود. در نسخهٔ بررسی محلی، رسید امضاشدهٔ خرید و شناسهٔ محصول روی دستگاه با کلید عمومی فروشگاه بررسی و برای بازیابی دسترسی ذخیره می‌شوند. پس از نصب دوباره، با همان حساب بازار و گزینهٔ بازگردانی خرید می‌توانید دسترسی معتبر خود را بازیابی کنید.'
                      : '۲۱ کارتون در کارتونیا رایگان است و ۸۲ کارتون دیگر با «نسخهٔ کامل» (خرید یک‌باره و دائمی ۲۰ هزار تومان) باز می‌شوند. خرید با «پرداخت درون‌برنامه‌ای رسمی مایکت» درون خود برنامه و در محیط امن مایکت انجام می‌شود. اطلاعات کارت بانکی، رمز دوم یا رمز عبور بانکی به برنامهٔ کارتونیا نمی‌رسد و در آن دریافت یا ذخیره نمی‌شود. پس از پرداخت، فقط رسید خرید امضاشدهٔ مایکت برای فعال‌سازی دسترسی دائمی با کلید عمومی RSA برنامه در مایکت روی همین گوشی بررسی و ذخیره می‌شود و به سرور سازنده ارسال نمی‌شود. اگر برنامه حذف و دوباره نصب شود، با ورود به همان حساب مایکت و زدن «بازگردانی خرید» دسترسی خریداری‌شده بدون پرداخت دوباره بازیابی می‌شود.',
                ),
                const SizedBox(height: 12),
                const _PrivacyCard(
                  icon: Icons.visibility_outlined,
                  color: AppColors.violet,
                  title: 'ردیابی و تبلیغات در خود برنامه',
                  body: isBazaarDistribution
                      ? 'در برنامه ابزار تحلیل یا تبلیغات هدفمند کودک وجود ندارد. اتصال اینترنت برای پخش و برقراری ارتباط با فروشگاه جهت خرید و بازیابی آن استفاده می‌شود. سیاست حریم خصوصی میزبان ویدئو جداگانه اعمال می‌شود.'
                      : 'در خود برنامه حساب کاربری، تبلیغ‌افزار هدفمند کودک یا '
                      'ابزار تحلیل و ردیابی آنلاین وجود ندارد. تنها ارتباط '
                      'اینترنتی برنامه هنگام پخش کارتون به سرویس میزبان ویدئو '
                      '(آپارات) برقرار می‌شود که سیاست حریم خصوصی و تبلیغات '
                      'جداگانهٔ خود را دارد.',
                ),
                const SizedBox(height: 18),
                Text(
                  'این توضیح مربوط به رفتار همین نسخهٔ کارتونیاست؛ شرایط سرویس '
                  'میزبان ویدئو جداگانه اعمال می‌شود.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: context.secondaryTextColor,
                      ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PrivacyCard extends StatelessWidget {
  const _PrivacyCard({
    required this.icon,
    required this.color,
    required this.title,
    required this.body,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 42,
              height: 42,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: color.withOpacity(context.isDarkMode ? .18 : .12),
                borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
              ),
              child: Icon(icon, color: color, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 5),
                  Text(
                    body,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: context.secondaryTextColor,
                        ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
