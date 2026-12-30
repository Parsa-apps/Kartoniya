import 'package:flutter/material.dart';

import '../../core/services/app_haptics.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_motion.dart';
import '../../core/theme/app_theme.dart';
import 'cartoon_nav_icon.dart';

class KartoniyaNavItem {
  const KartoniyaNavItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
    this.kind,
  });

  final IconData icon;
  final IconData activeIcon;
  final String label;
  final CartoonNavKind? kind;
}

/// نوار پیمایش پایین اختصاصی کارتونیا: شناور، کاملاً گرد، با نشانگر
/// کشویی نرم و تعویض انیمیشنی آیکون‌ها.
class KartoniyaNavBar extends StatelessWidget {
  const KartoniyaNavBar({
    required this.items,
    required this.selectedIndex,
    required this.onSelected,
    super.key,
  });

  final List<KartoniyaNavItem> items;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDarkMode;
    final duration = context.motion.dur(AppMotion.soft);
    // گرادیان برند آبی روشن است؛ یا متن سرمه‌ای روی همان آبی شاد می‌نشیند
    // یا آبی کمی تیره می‌شود و متن سفید می‌ماند. هر دو مسیر >۴٫۵:۱.
    final illustrated = items.any((item) => item.kind != null);
    final accent = items[selectedIndex].kind?.accent ?? AppColors.sky;
    final surface = isDark ? AppColors.darkSurfaceAlt : Colors.white;
    final illustratedMarker =
        Color.alphaBlend(accent.withOpacity(.19), surface);
    final marker = AppColors.gradientAndText(AppColors.primaryGradient);
    final activeColor = illustrated
        ? AppColors.readableOn(illustratedMarker, context.primaryTextColor)
        : marker.foreground;

    return SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: MediaQuery.sizeOf(context).width < 360 ? 8 : 14,
        ),
        child: Container(
          decoration: BoxDecoration(
            color: surface,
            borderRadius: BorderRadius.circular(AppTheme.radiusXLarge),
            border: Border.all(color: context.softBorderColor),
            boxShadow: AppTheme.mediumShadow(context),
          ),
          height: illustrated ? 88 : 70,
          padding: EdgeInsets.all(illustrated ? 5 : 7),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final itemWidth = constraints.maxWidth / items.length;
              return Stack(
                children: [
                  AnimatedPositionedDirectional(
                    duration: duration,
                    curve: AppMotion.curvePop,
                    start: itemWidth * selectedIndex + 2,
                    top: 0,
                    bottom: 0,
                    width: itemWidth - 4,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: illustrated ? null : marker.gradient,
                        color: illustrated ? illustratedMarker : null,
                        border: illustrated
                            ? Border.all(
                                color: accent.withOpacity(.42), width: 1.3)
                            : null,
                        borderRadius:
                            BorderRadius.circular(AppTheme.radiusLarge),
                        boxShadow: AppTheme.glow(accent,
                            opacity: illustrated ? .14 : .38),
                      ),
                      child: const SizedBox.expand(),
                    ),
                  ),
                  Row(
                    children: [
                      for (var i = 0; i < items.length; i++)
                        Expanded(
                          child: _NavButton(
                            item: items[i],
                            selected: i == selectedIndex,
                            activeColor: activeColor,
                            duration: duration,
                            onTap: () {
                              if (i == selectedIndex) return;
                              AppHaptics.light();
                              onSelected(i);
                            },
                          ),
                        ),
                    ],
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _NavButton extends StatelessWidget {
  const _NavButton({
    required this.item,
    required this.selected,
    required this.activeColor,
    required this.duration,
    required this.onTap,
  });

  final KartoniyaNavItem item;
  final bool selected;
  final Color activeColor;
  final Duration duration;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final idleColor = item.kind == CartoonNavKind.buy
        ? AppColors.readableOn(
            context.isDarkMode ? AppColors.darkSurfaceAlt : Colors.white,
            context.isDarkMode ? AppColors.goldLight : AppColors.goldDark)
        : context.secondaryTextColor;
    return Semantics(
      button: true,
      selected: selected,
      label: item.label,
      onTap: onTap,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox.expand(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (item.kind != null)
                AnimatedScale(
                  duration: duration,
                  curve: selected ? Curves.easeOutBack : Curves.easeOut,
                  scale: selected ? 1.09 : .94,
                  child: LayoutBuilder(
                    builder: (context, constraints) => CartoonNavIcon(
                      kind: item.kind!,
                      size: constraints.maxWidth.clamp(34.0, 47.0),
                      selected: selected,
                    ),
                  ),
                )
              else
                AnimatedSwitcher(
                  duration: duration,
                  switchInCurve: AppMotion.curveStandard,
                  switchOutCurve: Curves.easeIn,
                  transitionBuilder: (child, animation) => FadeTransition(
                    opacity: animation,
                    child: ScaleTransition(
                      scale:
                          Tween<double>(begin: .75, end: 1).animate(animation),
                      child: child,
                    ),
                  ),
                  // AnimatedSwitcher needs a real child. Constructing the Icon
                  // inside transitionBuilder left it with no child to render.
                  child: Icon(
                    selected ? item.activeIcon : item.icon,
                    key: ValueKey(selected),
                    size: 26,
                    color: selected ? activeColor : idleColor,
                  ),
                ),
              SizedBox(height: item.kind == null ? 2 : 3),
              Flexible(
                child: AnimatedDefaultTextStyle(
                  duration: duration,
                  style: Theme.of(context).textTheme.labelSmall!.copyWith(
                        fontSize: item.kind == null ? 11.5 : 12,
                        color: selected ? activeColor : idleColor,
                        fontWeight:
                            selected ? FontWeight.w800 : FontWeight.w600,
                      ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(item.label, maxLines: 1),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
