import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import 'cartoon_nav_icon.dart';

/// شاخص برگهٔ فعال در پوستهٔ خانه (`HomePage`)؛ راهنمای پیشی کوچولو در هر صفحه
/// می‌تواند با تغییر آن کاربر را به برگهٔ درخواستی ببرد.
final ValueNotifier<int> kartoniyaShellTab = ValueNotifier<int>(0);

/// A bundled, illustrated greeting character. Only the illustration is
/// shipped; it contains no profile data and never needs a network request.
class KartoniyaGuideSticker extends StatelessWidget {
  const KartoniyaGuideSticker({
    required this.width,
    required this.height,
    this.decorative = true,
    super.key,
  });

  static const assetPath = 'asset/images/kartoniya_guide.webp';
  final double width;
  final double height;
  final bool decorative;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      assetPath,
      width: width,
      height: height,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.medium,
      cacheHeight: (height * MediaQuery.devicePixelRatioOf(context))
          .clamp(120, 768)
          .round(),
      excludeFromSemantics: decorative,
      semanticLabel: decorative ? null : 'راهنمای کارتونی کارتونیا',
      errorBuilder: (_, __, ___) => SizedBox(
        width: width,
        height: height,
        child: const Center(
          child: Icon(Icons.waving_hand_rounded, color: AppColors.gold),
        ),
      ),
    );
  }
}

enum GuideDestination {
  popular,
  categories,
  search,
  favorites,
  cinema,
  parents
}

/// Compact, discoverable entrance beside the core home features.
class KartoniyaGuideCard extends StatelessWidget {
  const KartoniyaGuideCard({required this.onTap, super.key});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppTheme.radiusXLarge);
    return Material(
      color: context.surfaceColor,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(color: context.softBorderColor),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(8, 8, 14, 8),
          child: Row(
            children: [
              Container(
                width: 76,
                height: 88,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    colors: [
                      AppColors.sky.withOpacity(.26),
                      AppColors.sky.withOpacity(.06),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(AppTheme.radiusLarge),
                ),
                child: const KartoniyaGuideSticker(width: 60, height: 86),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('راهنمای کارتونیا',
                        style: context.appText.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w900)),
                    const SizedBox(height: 4),
                    Text(
                      'سلام! چه کارتونی دوست داری ببینیم؟',
                      style: context.appText.bodySmall
                          ?.copyWith(color: context.secondaryTextColor),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_left_rounded, color: context.scheme.primary),
            ],
          ),
        ),
      ),
    );
  }
}

Future<GuideDestination?> showKartoniyaGuide(BuildContext context) =>
    showModalBottomSheet<GuideDestination>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => const FractionallySizedBox(
        heightFactor: .86,
        child: _GuideSheet(),
      ),
    );

class _GuideSheet extends StatelessWidget {
  const _GuideSheet();

  static const _destinations = [
    (
      GuideDestination.popular,
      Icons.local_fire_department_rounded,
      AppColors.coral,
      'محبوب‌ها را ببین',
      'رتبه‌بندی کارتون‌های پرطرفدار'
    ),
    (
      GuideDestination.categories,
      Icons.grid_view_rounded,
      AppColors.sky,
      'دسته‌ها را ببین',
      'انیمیشن‌های رنگارنگ'
    ),
    (
      GuideDestination.search,
      Icons.search_rounded,
      AppColors.teal,
      'کارتون پیدا کن',
      'جست‌وجوی اسم یا موضوع'
    ),
    (
      GuideDestination.favorites,
      Icons.favorite_rounded,
      AppColors.pink,
      'دلخواه‌هایم',
      'کارتون‌هایی که دوست داری'
    ),
    (
      GuideDestination.cinema,
      Icons.movie_creation_rounded,
      AppColors.gold,
      'بریم سینما',
      'برنامهٔ تماشای کوتاه یا بلند'
    ),
    (
      GuideDestination.parents,
      Icons.family_restroom_rounded,
      AppColors.coral,
      'پروفایل و تنظیمات',
      'ظاهر و امکانات خانواده'
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
        children: [
          Row(
            children: [
              const KartoniyaGuideSticker(width: 75, height: 112),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('سلام دوست من!',
                        style: context.appText.headlineSmall
                            ?.copyWith(fontWeight: FontWeight.w900)),
                    Text(
                      'من راهنمای کارتونیا هستم. یکی از کارهای زیر رو انتخاب کن.',
                      style: context.appText.bodyMedium
                          ?.copyWith(color: context.secondaryTextColor),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'بستن راهنما',
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close_rounded),
              ),
            ],
          ),
          const SizedBox(height: 12),
          for (final (destination, icon, accent, label, subtitle)
              in _destinations)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Material(
                color: context.surfaceColor,
                shape: RoundedRectangleBorder(
                  side: BorderSide(color: context.softBorderColor),
                  borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
                ),
                child: ListTile(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
                  ),
                  leading: Container(
                    width: 44,
                    height: 44,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: Color.alphaBlend(
                          accent.withOpacity(.16), context.surfaceColor),
                      borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
                    ),
                    child: switch (destination) {
                      GuideDestination.popular => const CartoonNavIcon(
                          kind: CartoonNavKind.popular, size: 37),
                      GuideDestination.categories => const CartoonNavIcon(
                          kind: CartoonNavKind.categories, size: 37),
                      GuideDestination.search => const CartoonNavIcon(
                          kind: CartoonNavKind.search, size: 37),
                      GuideDestination.favorites => const CartoonNavIcon(
                          kind: CartoonNavKind.favorite, size: 37),
                      _ => Icon(icon,
                          color: AppColors.readableOn(
                              context.surfaceColor, accent)),
                    },
                  ),
                  title: Text(label,
                      style: const TextStyle(fontWeight: FontWeight.w800)),
                  subtitle: Text(subtitle),
                  trailing: const Icon(Icons.chevron_left_rounded),
                  onTap: () => Navigator.of(context).pop(destination),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
