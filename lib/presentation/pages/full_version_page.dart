import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/monetization/catalog.dart';
import '../../core/monetization/monetization_provider.dart';
import '../../core/services/kartoniya_store_launcher.dart';
import '../../core/services/store_distribution.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_motion.dart';
import '../../core/theme/app_theme.dart';

/// صفحهٔ «نسخهٔ کامل کارتونیا» (فقط کارتون‌ها).
///
/// دسترسی یک‌بار برای همیشه به هر ۱۰۳ کارتون (۲۱ رایگان + ۸۲ کامل) می‌دهد.
/// در بستهٔ رسمی $distributionStoreName (`m.enabled == true`) خرید ۲۰ هزار تومانی با «پرداخت
/// درون‌برنامه‌ای رسمی $distributionStoreName» در خودِ برنامه انجام می‌شود و پس از تأیید امضای
/// رسید، قفل‌ها بلافاصله برای همیشه باز می‌شوند. فقط در بسته‌هایی که پرداخت
/// درون‌برنامه‌ای در آن‌ها فعال نیست، دکمهٔ اصلی به صفحهٔ برنامه در $distributionStoreName می‌برد.
class FullVersionPage extends ConsumerStatefulWidget {
  const FullVersionPage({super.key, this.storeLauncher});

  final KartoniyaStoreLauncher? storeLauncher;

  @override
  ConsumerState<FullVersionPage> createState() => _FullVersionPageState();
}

class _FullVersionPageState extends ConsumerState<FullVersionPage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _neonController;

  @override
  void initState() {
    super.initState();
    _neonController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
      value: 0,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (ref.read(monetizationProvider).enabled) {
        ref.read(monetizationProvider.notifier).refreshOffers();
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (context.motion.enabled && !_neonController.isAnimating) {
      if (_neonController.status != AnimationStatus.completed) {
        _neonController.forward(from: 0);
      }
    } else if (!context.motion.enabled) {
      _neonController.value = 1;
    }
  }

  Future<void> _buyWithStoreIap(BuildContext context) async {
    await ref.read(monetizationProvider.notifier).buy(PlusProduct.lifetime.id);
    if (!context.mounted) return;
    final after = ref.read(monetizationProvider);
    if (after.plusActive) {
      _showMessage(
        context,
        'تبریک! خرید شما تأیید شد و هر ۱۰۳ کارتون برای همیشه برای شما فعال شد.',
      );
    } else {
      _showMessage(
        context,
        after.message ??
            'خرید انجام نشد. لطفاً اتصال اینترنت و برنامهٔ رسمی $distributionStoreName را بررسی کرده و دوباره تلاش کنید.',
      );
    }
  }

  @override
  void dispose() {
    _neonController.dispose();
    super.dispose();
  }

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

  Future<void> _openStore(BuildContext context) async {
    final launcher = widget.storeLauncher ?? KartoniyaStoreLauncher();
    KartoniyaStoreLaunchResult result;
    try {
      result = await launcher.open();
    } catch (_) {
      result = KartoniyaStoreLaunchResult.failed;
    }
    if (!context.mounted) return;
    if (result == KartoniyaStoreLaunchResult.failed) {
      _showMessage(
        context,
        'باز کردن $distributionStoreName ممکن نشد؛ لطفاً اتصال اینترنت را بررسی کنید و دوباره تلاش کنید.',
      );
    }
  }

  Future<void> _restore(BuildContext context) async {
    final m = ref.read(monetizationProvider);
    if (!m.enabled) {
      _showMessage(
        context,
        'بازگردانی خرید در بستهٔ رسمی فروشگاه $distributionStoreName فعال است.',
      );
      return;
    }
    await ref.read(monetizationProvider.notifier).restore();
    if (!context.mounted) return;
    final after = ref.read(monetizationProvider);
    _showMessage(
      context,
      after.plusActive
          ? 'خرید شما با موفقیت بازیابی شد و نسخهٔ کامل فعال است.'
          : (after.phase == BillingPhase.unavailable
              ? 'اتصال به برنامهٔ $distributionStoreName برقرار نشد. لطفاً از نصب $distributionStoreName و وصل بودن اینترنت مطمئن شوید.'
              : 'خریدی برای بازگردانی در حساب $distributionStoreName شما پیدا نشد.'),
    );
  }

  @override
  Widget build(BuildContext context) {
    final m = ref.watch(monetizationProvider);
    final dark = context.isDarkMode;
    String? storePrice;
    for (final offer in m.offers) {
      if (offer.product.id == PlusProduct.lifetime.id &&
          offer.formattedPrice.trim().isNotEmpty) {
        storePrice = offer.formattedPrice.trim();
        break;
      }
    }
    return Scaffold(
      backgroundColor: context.pageBackground,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          tooltip: 'بازگشت',
          icon: const Icon(Icons.arrow_forward_rounded),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: const Text('نسخهٔ کامل کارتونیا'),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 36),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _HeroCard(),
                  const SizedBox(height: 22),
                  Text(
                    'مزایای نسخهٔ کامل',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontSize: 21,
                          fontWeight: FontWeight.w900,
                          color: dark
                              ? const Color(0xFFFFD79A)
                              : const Color(0xFF4A1D6E),
                        ),
                  ),
                  const SizedBox(height: 12),
                  const _BenefitTile(
                    icon: Icons.movie_rounded,
                    color: AppColors.sky,
                    title: '۱۰۳ کارتون',
                    subtitle: 'دنیای پر از قصه، شادی و ماجراجویی‌های کودکانه',
                  ),
                  const SizedBox(height: 10),
                  const _BenefitTile(
                    icon: Icons.verified_rounded,
                    color: AppColors.teal,
                    title: '۲۱ رایگان + ۸۲ کامل',
                    subtitle:
                        'باز شدن هر ۸۲ کارتون کامل در کنار ۲۱ کارتون رایگان',
                  ),
                  const SizedBox(height: 10),
                  const _BenefitTile(
                    icon: Icons.all_inclusive_rounded,
                    color: AppColors.coral,
                    title: 'یک‌بار برای همیشه',
                    subtitle:
                        'یک بار برای همیشه دسترسی دائمی؛ بدون اشتراک ماهانه و تمدید',
                  ),
                  const SizedBox(height: 10),
                  const _BenefitTile(
                    icon: Icons.family_restroom_rounded,
                    color: AppColors.violet,
                    title: 'تماشای امن برای کودک',
                    subtitle:
                        'با قفل والدین ریاضی، سینمای من و محدودیت ساعت تماشا',
                  ),
                  const SizedBox(height: 24),
                  AnimatedBuilder(
                    animation: _neonController,
                    builder: (context, child) {
                      final t = context.motion.enabled
                          ? Curves.easeOutCubic.transform(_neonController.value)
                          : 1.0;
                      final pulse = context.motion.enabled
                          ? Curves.elasticOut.transform(_neonController.value)
                          : 1.0;
                      final scale =
                          context.motion.enabled ? (0.86 + 0.14 * pulse) : 1.0;
                      return Opacity(
                        opacity: t.clamp(0.0, 1.0),
                        child: Transform.scale(
                          scale: scale.clamp(0.85, 1.06),
                          child: child,
                        ),
                      );
                    },
                    child: _PriceCard(
                      onPressed: (m.busy || m.plusActive ||
                          (isBazaarDistribution &&
                              (!m.enabled && storeRelease ||
                                  m.enabled && (!m.checkoutAllowed || storePrice == null))))
                          ? null
                          : (m.enabled
                              ? () => _buyWithStoreIap(context)
                              : () => _openStore(context)),
                      neonValue: _neonController.value,
                      priceText: isBazaarDistribution
                          ? (storePrice ?? 'دسترسی دائمی')
                          : 'فقط ۲۰ هزار تومان',
                      storePriceText: m.enabled && !isBazaarDistribution
                          ? storePrice
                          : null,
                      busy: m.busy,
                      owned: m.plusActive,
                      bottomNote: isBazaarDistribution && !m.enabled && storeRelease
                          ? 'خرید در حال حاضر در دسترس نیست'
                          : m.enabled
                          ? 'پرداخت با درگاه رسمی درون‌برنامه‌ای $distributionStoreName'
                          : 'اتصال مستقیم به صفحهٔ «کارتونیا» در $distributionStoreName',
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    isBazaarDistribution && !m.enabled && storeRelease
                        ? 'پرداخت هنوز فعال نشده است.'
                        : m.enabled
                        ? 'پرداخت درون‌برنامه‌ای درون همین برنامه و از طریق «درگاه پرداخت $distributionStoreName» انجام می‌شود. پس از تأیید معتبر خرید، کارتون‌های ویژه برای همیشه باز می‌شوند.'
                        : 'خرید امن از فروشگاه رسمی $distributionStoreName؛ پرداخت در خودِ $distributionStoreName انجام می‌شود، نه داخل برنامه.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: context.secondaryTextColor,
                          height: 1.7,
                        ),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: m.busy ? null : () => _restore(context),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 52),
                      foregroundColor: dark
                          ? const Color(0xFFFFD79A)
                          : const Color(0xFF4A1D6E),
                      side: BorderSide(
                        color: (dark
                                ? const Color(0xFFFFD79A)
                                : const Color(0xFF4A1D6E))
                            .withOpacity(.38),
                      ),
                    ),
                    icon: const Icon(Icons.restore_rounded),
                    label: const Text(
                      'بازگردانی خرید',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _HeroCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 22),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [
            Color(0xFF7C3AED),
            Color(0xFF4F46E5),
            Color(0xFF2563EB),
          ],
        ),
        borderRadius: BorderRadius.circular(28),
        boxShadow: AppTheme.glow(AppColors.violet, opacity: .32, lift: 12),
      ),
      child: Column(
        children: [
          Container(
            width: 76,
            height: 76,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const LinearGradient(
                colors: [Color(0xFFFFF3B0), Color(0xFFF6B93B)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFFFFD166).withOpacity(.45),
                  blurRadius: 24,
                  spreadRadius: 2,
                ),
              ],
            ),
            child: const Icon(
              Icons.lock_open_rounded,
              size: 40,
              color: Color(0xFF5B2D0B),
            ),
          ),
          const SizedBox(height: 14),
          const Text(
            'نسخهٔ کامل کارتونیا',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.white,
              fontSize: 25,
              fontWeight: FontWeight.w900,
              height: 1.3,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'همهٔ کارتون‌های دنیای رنگی کارتونیا در یک جا',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.white.withOpacity(.94),
              fontSize: 15,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _BenefitTile extends StatelessWidget {
  const _BenefitTile({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: context.surfaceColor,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: context.softBorderColor),
      ),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: color.withOpacity(.15),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: color, size: 28),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w900,
                        fontSize: 17.5,
                      ),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: context.secondaryTextColor,
                        height: 1.5,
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

class _PriceCard extends StatelessWidget {
  const _PriceCard({
    required this.onPressed,
    required this.neonValue,
    required this.priceText,
    this.storePriceText,
    required this.busy,
    required this.owned,
    required this.bottomNote,
  });

  final VoidCallback? onPressed;
  final double neonValue;
  final String priceText;
  final String? storePriceText;
  final bool busy;
  final bool owned;
  final String bottomNote;

  @override
  Widget build(BuildContext context) {
    final glow = 0.35 + 0.35 * neonValue;
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 24, 18, 20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xFF2A0E4F),
            Color(0xFF431574),
            Color(0xFF1C0938),
          ],
        ),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(
          color: const Color(0xFFFFD166).withOpacity(.78),
          width: 2.2,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFFFC93C).withOpacity(glow),
            blurRadius: 32,
            spreadRadius: 1.5,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
            decoration: BoxDecoration(
              color: const Color(0xFFFFD166).withOpacity(.16),
              borderRadius: BorderRadius.circular(100),
              border: Border.all(
                color: const Color(0xFFFFD166).withOpacity(.5),
              ),
            ),
            child: const Text(
              'پیشنهاد ویژه برای خانواده‌های کارتونیا',
              style: TextStyle(
                color: Color(0xFFFFE49A),
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(height: 16),
          Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                priceText,
                textAlign: TextAlign.center,
                maxLines: 1,
                style: TextStyle(
                  fontFamily: AppTheme.displayFontFamily,
                  fontWeight: FontWeight.w400,
                  fontSize: 44,
                  height: 1.15,
                  color: const Color(0xFFFFE38A),
                  shadows: [
                    Shadow(
                      color: const Color(0xFFFFB703)
                          .withOpacity(.95 * glow + .05),
                      blurRadius: 26,
                    ),
                    const Shadow(
                      color: Color(0xFFE85D04),
                      blurRadius: 10,
                    ),
                    const Shadow(
                      color: Colors.white,
                      blurRadius: 2,
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'برای دسترسی دائمی',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.w900,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 20),
          if (storePriceText != null && storePriceText!.isNotEmpty) ...[
            Text(
              'قیمت رسمی $distributionStoreName: ${storePriceText!} (معادل ۲۰ هزار تومان)',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.white.withOpacity(.9),
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 12),
          ],
          if (busy) ...[
            const LinearProgressIndicator(),
            const SizedBox(height: 12),
          ],
          SizedBox(
            width: double.infinity,
            height: 58,
            child: owned
                ? FilledButton.icon(
                    onPressed: null,
                    style: FilledButton.styleFrom(
                      disabledBackgroundColor: const Color(0xFF1D7A54),
                      disabledForegroundColor: Colors.white,
                      minimumSize: const Size(0, 58),
                      textStyle: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                      ),
                    ),
                    icon: const Icon(Icons.verified_rounded, size: 24),
                    label: const Text('نسخهٔ کامل فعال است'),
                  )
                : FilledButton.icon(
                    onPressed: onPressed,
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFFFFC93C),
                      foregroundColor: const Color(0xFF3B1C00),
                      disabledBackgroundColor:
                          const Color(0xFFFFC93C).withOpacity(.65),
                      disabledForegroundColor: const Color(0xFF3B1C00),
                      minimumSize: const Size(0, 58),
                      padding:
                          const EdgeInsets.symmetric(horizontal: 16),
                      textStyle: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                      ),
                      elevation: 0,
                    ),
                    icon: const Icon(Icons.shopping_bag_rounded, size: 24),
                    label: const Text('دریافت نسخهٔ کامل'),
                  ),
          ),
          const SizedBox(height: 10),
          Text(
            bottomNote,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.white.withOpacity(.85),
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
