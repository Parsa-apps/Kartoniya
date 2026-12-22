import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/navigation/app_routes.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_motion.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/fa_digits.dart';
import '../../data/providers/cartoons_provider.dart';
import '../../domain/cartoon_popularity.dart';
import '../widgets/cartoon_card.dart';
import '../widgets/cartoon_nav_icon.dart';
import '../widgets/shimmer_loader.dart';
import '../widgets/state_views.dart';
import 'cartoon_detail_page.dart';

/// Ranked discovery: the editorial preview picks appear first. The remaining
/// titles follow genuine available public-view metadata, never fake ratings.
class PopularPage extends ConsumerWidget {
  const PopularPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final catalogue = ref.watch(cartoonsProvider);
    return RefreshIndicator(
      color: AppColors.coral,
      onRefresh: () async {
        ref.invalidate(cartoonsProvider);
        try {
          await ref.read(cartoonsProvider.future);
        } catch (_) {
          // The error state provides an actionable retry.
        }
      },
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        slivers: [
          SliverToBoxAdapter(
            child: StaggeredReveal(
              index: 0,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
                child: _PopularHero(count: catalogue.valueOrNull?.length),
              ),
            ),
          ),
          catalogue.when(
            data: (items) {
              final ordered = rankedCartoons(items);
              if (ordered.isEmpty) {
                return const SliverToBoxAdapter(
                  child: EmptyStateView(
                    title: 'هنوز کارتونی آماده نیست',
                    message: 'کاتالوگ را بعداً دوباره بررسی کن.',
                    accent: AppColors.coral,
                  ),
                );
              }
              return SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 18),
                sliver: SliverGrid(
                  gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 220,
                    mainAxisSpacing: 14,
                    crossAxisSpacing: 14,
                    childAspectRatio: cartoonGridAspectRatio(
                  context,
                  maxCrossAxisExtent: 220,
                ),
                  ),
                  delegate: SliverChildBuilderDelegate(
                    (context, index) {
                      final cartoon = ordered[index];
                      return CartoonCard(
                        cartoon: cartoon,
                        rank: index + 1,
                        onTap: () => pushAppPage<void>(
                          context,
                          CartoonDetailPage(cartoon: cartoon),
                        ),
                      );
                    },
                    childCount: ordered.length,
                  ),
                ),
              );
            },
            loading: () => SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              sliver: SliverGrid(
                gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 220,
                  mainAxisSpacing: 14,
                  crossAxisSpacing: 14,
                  childAspectRatio: cartoonGridAspectRatio(
                  context,
                  maxCrossAxisExtent: 220,
                ),
                ),
                delegate: SliverChildBuilderDelegate(
                  (_, __) => const ShimmerCard(),
                  childCount: 6,
                ),
              ),
            ),
            error: (_, __) => SliverToBoxAdapter(
              child: ErrorStateView(
                title: 'فهرست پرمخاطب‌ها باز نشد',
                message: 'کاتالوگ را دوباره بررسی کن.',
                onRetry: () => ref.invalidate(cartoonsProvider),
              ),
            ),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 118)),
        ],
      ),
    );
  }
}

class _PopularHero extends StatelessWidget {
  const _PopularHero({required this.count});
  final int? count;

  @override
  Widget build(BuildContext context) {
    final fill =
        context.isDarkMode ? const Color(0xFF473047) : const Color(0xFFFFE9CF);
    final ink = AppColors.readableOn(
        fill, context.isDarkMode ? Colors.white : AppColors.deepInk);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: LinearGradient(
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
          colors: [
            fill,
            Color.alphaBlend(AppColors.coral.withOpacity(.12), fill)
          ],
        ),
        border: Border.all(color: AppColors.coral.withOpacity(.28)),
        boxShadow: AppTheme.softShadow(context),
      ),
      child: Row(
        children: [
          Container(
            width: 76,
            height: 85,
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(context.isDarkMode ? .07 : .56),
              borderRadius: BorderRadius.circular(24),
            ),
            alignment: Alignment.center,
            child: const CartoonNavIcon(
              kind: CartoonNavKind.popular,
              size: 67,
              selected: true,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'پرمخاطب‌ترین کارتون‌ها',
                  style: context.appText.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w900,
                    color: ink,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'سه انتخاب ویژه، سپس بر اساس بازدید عمومی ثبت‌شده؛ موارد بدون آمار در انتها.',
                  style: context.appText.bodySmall?.copyWith(color: ink),
                ),
                if (count != null)
                  Text('${toFaDigits('$count')} عنوان در کاتالوگ',
                      style: context.appText.labelSmall?.copyWith(color: ink)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
