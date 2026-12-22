import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_motion.dart';
import '../../core/theme/app_theme.dart';

/// سرتیتر بخش‌های خانه و صفحات.
///
/// مدالیون رنگی بزرگ‌تر با حلقهٔ طلایی که یک‌بار پس از ظهور می‌چرخد (حرکت
/// محدود، بدون `repeat` دائمی تا `pumpAndSettle` در تست‌ها هرگز قفل نشود)،
/// عنوان درشت و خوانا، زیرعنوان و دکمهٔ «همه» با متن کنتراست‌شده.
class SectionHeader extends StatefulWidget {
  const SectionHeader({
    required this.title,
    super.key,
    this.subtitle,
    this.actionLabel,
    this.onAction,
    this.icon,
    this.emoji,
    this.accent = AppColors.sky,
    this.padding = const EdgeInsets.fromLTRB(
      AppTheme.pageMargin,
      AppTheme.spacingLg,
      AppTheme.pageMargin,
      AppTheme.spacingSm + 4,
    ),
  });

  final String title;
  final String? subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;
  final IconData? icon;
  final String? emoji;
  final Color accent;
  final EdgeInsetsGeometry padding;

  @override
  State<SectionHeader> createState() => _SectionHeaderState();
}

class _SectionHeaderState extends State<SectionHeader>
    with SingleTickerProviderStateMixin {
  late final AnimationController _haloController;

  @override
  void initState() {
    super.initState();
    _haloController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
      value: 1,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (context.motion.enabled) {
      if (_haloController.status != AnimationStatus.completed) {
        _haloController.forward(from: 0);
      }
    } else {
      _haloController.stop(canceled: false);
      _haloController.value = 1;
    }
  }

  @override
  void dispose() {
    _haloController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final hasBadge = widget.icon != null || widget.emoji != null;
    final actionColor =
        AppColors.readableOn(context.surfaceColor, widget.accent);
    return Padding(
      padding: widget.padding,
      child: Row(
        children: [
          if (hasBadge)
            AnimatedBuilder(
              animation: _haloController,
              builder: (context, child) {
                final t = context.motion.enabled ? _haloController.value : 1.0;
                return SizedBox(
                  width: 48,
                  height: 48,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      CustomPaint(
                        size: const Size(48, 48),
                        painter: _GoldenHaloPainter(progress: t),
                      ),
                      child!,
                    ],
                  ),
                );
              },
              child: Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  gradient: AppColors.tileGradient(widget.accent),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: Colors.white.withOpacity(.55),
                    width: 1.2,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: widget.accent.withOpacity(.28),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: widget.emoji != null
                    ? Text(
                        widget.emoji!,
                        style: const TextStyle(fontSize: 21, height: 1),
                      )
                    : Icon(
                        widget.icon,
                        color: AppColors.fillAndText(widget.accent)
                            .foreground,
                        size: 22,
                      ),
              ),
            )
          else
            Container(
              width: 8,
              height: 32,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [Color.lerp(widget.accent, Colors.white, .25)!, widget.accent],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
                borderRadius: BorderRadius.circular(6),
              ),
            ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontSize: 21,
                        height: 1.25,
                        fontWeight: FontWeight.w900,
                        color: AppColors.readableOn(
                          context.pageBackground,
                          context.primaryTextColor,
                        ),
                      ),
                ),
                if (widget.subtitle != null)
                  Text(
                    widget.subtitle!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          fontSize: 13,
                          height: 1.3,
                          color: context.secondaryTextColor,
                        ),
                  ),
              ],
            ),
          ),
          if (widget.actionLabel != null)
            PressableScale(
              onTap: widget.onAction,
              enableHaptics: false,
              pressedScale: .94,
              child: Container(
                padding: const EdgeInsetsDirectional.only(
                  start: 12,
                  end: 7,
                  top: 7,
                  bottom: 7,
                ),
                decoration: BoxDecoration(
                  color: widget.accent.withOpacity(context.isDarkMode ? .20 : .13),
                  borderRadius: BorderRadius.circular(AppTheme.radiusCircular),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      widget.actionLabel!,
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                            color: actionColor,
                            fontWeight: FontWeight.w800,
                            fontSize: 13.5,
                            height: 1.2,
                          ),
                    ),
                    const SizedBox(width: 2),
                    Icon(
                      Icons.chevron_left_rounded,
                      size: 19,
                      color: actionColor,
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _GoldenHaloPainter extends CustomPainter {
  const _GoldenHaloPainter({required this.progress});

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final angle = progress * math.pi * 4;
    // نور نرم طلایی پشت مدالیون که پس از پایان انیمیشن هم باقی می‌ماند.
    final glowPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          const Color(0xFFFFD54F).withOpacity(.32),
          const Color(0xFFFFD54F).withOpacity(.06),
          Colors.transparent,
        ],
      ).createShader(Rect.fromCircle(center: c, radius: size.width / 2));
    canvas.drawCircle(c, size.width / 2, glowPaint);

    // کمانی طلایی که می‌چرخد.
    final arcPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 2.6
      ..color = AppColors.gold.withOpacity(.82);
    canvas.drawArc(
      Rect.fromCircle(center: c, radius: size.width * .46),
      angle - math.pi / 2,
      math.pi * 1.25,
      false,
      arcPaint,
    );
    final arc2 = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 2
      ..color = const Color(0xFFFFF3B0).withOpacity(.9);
    canvas.drawArc(
      Rect.fromCircle(center: c, radius: size.width * .46),
      angle + math.pi * .8,
      math.pi * .38,
      false,
      arc2,
    );
  }

  @override
  bool shouldRepaint(covariant _GoldenHaloPainter oldDelegate) =>
      oldDelegate.progress != progress;
}

/// نسخهٔ سبک سربرگ برای داخل کارت‌ها و بخش‌های فشرده.
class MiniSectionLabel extends StatelessWidget {
  const MiniSectionLabel({
    required this.title,
    super.key,
    this.icon,
    this.color = AppColors.skyDeep,
  });

  final String title;
  final IconData? icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[
          Icon(icon, size: 17, color: color),
          const SizedBox(width: 5),
        ],
        Text(
          title,
          style: Theme.of(context).textTheme.labelLarge?.copyWith(
                color: AppColors.readableOn(context.surfaceColor, color),
                fontWeight: FontWeight.w800,
                fontSize: 14.5,
                letterSpacing: 0,
              ),
        ),
      ],
    );
  }
}
