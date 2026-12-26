// ignore_for_file: unused_import, unused_local_variable, unused_field, prefer_final_fields, dangling_library_doc_comments, deprecated_member_use, curly_braces_in_flow_control_structures, prefer_const_constructors, prefer_const_literals_to_create_immutables, prefer_const_declarations, unnecessary_null_comparison, invalid_constant, undefined_method, missing_required_argument, undefined_named_parameter
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/services/store_distribution.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/services/app_haptics.dart';
import '../../core/services/app_preferences.dart';
import '../../core/utils/fa_digits.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_motion.dart';
import '../../core/theme/app_theme.dart';
import '../../data/providers/cartoons_provider.dart';
import '../widgets/app_feedback.dart';
import '../widgets/kartoniya_story_banner.dart';
import '../../core/monetization/catalog.dart';
import '../../core/monetization/monetization_provider.dart';
import '../widgets/parental_lock.dart';
import 'full_version_page.dart';

/// تنظیمات والدین: ظاهر، بازخورد لمسی، پخش و داده‌های محلی.
/// عملیات حساس
/// (پاک‌سازی داده) یک بار دیگر تأیید صریح می‌خواهد.
class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);
    final autoplay = ref.watch(autoplayProvider);
    final hapticsEnabled = ref.watch(hapticsProvider);
    final watchLimit = ref.watch(watchLimitProvider);
    final usedSeconds = ref
        .watch(appPreferencesProvider)
        .watchSecondsForDay(AppPreferences.watchDay(DateTime.now()));

    return Scaffold(
      appBar: AppBar(
        title: const Text('تنظیمات والدین'),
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
            constraints: const BoxConstraints(maxWidth: 680),
            child: ListView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(
                AppTheme.pageMargin,
                0,
                AppTheme.pageMargin,
                40,
              ),
              children: [
                const SizedBox(height: 12),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'کانال رسمی پارسا اپس',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'خبرهای تازهٔ کارتونیا و محتوای ویژهٔ خانواده‌ها',
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          '@Parsa_Apps_ir',
                          textDirection: TextDirection.ltr,
                        ),
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton.icon(
                            onPressed: () => _openTelegramChannel(context),
                            icon: const Icon(Icons.send_rounded),
                            label: const Text('عضویت در کانال تلگرام'),
                            style: FilledButton.styleFrom(
                              backgroundColor: const Color(0xFF116A9B),
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.timer_outlined),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text('زمان روزانهٔ تماشا',
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleMedium),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'زمان حضور در صفحهٔ پخش محاسبه می‌شود.',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          children: [
                            for (final minutes
                                in AppPreferences.watchLimitOptions)
                              ChoiceChip(
                                label: Text(minutes == 0
                                    ? 'بدون محدودیت'
                                    : '${toFaDigits('$minutes')} دقیقه'),
                                selected: watchLimit == minutes,
                                onSelected: (selected) {
                                  if (selected) {
                                    ref
                                        .read(watchLimitProvider.notifier)
                                        .setMinutes(minutes);
                                  }
                                },
                              ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                            'زمان امروز: ${toFaDigits('${usedSeconds ~/ 60}')} دقیقه'),
                        if (watchLimit > 0) ...[
                          const SizedBox(height: 8),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: LinearProgressIndicator(
                              value: (usedSeconds / (watchLimit * 60))
                                  .clamp(0.0, 1.0)
                                  .toDouble(),
                              minHeight: 8,
                              semanticsLabel: 'زمان مصرف‌شدهٔ امروز',
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                const _SectionLabel(label: 'بازخورد و تعامل'),
                Card(
                  child: SwitchListTile.adaptive(
                    value: hapticsEnabled,
                    onChanged: (value) =>
                        ref.read(hapticsProvider.notifier).setEnabled(value),
                    secondary: const Icon(Icons.vibration_rounded),
                    title: const Text('بازخورد لمسی'),
                    subtitle: const Text(
                      'لرزش‌های ظریف هنگام لمس؛ تنظیم لرزش دستگاه '
                      'همچنان رعایت می‌شود',
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                const StaggeredReveal(
                  index: 0,
                  child: KartoniyaStoryBanner(
                    scene: KartoniyaScene.cloudworld,
                    height: 226,
                    eyebrow: 'تنظیمات خانواده',
                    title: 'تماشا به سبک خانهٔ شما',
                    subtitle: 'همه‌چیز از همین دستگاه و در اختیار والدین',
                    semanticLabel: 'پاندای فندقی در دنیای ابری',
                  ),
                ),
                const SizedBox(height: 18),
                const StaggeredReveal(
                  index: 1,
                  child: _SectionLabel(label: 'ظاهر برنامه'),
                ),
                StaggeredReveal(
                  index: 1,
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: _ThemeSegments(
                        current: themeMode,
                        onChanged: (mode) =>
                            ref.read(themeModeProvider.notifier).setMode(mode),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                const StaggeredReveal(
                  index: 4,
                  child: _SectionLabel(label: 'پخش ویدئو'),
                ),
                StaggeredReveal(
                  index: 5,
                  child: Card(
                    child: SwitchListTile.adaptive(
                      value: autoplay,
                      onChanged: (value) => ref
                          .read(autoplayProvider.notifier)
                          .setEnabled(value),
                      secondary:
                          const Icon(Icons.play_circle_outline_rounded),
                      title: const Text('پخش خودکار'),
                      subtitle: const Text(
                        'برای فایل‌های ویدئویی مستقیم؛ پلیر آپارات کنترل جداگانه دارد',
                      ),
                    ),
                  ),
                ),
                if (!storeRelease) ...[
                  const SizedBox(height: 24),
                  const _SectionLabel(label: 'نسخهٔ کامل'),
                  const SizedBox(height: 10),
                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.workspace_premium_rounded),
                      title: const Text('نسخهٔ کامل کارتونیا'),
                      subtitle: Text(
                        ref.watch(monetizationProvider).plusActive
                            ? 'نسخهٔ کامل برای شما فعال است (هر ۱۰۳ کارتون باز هستند)'
                            : 'باز کردن دائمی ۸۲ کارتون کامل با خرید درون‌برنامه‌ای $distributionStoreName',
                      ),
                      trailing: const Icon(Icons.chevron_left_rounded),
                      onTap: () => Navigator.of(context).push<void>(
                        MaterialPageRoute<void>(
                          builder: (_) => const FullVersionPage(),
                        ),
                      ),
                    ),
                  ),
                  if (previewUnlockAllowed) const SizedBox(height: 10),
                  if (previewUnlockAllowed) Card(
                    child: SwitchListTile(
                      value: ref.watch(monetizationProvider).previewUnlocked,
                      onChanged: (value) async {
                        if (value) {
                          final ok = await showParentalUnlockDialog(context);
                          if (!ok || !context.mounted) return;
                        }
                        await ref
                            .read(monetizationProvider.notifier)
                            .setPreviewUnlocked(value);
                      },
                      secondary: const Icon(Icons.workspace_premium_rounded),
                      title: const Text('پیش‌نمایش نسخهٔ کامل (آزمایشی)'),
                      subtitle: Text(
                        ref.watch(monetizationProvider).previewUnlocked
                            ? 'فقط ۱ ساعت (۶۰ دقیقه) فعال است و بعدش خودکار خاموش می‌شود؛ برای ۱ ساعت دیگر دوباره روشنش کنید'
                            : 'همهٔ ۱۰۳ کارتون (۲۱ رایگان و ۸۲ کامل) را فقط برای یک ساعت بدون پرداخت باز می‌کند؛ بعد از ۶۰ دقیقه خودکار قفل می‌شود',
                      ),
                    ),
                  ),
                ],

                const SizedBox(height: 24),
                const StaggeredReveal(
                  index: 6,
                  child: _SectionLabel(label: 'داده‌های این دستگاه'),
                ),
                StaggeredReveal(
                  index: 7,
                  child: Card(
                    child: Column(
                      children: [
                        ListTile(
                          leading: const Icon(Icons.history_toggle_off_rounded),
                          title: const Text('پاک کردن ادامهٔ تماشا'),
                          subtitle: const Text(
                              'قسمت‌های نیمه‌تمام و اخیراً بازشده پاک می‌شوند'),
                          trailing: const Icon(Icons.delete_outline_rounded),
                          onTap: () => _clearHistory(context, ref),
                        ),
                        const Divider(indent: 72, endIndent: 16),
                        ListTile(
                          leading: const Icon(Icons.favorite_border_rounded),
                          title: const Text('پاک کردن علاقه‌مندی‌ها'),
                          subtitle: const Text(
                            'فهرست ذخیره‌شده فقط از این دستگاه حذف می‌شود',
                          ),
                          trailing: const Icon(Icons.delete_outline_rounded),
                          onTap: () => _clearFavorites(context, ref),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 22),
                StaggeredReveal(
                  index: 8,
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppColors.teal.withOpacity(
                        context.isDarkMode ? .10 : .08,
                      ),
                      borderRadius:
                          BorderRadius.circular(AppTheme.radiusMedium),
                      border: Border.all(
                        color: AppColors.teal.withOpacity(.25),
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          Icons.info_outline_rounded,
                          color: AppColors.tealDeep,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'تغییرات بلافاصله و فقط به‌صورت محلی ذخیره می‌شوند. '
                            'این نسخه دادهٔ کودک را به سرور ارسال نمی‌کند.',
                            style: Theme.of(context)
                                .textTheme
                                .bodyMedium
                                ?.copyWith(
                                  color: context.secondaryTextColor,
                                ),
                          ),
                        ),
                      ],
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

  Future<void> _openTelegramChannel(BuildContext context) async {
    // External links are for parents only; playback is not gated by this action.
    final unlocked = await showParentalUnlockDialog(context);
    if (!unlocked || !context.mounted) return;

    bool opened = false;
    try {
      opened = await launchUrl(
        Uri.parse('https://t.me/Parsa_Apps_ir'),
        mode: LaunchMode.externalApplication,
      );
    } catch (_) {
      // No handler or launch failure.
    }
    if (!opened && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('باز کردن کانال ممکن نبود؛ آیدی: @Parsa_Apps_ir'),
        ),
      );
    }
  }

  Future<void> _clearHistory(BuildContext context, WidgetRef ref) async {
    final confirmed = await confirmParentAction(
      context,
      title: 'پاک کردن ادامهٔ تماشا؟',
      body:
          'این کار موقعیت قسمت‌های نیمه‌تمام و فهرست اخیراً بازشده را پاک می‌کند.',
    );
    if (!confirmed) return;
    await ref.read(watchHistoryProvider.notifier).clear();
    if (!context.mounted) return;
    await ref.read(recentAparatEpisodesProvider.notifier).clear();
    if (context.mounted) {
      showKartoniyaFeedback(
        context,
        message: 'ادامهٔ تماشا پاک شد.',
        icon: Icons.delete_sweep_rounded,
      );
    }
  }

  Future<void> _clearFavorites(BuildContext context, WidgetRef ref) async {
    final confirmed = await confirmParentAction(
      context,
      title: 'پاک کردن علاقه‌مندی‌ها؟',
      body: 'این کار فقط فهرست ذخیره‌شدهٔ این دستگاه را پاک می‌کند.',
    );
    if (!confirmed) return;
    await ref.read(favoritesProvider.notifier).clear();
    if (context.mounted) {
      showKartoniyaFeedback(
        context,
        message: 'علاقه‌مندی‌ها پاک شد.',
        icon: Icons.delete_sweep_rounded,
      );
    }
  }
}

/// انتخاب تم با سه بخش کشوییِ متحرک (جایگزین RadioListTileهای ساده).
class _ThemeSegments extends StatefulWidget {
  const _ThemeSegments({required this.current, required this.onChanged});

  final ThemeMode current;
  final ValueChanged<ThemeMode> onChanged;

  @override
  State<_ThemeSegments> createState() => _ThemeSegmentsState();
}

class _ThemeSegmentsState extends State<_ThemeSegments> {
  static const _options = <(ThemeMode, String, IconData)>[
    (ThemeMode.system, 'خودکار', Icons.brightness_auto_rounded),
    (ThemeMode.light, 'روشن', Icons.light_mode_outlined),
    (ThemeMode.dark, 'تاریک', Icons.dark_mode_outlined),
  ];

  @override
  Widget build(BuildContext context) {
    final index = _options.indexWhere((o) => o.$1 == widget.current);
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth / _options.length;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                AnimatedPositionedDirectional(
                  duration: context.motion.dur(AppMotion.soft),
                  curve: AppMotion.curvePop,
                  start: width * index,
                  top: 0,
                  bottom: 0,
                  width: width,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      // متن/آیکون انتخاب‌شده سفید است؛ گرادیان باید خوانا باشد.
                      gradient: AppColors.readableGradient(
                        AppColors.primaryGradient,
                      ),
                      borderRadius:
                          BorderRadius.circular(AppTheme.radiusMedium),
                      boxShadow: AppTheme.glow(AppColors.sky, opacity: .3),
                    ),
                  ),
                ),
                Row(
                  children: [
                    for (final option in _options)
                      Expanded(
                        child: Semantics(
                          button: true,
                          selected: option.$1 == widget.current,
                          label: option.$2,
                          excludeSemantics: true,
                          child: InkWell(
                            borderRadius:
                                BorderRadius.circular(AppTheme.radiusMedium),
                            onTap: () {
                              AppHaptics.selection();
                              widget.onChanged(option.$1);
                            },
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              child: Column(
                                children: [
                                  Icon(
                                    option.$3,
                                    size: 22,
                                    color: option.$1 == widget.current
                                        ? Colors.white
                                        : context.secondaryTextColor,
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    option.$2,
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelMedium
                                        ?.copyWith(
                                          color: option.$1 == widget.current
                                              ? Colors.white
                                              : context.secondaryTextColor,
                                          fontWeight: FontWeight.w700,
                                        ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text(
                index == 0
                    ? 'روشن یا تاریک براساس تنظیم گوشی'
                    : 'همیشه یک حالت ثابت بماند',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: context.secondaryTextColor,
                    ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: Text(label, style: Theme.of(context).textTheme.titleLarge),
    );
  }
}
