// ignore_for_file: unused_import, unused_local_variable, unused_field, prefer_final_fields, dangling_library_doc_comments, deprecated_member_use, curly_braces_in_flow_control_structures, prefer_const_constructors, prefer_const_literals_to_create_immutables, prefer_const_declarations, unnecessary_null_comparison, invalid_constant, undefined_method, missing_required_argument, undefined_named_parameter
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_motion.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/fa_digits.dart';
import '../../data/models/cartoon_model.dart';
import '../../core/monetization/catalog.dart';
import '../../core/monetization/monetization_provider.dart';
import '../../domain/cartoon_popularity.dart';
import '../../data/models/content_source.dart';
import '../../data/providers/cartoons_provider.dart';
import 'animated_progress.dart';
import 'cartoon_artwork.dart';
import 'favorite_button.dart';
import '../pages/full_version_page.dart';

/// کارت یکپارچهٔ کاتالوگ: پوستر واقعی، وضعیت علاقه‌مندی، رده سنی، امتیاز و
/// درصد واقعی ادامهٔ تماشا. برای شبکهٔ ستونی، ردیف‌های افقی و نتایج جست‌وجو.
///
/// ساختار بصری در همهٔ برگه‌ها یکی است تا کاربر بین خانه، دسته‌ها، جست‌وجو و
/// علاقه‌مندی‌ها جابه‌جایی حس نکند. کارت هیچ انیمیشن دائمی ندارد؛ فقط فشردن
/// (PressableScale) و نوار پیشرفت نرم‌اند.
class CartoonCard extends ConsumerWidget {
  const CartoonCard({
    super.key,
    required this.cartoon,
    required this.onTap,
    this.compact = false,
    this.showProgress = true,
    this.rank,
  });

  final CartoonModel cartoon;
  final VoidCallback onTap;
  final bool compact;
  final bool showProgress;
  final int? rank;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isFavorite = ref.watch(favoritesProvider).contains(cartoon.id);
    final categoryColor = AppColors.categoryColor(cartoon.category);
    final int? views = publicViews(cartoon);
    final viewCount = views ?? 0;
    final hasViews = viewCount > 0;
    final hasFullAccess =
        ref.watch(monetizationProvider.select((m) => m.fullAccess));
    final accessLabel = isFreeCartoon(cartoon) || hasFullAccess
        ? 'رایگان'
        : 'نسخهٔ کامل';
    final progress =
        showProgress ? _maxProgress(ref.watch(watchHistoryProvider)) : 0.0;

    return Semantics(
      button: true,
      label: '${cartoon.title}، ${cartoon.category}'
          '${hasViews ? '، ${toFaDigits('$views')} بازدید' : ''}، $accessLabel',
      child: PressableScale(
        onTap: onTap,
        pressedScale: .965,
        child: Container(
          decoration: BoxDecoration(
            color: context.surfaceColor,
            borderRadius: BorderRadius.circular(AppTheme.radiusLarge - 2),
            border: Border.all(color: context.softBorderColor),
            boxShadow: AppTheme.softShadow(context),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(AppTheme.radiusLarge - 2),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Stack(
                  children: [
                    AspectRatio(
                      aspectRatio: compact ? 1.5 : 1.36,
                      child: CartoonArtwork(
                        cartoon: cartoon,
                        borderRadius: 0,
                        showPlayAffordance: false,
                        showAgeBadge: false,
                      ),
                    ),
                    // جلای نور از لبهٔ بالا؛ همان جهت نور کارت و سایه‌ها.
                    PositionedDirectional(
                      top: 0,
                      start: 0,
                      end: 0,
                      height: 42,
                      child: IgnorePointer(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                Colors.white.withOpacity(.18),
                                Colors.white.withOpacity(0),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    PositionedDirectional(
                      top: 8,
                      start: 8,
                      child: FavoriteButton(
                        isFavorite: isFavorite,
                        size: 32,
                        iconSize: 17,
                        tooltip: isFavorite
                            ? 'حذف از علاقه‌مندی‌ها'
                            : 'افزودن به علاقه‌مندی‌ها',
                        onPressed: () => ref
                            .read(favoritesProvider.notifier)
                            .toggle(cartoon.id),
                      ),
                    ),

                    PositionedDirectional(
                      bottom: 8,
                      end: 8,
                      child: !cartoon.verification.isPlayable
                          ? Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 5),
                              decoration: BoxDecoration(
                                color: const Color(0xFF3B4A5A),
                                borderRadius: BorderRadius.circular(11),
                              ),
                              child: const Text(
                                'به‌زودی',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            )
                          : isFreeCartoon(cartoon) || hasFullAccess
                              ? Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 10, vertical: 5),
                                  decoration: BoxDecoration(
                                    gradient: const LinearGradient(
                                      colors: [
                                        Color(0xFF00A884),
                                        Color(0xFF00896C),
                                      ],
                                    ),
                                    borderRadius: BorderRadius.circular(11),
                                    boxShadow: const [
                                      BoxShadow(
                                        color: Colors.black26,
                                        blurRadius: 6,
                                        offset: Offset(0, 2),
                                      ),
                                    ],
                                  ),
                                  child: Text(
                                    isFreeCartoon(cartoon) ? 'رایگان' : 'فعال',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                )
                              : Tooltip(
                                  message: 'دسترسی به نسخهٔ کامل',
                                  child: Semantics(
                                    button: true,
                                    label: 'قفل نسخهٔ کامل',
                                    child: GestureDetector(
                                      behavior: HitTestBehavior.opaque,
                                      onTap: () {
                                        Navigator.of(context).push<void>(
                                          MaterialPageRoute<void>(
                                            builder: (_) =>
                                                const FullVersionPage(),
                                          ),
                                        );
                                      },
                                      child: Container(
                                        width: 46,
                                        height: 46,
                                        alignment: Alignment.center,
                                        decoration: BoxDecoration(
                                          gradient: const LinearGradient(
                                            begin: Alignment.topLeft,
                                            end: Alignment.bottomRight,
                                            colors: [
                                              Color(0xFFFFF4B8),
                                              Color(0xFFFFD24A),
                                              Color(0xFFE8960C),
                                            ],
                                          ),
                                          borderRadius:
                                              BorderRadius.circular(16),
                                          border: Border.all(
                                            color: Colors.white.withOpacity(.95),
                                            width: 2,
                                          ),
                                          boxShadow: [
                                            BoxShadow(
                                              color: const Color(0xFFFFB703)
                                                  .withOpacity(.62),
                                              blurRadius: 14,
                                              spreadRadius: 1,
                                              offset: const Offset(0, 3),
                                            ),
                                            const BoxShadow(
                                              color: Colors.black38,
                                              blurRadius: 6,
                                              offset: Offset(0, 3),
                                            ),
                                          ],
                                        ),
                                        child: const Icon(
                                          Icons.lock_rounded,
                                          size: 28,
                                          color: Color(0xFF4A2600),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                    ),
                    if (rank != null)
                      PositionedDirectional(
                        bottom: 8,
                        start: 8,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 7, vertical: 3),
                          decoration: BoxDecoration(
                            color: Colors.black.withOpacity(.62),
                            borderRadius: BorderRadius.circular(9),
                            border: Border.all(
                              color: AppColors.goldLight.withOpacity(.65),
                            ),
                          ),
                          child: Text(
                            toFaDigits('#$rank'),
                            style: const TextStyle(
                              color: AppColors.goldLight,
                              fontSize: 12,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ),
                    if (cartoon.ageRange.trim().isNotEmpty)
                      PositionedDirectional(
                        top: 9,
                        end: 9,
                        child: _AgeBadge(ageRange: cartoon.ageRange),
                      ),
                    if (progress > 0 && cartoon.verification.isPlayable)
                      PositionedDirectional(
                        bottom: 0,
                        start: 0,
                        end: 0,
                        child: AnimatedProgressBar(
                          value: progress,
                          color: AppColors.gold,
                          height: 5,
                          background: Colors.black.withOpacity(.35),
                        ),
                      ),
                  ],
                ),
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      10,
                      compact ? 6 : 8,
                      10,
                      compact ? 7 : 9,
                    ),
                    child: MediaQuery.withClampedTextScaling(
                      maxScaleFactor: 1.25,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.start,
                        children: [
                          Text(
                            cartoon.title,
                            maxLines: compact ? 1 : 2,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context)
                                .textTheme
                                .titleMedium
                                ?.copyWith(
                                  fontSize: compact ? 14.5 : 15.5,
                                  fontWeight: FontWeight.w800,
                                  height: 1.3,
                                ),
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Flexible(
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2.5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: categoryColor.withOpacity(.14),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    cartoon.category,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelLarge
                                        ?.copyWith(
                                          color: AppColors.readableOn(
                                            Theme.of(context)
                                                    .cardTheme
                                                    .color ??
                                                Theme.of(context)
                                                    .colorScheme
                                                    .surface,
                                            categoryColor,
                                          ),
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w700,
                                        ),
                                  ),
                                ),
                              ),
                              if (hasViews) ...[
                                const SizedBox(width: 6),
                                const Icon(
                                  Icons.visibility_rounded,
                                  color: AppColors.gold,
                                  size: 15,
                                ),
                                const SizedBox(width: 2),
                                Text(
                                  toFaDigits(viewCount >= 1000000
                                      ? '${(viewCount / 1000000).toStringAsFixed(1)}م'
                                      : viewCount >= 1000
                                          ? '${(viewCount / 1000).toStringAsFixed(1)}ه'
                                          : '$views'),
                                  style: Theme.of(context)
                                      .textTheme
                                      .labelLarge
                                      ?.copyWith(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                ),
                              ],
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  double _maxProgress(Map<String, double> history) {
    var max = 0.0;
    for (final episode in cartoon.episodes) {
      final value = history[episode.id] ?? 0.0;
      if (value > max) max = value;
    }
    return max;
  }
}

/// ضریب بزرگ‌نمایی متن سیستم، محدود به ۱ تا ۱٫۴.
///
/// با «اندازهٔ فونت» بزرگ‌تر، ناحیهٔ اطلاعات کارت هم بزرگ‌تر می‌شود تا متن
/// عنوان/دسته سرریز نکند؛ در حالت عادی مقدارش دقیقاً ۱ است و چیدمان قبلی
/// دست‌نخورده می‌ماند.
double cartoonTextScale(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.4).toDouble();

/// ارتفاع ریل افقی کارت‌ها؛ با متن بزرگ هم‌راستا بزرگ می‌شود.
double cartoonRailHeight(BuildContext context) =>
    216 * cartoonTextScale(context);

/// عرض کارت داخل ریل افقی؛ با متن بزرگ هم‌راستا بزرگ می‌شود.
double cartoonRailWidth(BuildContext context) =>
    172 * cartoonTextScale(context);

/// نسبت ابعاد کارت در گریدهای ستونی.
///
/// ارتفاع ناحیهٔ متن (≈۸۶px در حالت عادی) با اندازهٔ متن سیستم بزرگ می‌شود
/// و عرض کاشی از خود گرید محاسبه می‌شود؛ بنابراین روی گوشی ۳۲۰px هم عنوان
/// و ردیف دسته/امتیاز جا می‌شوند و روی گوشی بزرگ‌تر فضای خالی زیر کارت
/// ایجاد نمی‌شود.
double cartoonGridAspectRatio(
  BuildContext context, {
  double maxCrossAxisExtent = 210,
  double crossAxisSpacing = 14,
  double horizontalPadding = AppTheme.pageMargin * 2,
}) {
  final crossExtent = (MediaQuery.sizeOf(context).width - horizontalPadding)
      .clamp(1.0, double.infinity)
      .toDouble();
  final columns = math
      .max(
        1,
        (crossExtent / (maxCrossAxisExtent + crossAxisSpacing)).ceil(),
      )
      .toDouble();
  final tileWidth = ((crossExtent - crossAxisSpacing * (columns - 1)) / columns)
      .clamp(1.0, double.infinity)
      .toDouble();
  // پانویس کارت با withClampedTextScaling(maxScaleFactor: 1.25) مقیاس را سقف می‌زند.
  final footerScale =
      MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.25).toDouble();
  final posterHeight = math.max(1.0, (tileWidth - 2) / 1.36);
  final footerBudget = (2 * 15.5 * 1.3 * footerScale) +
      6 +
      (5 + 11.5 * 1.3 * footerScale) +
      17 +
      26;
  final cellHeight = posterHeight + footerBudget + 4;
  return tileWidth / cellHeight;
}

class _AgeBadge extends StatelessWidget {
  const _AgeBadge({required this.ageRange});

  final String ageRange;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(.42),
        borderRadius: BorderRadius.circular(AppTheme.radiusCircular),
        border: Border.all(color: Colors.white.withOpacity(.22)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.child_care_rounded,
            size: 13,
            color: Colors.white,
          ),
          const SizedBox(width: 3),
          Text(
            toFaDigits(ageRange),
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: Colors.white,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                ),
          ),
        ],
      ),
    );
  }
}

/// هدر کوتاه یک ردیف (عنوان + توضیح) که در خانه استفاده می‌شود.
class RowSectionTitle extends StatelessWidget {
  const RowSectionTitle({
    required this.title,
    required this.emoji,
    super.key,
    this.trailing,
  });

  final String title;
  final String emoji;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppTheme.pageMargin),
      child: Row(
        children: [
          Text(emoji, style: const TextStyle(fontSize: 18)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(title, style: Theme.of(context).textTheme.titleLarge),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

/// برچسب‌های اطلاعاتی یکپارچه (امتیاز، مدت، سن، تعداد قسمت).
class InfoPill extends StatelessWidget {
  const InfoPill({
    required this.icon,
    required this.text,
    super.key,
    this.color,
  });

  final IconData icon;
  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final pillColor = color ?? context.secondaryTextColor;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
      decoration: BoxDecoration(
        color: pillColor.withOpacity(.12),
        borderRadius: BorderRadius.circular(AppTheme.radiusCircular),
        border: Border.all(color: pillColor.withOpacity(.22)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: pillColor, size: 15),
          const SizedBox(width: 5),
          Text(
            text,
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  color: pillColor,
                  fontSize: 12,
                ),
          ),
        ],
      ),
    );
  }
}
