import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/monetization/billing_gateway.dart';
import '../../core/monetization/catalog.dart';
import '../../core/monetization/monetization_provider.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/fa_digits.dart';
import '../../data/providers/cartoons_provider.dart';

/// Optional family offering; no price is guessed, no in-app ads, timers,
/// urgency or prompts in children's play flow. Native checkout is the only
/// payment flow, after explicit user confirmation.
class PlusPage extends ConsumerWidget {
  const PlusPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(monetizationProvider);
    final controller = ref.read(monetizationProvider.notifier);
    final titles = ref.watch(cartoonsProvider).valueOrNull ?? [];
    final freeCount = titles.where(isFreeCartoon).length;
    final paidCount = titles.length - freeCount;
    final storeName = state.store == StoreKind.bazaar
        ? 'بازار'
        : state.store == StoreKind.myket
            ? 'مایکت'
            : 'فروشگاه';
    final offered = {for (final offer in state.offers) offer.product.id: offer};
    return Scaffold(
        backgroundColor: context.pageBackground,
        appBar: AppBar(title: const Text('کارتونیا پلاس')),
        body: SafeArea(
            child: Center(
                child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 680),
                    child: ListView(
                        padding: const EdgeInsets.all(AppTheme.pageMargin),
                        children: [
                          Container(
                              padding: const EdgeInsets.all(20),
                              decoration: BoxDecoration(
                                  gradient: AppColors.coolGradient,
                                  borderRadius: BorderRadius.circular(24)),
                              child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(children: [
                                      const Icon(Icons.stars_rounded,
                                          color: Colors.white, size: 38),
                                      const SizedBox(width: 10),
                                      Expanded(
                                          child: Text(
                                              'خرید یک‌باره برای خانواده',
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .headlineSmall
                                                  ?.copyWith(
                                                      color: Colors.white,
                                                      fontWeight:
                                                          FontWeight.w800))),
                                    ]),
                                    const SizedBox(height: 12),
                                    Text('دسترسی دائمی به عنوان‌های پلاس',
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleLarge
                                            ?.copyWith(
                                                color: Colors.white,
                                                fontWeight: FontWeight.w800)),
                                    const SizedBox(height: 8),
                                    const Text(
                                        'انتخابی اختیاری برای خانواده؛ عنوان‌های رایگان، کنترل زمان تماشا و حریم خصوصی رایگان می‌مانند.',
                                        style: TextStyle(
                                            color: Colors.white, height: 1.7)),
                                  ])),
                          const SizedBox(height: 12),
                          Card(
                              child: Padding(
                                  padding: const EdgeInsets.all(16),
                                  child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(children: [
                                          Icon(
                                              state.enabled && state.plusActive
                                                  ? Icons.verified_rounded
                                                  : Icons.info_outline_rounded,
                                              color: AppColors.readableOn(
                                                  context.surfaceColor,
                                                  AppColors.tealDeep)),
                                          const SizedBox(width: 8),
                                          Expanded(
                                              child: Text(
                                                  state.enabled
                                                      ? state.plusActive
                                                          ? 'دسترسی دائمی فعال است'
                                                          : 'حساب پایه'
                                                      : 'نسخهٔ آزمایشی',
                                                  style: Theme.of(context)
                                                      .textTheme
                                                      .titleMedium))
                                        ]),
                                        const SizedBox(height: 6),
                                        Text(
                                            !state.enabled
                                                ? 'در این نسخه پرداخت غیرفعال است. عنوان‌های پلاس قفل‌اند؛ گزینهٔ بازبینی آزمایشی صرفاً برای بررسی محتواست.'
                                                : 'قیمت فقط از $storeName دریافت می‌شود. بعد از تأیید خرید، عنوان‌های دارای مجوز بدون تمدید باز می‌شوند.',
                                            style: Theme.of(context)
                                                .textTheme
                                                .bodyMedium),
                                        if (state.busy) ...[
                                          const SizedBox(height: 10),
                                          const LinearProgressIndicator()
                                        ],
                                        if (state.message != null) ...[
                                          const SizedBox(height: 8),
                                          Text(state.message!,
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .bodyMedium)
                                        ],
                                      ]))),
                          const SizedBox(height: 18),
                          Text(
                              '${toFaDigits('$freeCount')} عنوان رایگان · ${toFaDigits('$paidCount')} عنوان پلاس',
                              style: Theme.of(context).textTheme.titleLarge),
                          const SizedBox(height: 6),
                          const Text(
                              'یک‌بار خرید بدون هزینهٔ دوره‌ای. پخش ویدئوها نیازمند اینترنت و دسترسی میزبان است. عنوان‌های آزمایشی نه محصول فروشی هستند و نه تأیید تجاری شده‌اند.'),
                          const SizedBox(height: 10),
                          _ProductCard(
                              product: PlusProduct.lifetime,
                              offer: offered[PlusProduct.lifetime.id],
                              state: state,
                              gameCount: paidCount,
                              onBuy: () => _confirm(context, ref,
                                  offered[PlusProduct.lifetime.id]!)),
                          const SizedBox(height: 12),
                          OutlinedButton.icon(
                              onPressed: state.enabled && !state.busy
                                  ? controller.restore
                                  : null,
                              icon: const Icon(Icons.restore_rounded),
                              label: const Text('بازیابی خریدها')),
                          const SizedBox(height: 8),
                          OutlinedButton.icon(
                              onPressed: state.enabled &&
                                      state.store != null &&
                                      !state.busy
                                  ? controller.manage
                                  : null,
                              icon: const Icon(Icons.manage_accounts_outlined),
                              label: const Text('حساب خرید در فروشگاه')),
                          const SizedBox(height: 10),
                          const Text(
                              'با همان حساب و همان فروشگاه خرید قبلی را بازیابی کنید. پس از حذف برنامه یا تعویض دستگاه، بازیابی آنلاین لازم است.',
                              textAlign: TextAlign.center),
                          const SizedBox(height: 10),
                          const Text(
                              'کارتونیا پرداخت مستقیم یا تبلیغات هدفمند کودک ندارد. نمایش تبلیغ در پخش‌کنندهٔ بیرونی تحت اختیار میزبان ویدئو است.',
                              textAlign: TextAlign.center),
                        ])))));
  }

  Future<void> _confirm(
      BuildContext context, WidgetRef ref, StoreOffer offer) async {
    final yes = await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
              title: Text(offer.product.title),
              content: Text(
                  'مبلغ نمایش‌داده‌شده توسط فروشگاه: ${offer.formattedPrice}\n'
                  'جزئیات نهایی و تأیید پرداخت در خود فروشگاه انجام می‌شود.'),
              actions: [
                TextButton(
                    onPressed: () => Navigator.of(dialog).pop(false),
                    child: const Text('انصراف')),
                FilledButton(
                    onPressed: () => Navigator.of(dialog).pop(true),
                    child: const Text('ادامه به فروشگاه')),
              ],
            ));
    if (yes == true && context.mounted) {
      await ref.read(monetizationProvider.notifier).buy(offer.product.id);
    }
  }
}

class _ProductCard extends StatelessWidget {
  const _ProductCard(
      {required this.product,
      required this.offer,
      required this.state,
      required this.onBuy,
      this.gameCount});
  final PlusProduct product;
  final StoreOffer? offer;
  final MonetizationState state;
  final int? gameCount;
  final VoidCallback onBuy;
  @override
  Widget build(BuildContext context) {
    final owned = state.owns(product);
    final allowed = state.enabled &&
        !state.busy &&
        state.checkoutAllowed &&
        state.purchasableIds.contains(product.id) &&
        offer != null &&
        !owned;
    return Card(
        margin: const EdgeInsets.only(bottom: 10),
        child: Padding(
            padding: const EdgeInsets.all(14),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                        color: AppColors.violet.withOpacity(.12),
                        borderRadius: BorderRadius.circular(12)),
                    child: Icon(
                        product.kind == PlusProductKind.offlinePack
                            ? Icons.extension_rounded
                            : Icons.stars_rounded,
                        color: AppColors.readableOn(
                            context.surfaceColor, AppColors.violet))),
                const SizedBox(width: 12),
                Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      Text(product.title,
                          style: Theme.of(context).textTheme.titleMedium),
                      const SizedBox(height: 4),
                      Text(product.description,
                          style: Theme.of(context).textTheme.bodyMedium),
                      if (gameCount != null && gameCount! > 0)
                        Text('${toFaDigits('$gameCount')} عنوان پلاس',
                            style: Theme.of(context).textTheme.bodySmall),
                    ])),
              ]),
              const SizedBox(height: 12),
              Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                        owned
                            ? 'دسترسی معتبر است'
                            : offer?.formattedPrice ??
                                'قیمت پس از اتصال به فروشگاه',
                        style: Theme.of(context).textTheme.titleMedium),
                    if (state.enabled && !owned)
                      FilledButton(
                          onPressed: allowed ? onBuy : null,
                          child: const Text('ادامه به خرید')),
                    if (!state.enabled) const Text('خرید آزمایشی غیرفعال است'),
                  ]),
            ])));
  }
}
