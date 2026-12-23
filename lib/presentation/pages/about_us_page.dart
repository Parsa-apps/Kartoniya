import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/navigation/app_routes.dart';
import '../../core/services/app_haptics.dart';
import '../../core/services/store_distribution.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_motion.dart';
import '../../core/theme/app_theme.dart';
import '../widgets/kartoniya_story_banner.dart';
import '../widgets/parsa_brand.dart';
import 'privacy_page.dart';
import 'content_sources_page.dart';

/// صفحهٔ معرفی کارتونیا و برند Parsa Apps.
class AboutUsPage extends StatefulWidget {
  const AboutUsPage({super.key});

  @override
  State<AboutUsPage> createState() => _AboutUsPageState();
}

class _AboutUsPageState extends State<AboutUsPage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _aboutController;

  @override
  void initState() {
    super.initState();
    _aboutController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1650),
      value: 1,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (context.motion.enabled) {
      if (_aboutController.status != AnimationStatus.completed) {
        _aboutController.forward(from: 0);
      }
    } else {
      _aboutController.stop(canceled: false);
      _aboutController.value = 1;
    }
  }

  @override
  void dispose() {
    _aboutController.dispose();
    super.dispose();
  }

  Future<void> _openExternal(Uri uri, String label) async {
    AppHaptics.light();
    var ok = false;
    try {
      ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      ok = false;
    }
    if (!ok) {
      try {
        ok = await launchUrl(uri, mode: LaunchMode.platformDefault);
      } catch (_) {
        ok = false;
      }
    }
    if (!mounted || ok) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('باز کردن «$label» ممکن نشد؛ کمی بعد دوباره امتحان کنید.'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dark = context.isDarkMode;
    final plum = dark ? const Color(0xFFFFD79A) : const Color(0xFF4A1D6E);
    return Scaffold(
      backgroundColor: context.pageBackground,
      appBar: AppBar(
        title: const Text('دربارهٔ ما'),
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
            constraints: const BoxConstraints(maxWidth: 620),
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 40),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // نشان اصلی استودیو در بالاترین نقطهٔ صفحه (یک بار و با تناسپ اصلی).
                  Container(
                    padding: const EdgeInsets.fromLTRB(16, 18, 16, 18),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: dark
                            ? const [
                                Color(0xFF162747),
                                Color(0xFF223B68),
                                Color(0xFF12213C),
                              ]
                            : const [
                                Color(0xFFF2F7FF),
                                Colors.white,
                                Color(0xFFFFF6E3),
                              ],
                      ),
                      borderRadius: BorderRadius.circular(28),
                      border: Border.all(
                        color: const Color(0xFFFFC93C).withOpacity(.42),
                        width: 1.4,
                      ),
                      boxShadow: AppTheme.softShadow(context),
                    ),
                    child: Column(
                      children: [
                        const ParsaBrandMark(height: 156),
                        const SizedBox(height: 12),
                        Text(
                          'استودیوی Parsa Apps',
                          textAlign: TextAlign.center,
                          style: Theme.of(context)
                              .textTheme
                              .titleLarge
                              ?.copyWith(
                                fontSize: 22,
                                fontWeight: FontWeight.w900,
                                color: plum,
                              ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'سازندهٔ کارتونیا؛ طراحی، توسعه و انتشار',
                          textAlign: TextAlign.center,
                          style: Theme.of(context)
                              .textTheme
                              .bodyMedium
                              ?.copyWith(
                                color: context.secondaryTextColor,
                              ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  const StaggeredReveal(
                    index: 0,
                    child: KartoniyaStoryBanner(
                      scene: KartoniyaScene.storybook,
                      height: 228,
                      eyebrow: 'آشنایی با کارتونیا',
                      title: 'قصه‌های خوب، تماشای امن',
                      subtitle: 'ساختهٔ استودیوی Parsa Apps برای کودکان',
                      semanticLabel: 'پاندای فندقی در باغ داستان کارتونیا',
                    ),
                  ),
                  const SizedBox(height: 16),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        children: [
                          const Icon(Icons.movie_filter_rounded,
                              size: 38, color: AppColors.teal),
                          const SizedBox(height: 8),
                          Text(
                            '۱۰۳ کارتون و ویدئوی کودکانه',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'مجموعه‌ای از قصه‌ها، سرودها و داستان‌های شاد و سالم برای خانواده‌ها',
                            textAlign: TextAlign.center,
                            style: Theme.of(context)
                                .textTheme
                                .bodyMedium
                                ?.copyWith(
                                  color: context.secondaryTextColor,
                                  height: 1.7,
                                ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  // ردیف «ارتباط با ما» با چهار بج براق گرادیانی و نشان‌های اختصاصی.
                  Container(
                    padding: const EdgeInsets.fromLTRB(12, 18, 12, 18),
                    decoration: BoxDecoration(
                      color: context.surfaceColor,
                      borderRadius: BorderRadius.circular(26),
                      border: Border.all(color: context.softBorderColor),
                      boxShadow: AppTheme.softShadow(context),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          child: Row(
                            children: [
                              Icon(
                                Icons.forum_rounded,
                                size: 22,
                                color: dark
                                    ? const Color(0xFFFFD79A)
                                    : const Color(0xFF4A1D6E),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                'ارتباط با ما',
                                style: Theme.of(context)
                                    .textTheme
                                    .titleLarge
                                    ?.copyWith(
                                      fontSize: 21,
                                      fontWeight: FontWeight.w900,
                                      color: plum,
                                    ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: _SupportBadge(
                                label: 'تلگرام',
                                semanticLabel: 'ارتباط با پشتیبانی در تلگرام',
                                tooltip: 'ارتباط در تلگرام',
                                gradientColors: const [
                                  Color(0xFF5AC8FA),
                                  Color(0xFF229ED9),
                                  Color(0xFF147EB2),
                                ],
                                glowColor: const Color(0xFF229ED9),
                                painter: const _TelegramGlyphPainter(),
                                onTap: () => _openExternal(
                                  Uri.parse('https://t.me/Parsaappsadmin'),
                                  'تلگرام',
                                ),
                              ),
                            ),
                            Expanded(
                              child: _SupportBadge(
                                label: 'اینستاگرام',
                                semanticLabel: 'صفحهٔ اینستاگرام Parsa Apps',
                                tooltip: 'اینستاگرام',
                                gradientColors: const [
                                  Color(0xFF833AB4),
                                  Color(0xFFE1306C),
                                  Color(0xFFF77737),
                                ],
                                glowColor: const Color(0xFFE1306C),
                                painter: const _InstagramGlyphPainter(),
                                onTap: () => _openExternal(
                                  Uri.parse(
                                    'https://www.instagram.com/parsa_apps/',
                                  ),
                                  'اینستاگرام',
                                ),
                              ),
                            ),
                            Expanded(
                              child: _SupportBadge(
                                label: 'ایمیل',
                                semanticLabel: 'ارسال ایمیل به استودیو',
                                tooltip: 'ارسال ایمیل',
                                gradientColors: const [
                                  Color(0xFFFF6B6B),
                                  Color(0xFFE53935),
                                  Color(0xFFB71C1C),
                                ],
                                glowColor: const Color(0xFFE53935),
                                painter: const _EmailGlyphPainter(),
                                onTap: () => _openExternal(
                                  Uri(
                                    scheme: 'mailto',
                                    path: 'farshadparsa2019@gmail.com',
                                  ),
                                  'ایمیل',
                                ),
                              ),
                            ),
                            Expanded(
                              child: _SupportBadge(
                                label: 'وب‌سایت',
                                semanticLabel: 'وب‌سایت رسمی Parsa Apps',
                                tooltip: 'وب‌سایت',
                                gradientColors: const [
                                  Color(0xFF26C6DA),
                                  Color(0xFF1E88E5),
                                  Color(0xFF1565C0),
                                ],
                                glowColor: const Color(0xFF1E88E5),
                                painter: const _GlobeGlyphPainter(),
                                onTap: () => _openExternal(
                                  Uri.parse('https://parsa-apps.ir'),
                                  'وب‌سایت',
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Card(
                    child: ListTile(
                      leading: const Icon(
                        Icons.privacy_tip_outlined,
                        color: AppColors.teal,
                      ),
                      title: const Text('حریم خصوصی و داده‌ها'),
                      subtitle: const Text(
                        'ذخیرهٔ محلی و اتصال سرویس پخش، با جزئیات',
                      ),
                      trailing: const Icon(
                        Icons.arrow_forward_ios_rounded,
                        size: 16,
                      ),
                      onTap: () => pushAppPage<void>(
                        context,
                        const PrivacyPage(),
                      ),
                    ),
                  ),
                  if (isBazaarDistribution) ...[
                    const SizedBox(height: 10),
                    Card(
                      child: ListTile(
                        leading: const Icon(Icons.source_outlined),
                        title: const Text('منابع ویدیوها'),
                        subtitle: const Text('آدرس اصلی هر قسمت و نام بارگذار در صورت شناسایی'),
                        trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 16),
                        onTap: () => pushAppPage<void>(
                          context,
                          const ContentSourcesPage(),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
                      child: Column(
                        children: [
                          AnimatedBuilder(
                            animation: _aboutController,
                            builder: (context, child) {
                              final t = context.motion.enabled
                                  ? Curves.easeInOutCubic
                                      .transform(_aboutController.value)
                                  : 1.0;
                              final base = dark
                                  ? const Color(0xFFFFD79A)
                                  : const Color(0xFF4A1D6E);
                              return ShaderMask(
                                shaderCallback: (bounds) {
                                  // باند طلایی سراسری که یک‌بار روی کل عنوان می‌لغزد.
                                  final dx = bounds.width *
                                      (-1.6 + 3.2 * t);
                                  return LinearGradient(
                                    begin: Alignment.centerLeft,
                                    end: Alignment.centerRight,
                                    colors: [
                                      base,
                                      base,
                                      const Color(0xFFFFD54F),
                                      base,
                                      base,
                                    ],
                                    stops: const [
                                      0.0,
                                      0.36,
                                      0.50,
                                      0.64,
                                      1.0,
                                    ],
                                    transform: _SlideShader(dx),
                                  ).createShader(bounds);
                                },
                                child: child,
                              );
                            },
                            child: Text(
                              'دربارهٔ کارتونیا',
                              textAlign: TextAlign.center,
                              style: Theme.of(context)
                                  .textTheme
                                  .headlineSmall
                                  ?.copyWith(
                                    fontSize: 25,
                                    fontWeight: FontWeight.w900,
                                    color: Colors.white,
                                    shadows: [
                                      Shadow(
                                        color: AppColors.gold.withOpacity(.32),
                                        blurRadius: 14,
                                      ),
                                    ],
                                  ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'کارتونیا محیطی گرم، امن و مناسب خانواده برای پیدا کردن و تماشای کارتون‌های کودکانه است. تنظیمات، زمان تماشا و فهرست دلخواه به‌صورت محلی روی همین دستگاه نگه‌داری می‌شوند و پاندای فندقی کنار کودکان می‌ماند.',
                            textAlign: TextAlign.center,
                            style: Theme.of(context)
                                .textTheme
                                .bodyMedium
                                ?.copyWith(
                                  fontSize: 16,
                                  color: context.primaryTextColor
                                      .withOpacity(dark ? .88 : .82),
                                  height: 1.85,
                                ),
                          ),
                          const SizedBox(height: 18),
                          const Wrap(
                            alignment: WrapAlignment.center,
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              _ValueChip(
                                icon: Icons.verified_user_rounded,
                                label: 'بدون حساب کاربری',
                                color: AppColors.teal,
                              ),
                              _ValueChip(
                                icon: Icons.lock_rounded,
                                label: 'قفل والدین',
                                color: AppColors.violet,
                              ),
                              _ValueChip(
                                icon: Icons.favorite_rounded,
                                label: 'مناسب کودک',
                                color: AppColors.pink,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 22),
                  Text(
                    'نسخهٔ ۲.۲.۰',
                    textAlign: TextAlign.center,
                    style: Theme.of(context)
                        .textTheme
                        .bodyMedium
                        ?.copyWith(color: context.secondaryTextColor),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '© Parsa Apps — ساخته‌شده با ❤️ برای کودکان ایران',
                    textAlign: TextAlign.center,
                    style: Theme.of(context)
                        .textTheme
                        .bodySmall
                        ?.copyWith(color: context.secondaryTextColor),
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

class _SlideShader extends GradientTransform {
  const _SlideShader(this.dx);

  final double dx;

  @override
  Matrix4? transform(Rect bounds, {TextDirection? textDirection}) {
    return Matrix4.translationValues(dx, 0, 0);
  }
}

class _SupportBadge extends StatelessWidget {
  const _SupportBadge({
    required this.label,
    required this.semanticLabel,
    required this.tooltip,
    required this.gradientColors,
    required this.glowColor,
    required this.painter,
    required this.onTap,
  });

  final String label;
  final String semanticLabel;
  final String tooltip;
  final List<Color> gradientColors;
  final Color glowColor;
  final CustomPainter painter;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final badge = Container(
      width: 58,
      height: 58,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: gradientColors,
        ),
        borderRadius: BorderRadius.circular(19),
        border: Border.all(
          color: Colors.white.withOpacity(.65),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: glowColor.withOpacity(.40),
            blurRadius: 16,
            spreadRadius: 1,
            offset: const Offset(0, 7),
          ),
          const BoxShadow(
            color: Colors.black26,
            blurRadius: 5,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          // درخشش شیشه‌ای بالای بج (هایلایت براق).
          ClipRRect(
            borderRadius: BorderRadius.circular(17),
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.white.withOpacity(.42),
                    Colors.white.withOpacity(.14),
                    Colors.white.withOpacity(0),
                  ],
                  stops: const [0.0, 0.42, 0.62],
                ),
              ),
            ),
          ),
          Center(
            child: CustomPaint(
              size: const Size(32, 32),
              painter: painter,
            ),
          ),
        ],
      ),
    );

    return Semantics(
      button: true,
      label: semanticLabel,
      excludeSemantics: true,
      child: Tooltip(
        message: tooltip,
        child: PressableScale(
          onTap: onTap,
          enableHaptics: false,
          pressedScale: .92,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              badge,
              const SizedBox(height: 8),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: context.primaryTextColor,
                    ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// بردار دستی هواپیمای کاغذی تلگرام با تاشوی ظریف.
class _TelegramGlyphPainter extends CustomPainter {
  const _TelegramGlyphPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24.0;
    canvas.save();
    canvas.scale(s);
    final mainPaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    final body = Path()
      ..moveTo(20.9, 3.5)
      ..lineTo(2.8, 10.3)
      ..quadraticBezierTo(1.8, 10.7, 2.8, 11.2)
      ..lineTo(7.6, 12.7)
      ..lineTo(9.0, 17.6)
      ..quadraticBezierTo(9.3, 18.6, 10.1, 17.9)
      ..lineTo(12.8, 15.3)
      ..lineTo(17.4, 18.7)
      ..quadraticBezierTo(18.3, 19.3, 18.6, 18.1)
      ..lineTo(21.5, 4.3)
      ..quadraticBezierTo(21.7, 3.2, 20.9, 3.5)
      ..close();
    canvas.drawPath(body, mainPaint);

    // خطوط تاشوی داخلی با سایهٔ آبی روشن تا فرم سه‌بعدی مشخص شود.
    final foldPaint = Paint()
      ..color = const Color(0xFF64C7F3)
      ..strokeWidth = 1.15
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final fold = Path()
      ..moveTo(7.8, 12.5)
      ..lineTo(19.6, 5.2)
      ..lineTo(9.2, 14.3)
      ..lineTo(9.2, 16.4);
    canvas.drawPath(fold, foldPaint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _InstagramGlyphPainter extends CustomPainter {
  const _InstagramGlyphPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 32.0;
    canvas.save();
    canvas.scale(s);
    final stroke = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = true;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(4.5, 4.5, 23, 23),
        const Radius.circular(7.2),
      ),
      stroke,
    );
    canvas.drawCircle(const Offset(16, 16), 5.6, stroke);
    canvas.drawCircle(
      const Offset(22.6, 9.4),
      1.65,
      Paint()..color = Colors.white,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// پاکت نامهٔ سفید روی پس‌زمینهٔ قرمز با خط تاشوی قرمز.
class _EmailGlyphPainter extends CustomPainter {
  const _EmailGlyphPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 32.0;
    canvas.save();
    canvas.scale(s);
    final body = RRect.fromRectAndRadius(
      const Rect.fromLTWH(3, 7, 26, 18),
      const Radius.circular(4),
    );
    canvas.drawRRect(
      body,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.fill
        ..isAntiAlias = true,
    );
    final flap = Paint()
      ..color = const Color(0xFFD62828)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final line = Path()
      ..moveTo(4.8, 8.8)
      ..lineTo(16, 17.2)
      ..lineTo(27.2, 8.8);
    canvas.drawPath(line, flap);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _GlobeGlyphPainter extends CustomPainter {
  const _GlobeGlyphPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 32.0;
    canvas.save();
    canvas.scale(s);
    const c = Offset(16, 16);
    final circle = Path()..addOval(Rect.fromCircle(center: c, radius: 12));
    final stroke = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.1
      ..strokeCap = StrokeCap.round
      ..isAntiAlias = true;

    canvas.save();
    canvas.clipPath(circle);
    canvas.drawLine(const Offset(2, 16), const Offset(30, 16), stroke);
    canvas.drawOval(
      Rect.fromCenter(center: c, width: 22, height: 24),
      stroke,
    );
    canvas.drawLine(const Offset(3, 11), const Offset(29, 11), stroke..strokeWidth = 1.8);
    canvas.drawLine(const Offset(3, 21), const Offset(29, 21), stroke);
    canvas.restore();
    stroke.strokeWidth = 2.2;
    canvas.drawCircle(c, 12, stroke);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _ValueChip extends StatelessWidget {
  const _ValueChip({
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: color.withOpacity(.12),
        borderRadius: BorderRadius.circular(AppTheme.radiusCircular),
        border: Border.all(color: color.withOpacity(.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 6),
          Text(
            label,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: color,
                  fontWeight: FontWeight.w700,
                ),
          ),
        ],
      ),
    );
  }
}
