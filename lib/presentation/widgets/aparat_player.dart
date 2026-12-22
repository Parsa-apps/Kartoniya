// ignore_for_file: unused_import, unused_local_variable, unused_field, prefer_final_fields, dangling_library_doc_comments, deprecated_member_use, curly_braces_in_flow_control_structures, prefer_const_constructors, prefer_const_literals_to_create_immutables, prefer_const_declarations, unnecessary_null_comparison, invalid_constant, undefined_method, missing_required_argument, undefined_named_parameter
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/full_screen_utils.dart';
import '../../data/models/cartoon_model.dart';
import 'cartoon_artwork.dart';
import 'kartoniya_companion.dart';
import 'parental_lock.dart';
import 'player_feedback_bar.dart';

/// پخش‌کنندهٔ رسمی مبتنی بر WebView.
/// فقط endpoint مجاز embed آپارات را باز می‌کند؛ هیچ استخراج CDN،
/// جعل User-Agent یا دور زدن محدودیت انجام نمی‌شود.
/// هر hash دقیقاً به همان ویدئوی تأیید‌شده می‌رسد.
class AparatPlayer extends StatefulWidget {
  const AparatPlayer({
    required this.cartoon,
    required this.initialEpisode,
    this.onEpisodeOpened,
    super.key,
  });

  final CartoonModel cartoon;
  final EpisodeModel initialEpisode;

  /// Called when the official episode page loads successfully, at most once
  /// per load generation. It does not imply that video playback has begun.
  final ValueChanged<EpisodeModel>? onEpisodeOpened;

  @override
  State<AparatPlayer> createState() => _AparatPlayerState();
}

class _AparatPlayerState extends State<AparatPlayer>
    with WidgetsBindingObserver {
  WebViewController? _controller;
  late EpisodeModel _episode;
  Timer? _timeout;
  bool _loading = true;
  String? _error;
  int _generation = 0;
  bool _landscapeLock = true;
  Brightness _returnBrightness = Brightness.light;
  bool _locked = false;

  @override
  void initState() {
    super.initState();
    CompanionGate.enter();
    _episode = widget.initialEpisode;
    WidgetsBinding.instance.addObserver(this);
    unawaited(FullScreenUtils.enablePlayerMode());
    unawaited(WakelockPlus.enable());
    unawaited(_load(_episode));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _returnBrightness = Theme.of(context).brightness;
  }

  Future<void> _pause() async {
    try {
      await _controller?.runJavaScript(
        'document.querySelectorAll("video,audio").forEach(function(v){v.pause();});',
      );
    } catch (_) {
      // خطای غیربحرانی نادیده گرفته می‌شود تا اجرای اصلی ادامه یابد.
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) {
      unawaited(_pause());
      unawaited(WakelockPlus.disable());
    } else {
      unawaited(WakelockPlus.enable());
    }
  }

  Future<void> _load(EpisodeModel episode) async {
    final generation = ++_generation;
    _timeout?.cancel();
    await _pause();
    if (!mounted || generation != _generation) return;
    setState(() {
      _episode = episode;
      _loading = true;
      _error = null;
      _controller = null;
    });
    final uri = episode.aparatEmbedUri;
    if (uri == null) {
      _fail(generation,
          message:
              'شناسهٔ این ویدئو معتبر نیست یا حذف شده است. لطفاً قسمت دیگری را امتحان کن.');
      return;
    }
    // Timeout واقعی برای وضعیت بارگذاری
    _timeout = Timer(const Duration(seconds: 28), () => _fail(generation));
    try {
      final controller = WebViewController();
      await controller.setJavaScriptMode(JavaScriptMode.unrestricted);
      await controller.setBackgroundColor(Colors.black);
      await controller.setNavigationDelegate(NavigationDelegate(
        onNavigationRequest: (request) {
          if (!request.isMainFrame) return NavigationDecision.navigate;
          final target = Uri.tryParse(request.url);
          return target?.scheme == 'https' &&
                  target?.host == uri.host &&
                  target?.path == uri.path &&
                  target?.userInfo == '' &&
                  !(target?.hasPort ?? true)
              ? NavigationDecision.navigate
              : NavigationDecision.prevent;
        },
        onPageFinished: (url) {
          if (!mounted ||
              generation != _generation ||
              !_loading ||
              _error != null) {
            return;
          }
          // Ignore page callbacks not belonging to the requested official
          // embed. The controller can report intermediate blank pages.
          final loaded = Uri.tryParse(url);
          if (loaded?.scheme != 'https' ||
              loaded?.host != uri.host ||
              loaded?.path != uri.path ||
              loaded?.userInfo != '' ||
              (loaded?.hasPort ?? true)) {
            return;
          }
          _timeout?.cancel();
          setState(() => _loading = false);
          widget.onEpisodeOpened?.call(episode);
          final lifecycle = WidgetsBinding.instance.lifecycleState;
          if (lifecycle != null && lifecycle != AppLifecycleState.resumed) {
            unawaited(_pause());
          }
        },
        onWebResourceError: (error) {
          if (error.isForMainFrame == true) _fail(generation);
        },
      ));
      if (!mounted || generation != _generation) return;
      setState(() => _controller = controller);
      await controller.loadRequest(uri);
    } catch (_) {
      _fail(generation);
    }
  }

  void _fail(int generation, {String? message}) {
    if (!mounted || generation != _generation) return;
    // Invalidate all callbacks from the failed WebView and detach its surface.
    // A late onPageFinished must not revive a timed-out request.
    ++_generation;
    _timeout?.cancel();
    unawaited(_pause());
    setState(() {
      _controller = null;
      _loading = false;
      _error = message ??
          'پخش ویدئو ممکن نشد. اتصال اینترنت را بررسی کن و دوباره تلاش کن.';
    });
  }

  Future<void> _toggleOrientationLock() async {
    if (_locked) {
      return;
    }
    final lockLandscape = !_landscapeLock;
    setState(() => _landscapeLock = lockLandscape);
    await SystemChrome.setPreferredOrientations(
      lockLandscape
          ? const [
              DeviceOrientation.landscapeLeft,
              DeviceOrientation.landscapeRight,
            ]
          : DeviceOrientation.values,
    );
  }

  void _setLocked(bool value) {
    if (_locked == value) {
      return;
    }
    setState(() => _locked = value);
  }

  Future<void> _tryUnlock() async {
    final ok = await showParentalUnlockDialog(context);
    if (ok && mounted) {
      setState(() => _locked = false);
    }
  }

  @override
  void dispose() {
    CompanionGate.leave();
    WidgetsBinding.instance.removeObserver(this);
    ++_generation;
    _timeout?.cancel();
    unawaited(_pause());
    unawaited(WakelockPlus.disable());
    unawaited(FullScreenUtils.restoreAppMode(_returnBrightness));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    final episodes = widget.cartoon.activeEpisodes;
    final selectedFill = AppColors.readableWithWhiteText(AppColors.sky);
    final screen = MediaQuery.sizeOf(context);
    final isLandscape = screen.width >= screen.height;

    // نوار بازخورد زیر ویدیو و کاملاً بیرون از کادر تصویر قرار می‌گیرد تا
    // دید کارتون یا کنترل‌های خود پخش‌کننده را پوشانده نشود.
    final feedbackBar = PlayerFeedbackBar(
      cartoonId: widget.cartoon.id,
      enabled: !_locked,
    );

    // فهرست قسمت‌ها - فقط عنوان فارسی، بدون توضیح منبع؛ در حالت قفل بی‌لمس.
    final chipsList = ListView.separated(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsetsDirectional.fromSTEB(12, 2, 12, 2),
      separatorBuilder: (_, __) => const SizedBox(width: 8),
      itemCount: episodes.length,
      itemBuilder: (context, index) {
        final episode = episodes[index];
        final selected = _episode.id == episode.id;
        return ChoiceChip(
          label: Text(episode.title),
          selected: selected,
          color: MaterialStateProperty.resolveWith<Color?>(
            (states) => states.contains(MaterialState.selected)
                ? selectedFill
                : AppColors.darkSurfaceAlt,
          ),
          backgroundColor: AppColors.darkSurfaceAlt,
          selectedColor: selectedFill,
          surfaceTintColor: Colors.transparent,
          checkmarkColor: Colors.white,
          side: BorderSide(
            color: selected ? AppColors.skyLight : Colors.white24,
          ),
          labelStyle: TextStyle(
            color: selected ? Colors.white : AppColors.darkInk,
            fontSize: 13,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          ),
          visualDensity: VisualDensity.compact,
          onSelected: (_) {
            if (!_locked && !selected) {
              unawaited(_load(episode));
            }
          },
        );
      },
    );

    final Widget chipsGuarded = IgnorePointer(
      ignoring: _locked,
      child: chipsList,
    );

    final Widget bottomArea = isLandscape
        ? Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: SizedBox(
              height: 56,
              child: Row(
                children: [
                  SizedBox(width: 272, height: 44, child: feedbackBar),
                  const SizedBox(width: 8),
                  Expanded(child: chipsGuarded),
                ],
              ),
            ),
          )
        : Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: SizedBox(height: 46, child: feedbackBar),
              ),
              const SizedBox(height: 4),
              SizedBox(height: 56, child: chipsGuarded),
            ],
          );

    return PopScope(
      canPop: !_locked,
      child: Scaffold(
        backgroundColor: const Color(0xFF0D1424),
        body: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
              colors: [Color(0xFF1D2A43), Color(0xFF0D1424), Color(0xFF090E19)],
            ),
          ),
          child: SafeArea(
            child: Column(
              children: [
                // هدر بالای ویدیو: دکمهٔ قفل همیشه قابل مشاهده و بیرون از ویدیو است
                Padding(
                  padding: const EdgeInsets.fromLTRB(10, 4, 10, 4),
                  child: SizedBox(
                    height: 96,
                    child: Row(
                      children: [
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          tooltip: 'بستن پخش‌کننده',
                          onPressed: () {
                            if (!_locked) {
                              Navigator.of(context).maybePop();
                            }
                          },
                          icon: const Icon(Icons.arrow_forward_rounded),
                          color: Colors.white,
                        ),
                        Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: AppColors.coral.withOpacity(.18),
                            borderRadius: BorderRadius.circular(11),
                            border: Border.all(
                              color: AppColors.coral.withOpacity(.32),
                            ),
                          ),
                          child: const Icon(
                            Icons.play_arrow_rounded,
                            color: AppColors.coralLight,
                            size: 22,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '${widget.cartoon.title} · ${_episode.title}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context)
                                .textTheme
                                .titleMedium
                                ?.copyWith(color: Colors.white),
                          ),
                        ),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          tooltip: _landscapeLock
                              ? 'چرخش آزاد: روشن'
                              : 'چرخش آزاد: خاموش',
                          onPressed: _locked
                              ? null
                              : () => unawaited(_toggleOrientationLock()),
                          icon: Icon(
                            _landscapeLock
                                ? Icons.screen_lock_rotation_rounded
                                : Icons.screen_rotation_rounded,
                          ),
                          color: Colors.white70,
                        ),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          tooltip: 'بارگذاری دوباره',
                          onPressed: () {
                            if (!_locked) {
                              unawaited(_load(_episode));
                            }
                          },
                          icon: const Icon(Icons.refresh_rounded),
                          color: Colors.white,
                        ),
                        SizedBox(
                          width: 90,
                          height: 90,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [
                                  Color(0xFFFFF4BD),
                                  Color(0xFFFFD24A),
                                  Color(0xFFE8960C),
                                ],
                              ),
                              borderRadius: BorderRadius.circular(26),
                              border: Border.all(
                                color: Colors.white.withOpacity(.92),
                                width: 2,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(0xFFFFC93C).withOpacity(.45),
                                  blurRadius: 18,
                                  spreadRadius: 1,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: IconButton(
                              style: IconButton.styleFrom(
                                backgroundColor: Colors.transparent,
                                foregroundColor: const Color(0xFF4A2600),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(24),
                                ),
                              ),
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints.tightFor(
                                  width: 90, height: 90),
                              tooltip: _locked
                                  ? 'باز کردن قفل والدین'
                                  : 'قفل صفحه برای کودک',
                              onPressed: () {
                                if (_locked) {
                                  unawaited(_tryUnlock());
                                } else {
                                  _setLocked(true);
                                }
                              },
                              icon: Icon(
                                _locked
                                    ? Icons.lock_rounded
                                    : Icons.lock_open_rounded,
                                size: 46,
                                color: const Color(0xFF4A2600),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 860),
                        child: AspectRatio(
                          aspectRatio: 16 / 9,
                          child: ClipRRect(
                            borderRadius:
                                BorderRadius.circular(AppTheme.radiusLarge),
                            child: ColoredBox(
                              color: Colors.black,
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  if (controller != null && _error == null)
                                    WebViewWidget(
                                      key: ValueKey(controller),
                                      controller: controller,
                                    )
                                  else if (_loading && controller == null)
                                    Positioned.fill(
                                      child: _LoadingPoster(
                                        cartoon: widget.cartoon,
                                        episode: _episode,
                                      ),
                                    ),
                                  if (_loading && controller != null)
                                    DecoratedBox(
                                      decoration: BoxDecoration(
                                        color: Colors.black.withOpacity(.32),
                                      ),
                                      child: const Center(
                                        child: SizedBox(
                                          width: 28,
                                          height: 28,
                                          child: CircularProgressIndicator(
                                            color: AppColors.skyLight,
                                            strokeWidth: 2.8,
                                          ),
                                        ),
                                      ),
                                    ),
                                  if (_loading && controller == null)
                                    const _CenterLoading(),
                                  if (_error != null)
                                    _ErrorView(
                                      message: _error!,
                                      onRetry: () {
                                        if (!_locked) {
                                          unawaited(_load(_episode));
                                        }
                                      },
                                      onBack: () {
                                        if (!_locked) {
                                          Navigator.of(context).maybePop();
                                        }
                                      },
                                    ),
                                  if (_locked)
                                    Positioned.fill(
                                      child: GestureDetector(
                                        // لمس‌های اتفاقی کودک فقط جذب می‌شوند و
                                        // تصویر یا پنجرهٔ والدین تغییر نمی‌کند.
                                        behavior: HitTestBehavior.opaque,
                                        onTap: () {},
                                        child: ColoredBox(
                                          color: const Color(0x22000000),
                                          child: Center(
                                            child: Icon(
                                              Icons.lock_rounded,
                                              color:
                                                  Colors.white.withOpacity(.4),
                                              size: 38,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                bottomArea,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _LoadingPoster extends StatelessWidget {
  const _LoadingPoster({required this.cartoon, required this.episode});

  final CartoonModel cartoon;
  final EpisodeModel episode;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        // پوستر کارتون به‌عنوان placeholder تا ویدئو بیاید
        CartoonArtwork(
          cartoon: cartoon,
          borderRadius: 0,
          showPlayAffordance: false,
          showTitle: false,
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            color: Colors.black.withOpacity(.42),
          ),
        ),
        Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(
                width: 34,
                height: 34,
                child: CircularProgressIndicator(
                  color: Colors.white,
                  strokeWidth: 3,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                episode.title,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'در حال آماده‌سازی ویدئو…',
                style: TextStyle(color: Colors.white70, fontSize: 12),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _CenterLoading extends StatelessWidget {
  const _CenterLoading();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(.88),
      ),
      child: const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(
              color: AppColors.skyLight,
              strokeWidth: 3,
            ),
            SizedBox(height: 14),
            Text(
              'در حال آماده‌سازی ویدئو…',
              style: TextStyle(color: Colors.white70),
            ),
          ],
        ),
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({
    required this.message,
    required this.onRetry,
    required this.onBack,
  });

  final String message;
  final VoidCallback onRetry;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: const Color(0xFF111A2B),
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.wifi_off_rounded,
                size: 38,
                color: AppColors.coralLight,
              ),
              const SizedBox(height: 12),
              Text(
                message,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white,
                  height: 1.55,
                ),
              ),
              const SizedBox(height: 14),
              FilledButton.icon(
                onPressed: onRetry,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.coral,
                ),
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('تلاش دوباره'),
              ),
              TextButton(
                onPressed: onBack,
                child: const Text(
                  'بازگشت',
                  style: TextStyle(color: Colors.white70),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
