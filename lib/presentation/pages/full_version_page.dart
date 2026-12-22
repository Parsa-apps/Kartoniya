import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/monetization/catalog.dart';
import '../../core/monetization/monetization_provider.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';

/// صفحهٔ «نسخهٔ کامل کارتونیا».
///
/// دسترسی یک‌بار برای همیشه به ۱۰۳ کارتون (۲۱ رایگان + ۸۲ کامل) و ۱۰۰ بازی
/// (۲۰ رایگان + ۸۰ کامل) می‌دهد. در بستهٔ غیرفروشگاهی یا وقتی درگاه پرداخت
/// فعال نیست، هیچ مبلغی از کاربر دریافت نمی‌شود و هیچ دسترسی از این صفحه باز
/// نمی‌شود؛ خرید واقعی فقط در بستهٔ رسمی عرضه‌شده از فروشگاه‌های مایکت و بازار
/// و فقط زمانی انجام می‌شود که وضعیت `checkoutAllowed` معتبر باشد.
class FullVersionPage extends ConsumerWidget {
  const FullVersionPage({super.key});

  void _showMessage(BuildContext context, String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(text),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 4),
        ),
      );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final m = ref.watch(monetizationProvider);
    String? price;
    for (final offer in m.offers) {
      if (offer.product.id == PlusProduct.lifetime.id &&
          offer.formattedPrice.trim().isNotEmpty) {
        price = offer.formattedPrice.trim();
      }
    }

    return Scaffold(
      backgroundColor: context.pageBackground,
      appBar: AppBar(
        title: const Text('نسخهٔ کامل کارتونیا'),
        leading: IconButton(
          tooltip: 'بازگشت',
          icon: const Icon(Icons.arrow_forward_rounded),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
      ),
      body: SafeArea(
        child: ListView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 36),
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(18, 20, 18, 18),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    AppColors.sky.withOpacity(context.isDarkMode ? .26 : .18),
                    AppColors.gold.withOpacity(context.isDarkMode ? .18 : .12),
                  ],
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                ),
                borderRadius: BorderRadius.circular(AppTheme.radiusXLarge),
                border: Border.all(color: context.softBorderColor),
              ),
              child: Column(
                children: [
                  Image.asset(
                    'asset/images/panda_cheer.webp',
                    width: 136,
                    height: 136,
                    fit: BoxFit.contain,
                    filterQuality: FilterQuality.medium,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'نسخهٔ کامل کارتونیا',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w900,
                        ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'یک‌بار برای همیشه؛ همراه با پیشی کوچولو در همهٔ قصه‌ها و بازی‌ها',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: context.secondaryTextColor,
                        ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            const _BenefitTile(
              icon: Icons.movie_rounded,
              title: '۱۰۳ کارتون',
              subtitle: '۲۱ رایگان + ۸۲ کامل',
            ),
            const SizedBox(height: 10),
            const _BenefitTile(
              icon: Icons.videogame_asset_rounded,
              title: '۱۰۰ بازی',
              subtitle: '۲۰ رایگان + ۸۰ کامل',
            ),
            const SizedBox(height: 10),
            const _BenefitTile(
              icon: Icons.all_inclusive_rounded,
              title: 'یک‌بار برای همیشه',
              subtitle: 'بدون اشتراک دوره‌ای و بدون هزینهٔ تکراری',
            ),
            if (price != null) ...[
              const SizedBox(height: 16),
              Center(
                child: Text(
                  'هزینهٔ یک‌بار: $price',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: AppColors.skyDeep,
                      ),
                ),
              ),
            ],
            const SizedBox(height: 18),
            if (!m.checkoutAllowed) ...[
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: context.surfaceColor,
                  borderRadius: BorderRadius.circular(AppTheme.radiusLarge),
                  border: Border.all(color: AppColors.teal.withOpacity(.35)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.storefront_rounded,
                      color: AppColors.tealDeep,
                      size: 26,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'نسخهٔ کامل کارتونیا از طریق نسخهٔ رسمی در فروشگاه‌های مایکت و بازار عرضه می‌شود. '
                        'در این نسخه درگاه پرداخت فعال نیست و هیچ وجهی از شما دریافت نمی‌شود.',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              height: 1.7,
                            ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
            ],
            SizedBox(
              width: double.infinity,
              height: 54,
              child: FilledButton.icon(
                onPressed: m.busy
                    ? null
                    : () {
                        if (m.checkoutAllowed) {
                          ref
                              .read(monetizationProvider.notifier)
                              .buy(PlusProduct.lifetime.id);
                        } else {
                          _showMessage(
                            context,
                            'دریافت رسمی نسخهٔ کامل از طریق نسخهٔ عرضه‌شده در مایکت و بازار انجام می‌شود؛ '
                            'در این بسته هیچ وجهی کسر نمی‌شود.',
                          );
                        }
                      },
                icon: const Icon(Icons.auto_awesome_rounded),
                label: const Text('دریافت نسخهٔ کامل'),
                style: FilledButton.styleFrom(
                  shape: RoundedRectangleBorder(
                    borderRadius:
                        BorderRadius.circular(AppTheme.radiusMedium),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: OutlinedButton.icon(
                onPressed: m.busy
                    ? null
                    : () {
                        ref.read(monetizationProvider.notifier).restore();
                        if (!m.enabled) {
                          _showMessage(
                            context,
                            'بازیابی خرید در بستهٔ رسمی فروشگاه‌های مایکت و بازار فعال است.',
                          );
                        }
                      },
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('بازیابی خرید'),
                style: OutlinedButton.styleFrom(
                  shape: RoundedRectangleBorder(
                    borderRadius:
                        BorderRadius.circular(AppTheme.radiusMedium),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BenefitTile extends StatelessWidget {
  const _BenefitTile({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: context.surfaceColor,
        borderRadius: BorderRadius.circular(AppTheme.radiusLarge),
        border: Border.all(color: context.softBorderColor),
      ),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: AppColors.sky.withOpacity(context.isDarkMode ? .22 : .14),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, color: AppColors.skyDeep, size: 26),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w900,
                      ),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: context.secondaryTextColor,
                      ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
