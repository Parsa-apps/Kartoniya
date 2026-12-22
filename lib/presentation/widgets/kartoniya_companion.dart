import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/navigation/app_routes.dart';
import '../../core/theme/app_motion.dart';
import '../../core/theme/app_theme.dart';
import '../../data/providers/cartoons_provider.dart';
import '../pages/cinema_page.dart';
import '../pages/profile_page.dart';
import '../pages/search_page.dart';
import '../../core/services/mascot_feedback.dart';
import 'kartoniya_guide.dart';
import 'kartoniya_mascot.dart';

/// شمارندهٔ لایه‌هایی که پاندای فندقیی شناور نباید رویشان دیده شود (مثل پخش ویدیو،
/// اسپلش و آن‌بوردینگ که پاندای فندقیی درشت خودشان آنجاست) را نگه می‌دارد.
abstract final class CompanionGate {
  static final ValueNotifier<int> count = ValueNotifier<int>(0);
  static int _depth = 0;
  static bool _syncScheduled = false;

  /// وضعیت آنی پنهان‌بودن؛ هم‌زمان و بدون ارسال نوتیفیکیشن تغییر می‌کند تا
  /// فراخوانی درون `initState` یا `dispose` هیچ‌وقت با قفل ساخت ویجت تداخل نکند.
  static bool get isHidden => _depth > 0;

  static void enter() {
    _depth++;
    _scheduleNotify();
  }

  static void leave() {
    if (_depth > 0) {
      _depth--;
    }
    _scheduleNotify();
  }

  static void _scheduleNotify() {
    if (_syncScheduled) return;
    _syncScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _syncScheduled = false;
      if (count.value != _depth) {
        count.value = _depth;
      }
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }
}

/// «پاندای فندقی» — دستیار و دوست همیشگی کارتونیا که در همهٔ برگه‌ها کنار کاربر می‌ماند.
///
/// - با کشیدن انگشت به هر لبه‌ای از صفحه می‌رود. بدنهٔ او یک جعبهٔ لمسی
///   مات (`HitTestBehavior.opaque`) دارد تا لمس پاندای فندقی فقط برای خود او
///   باشد و هرگز به دکمه‌ها یا کارت‌های زیرش پاس داده نشود.
/// - لمس کوتاه: یکی از ۸ اجرای بامزه (سلام دست، خنده، چرخش ۳۶۰ درجه، پریدن و
///   شادی، کف زدن، خجالت، کنجکاوی و رقص) همراه با حباب حرف‌های دوستانه.
/// - نگه‌داشتن انگشت یا دابل‌تپ: منوی راهنمای کارتونیا که در همهٔ صفحه‌ها باز
///   می‌شود و به بخش‌های اصلی برنامه می‌برد.
class KartoniyaCompanion extends StatefulWidget {
  const KartoniyaCompanion({super.key});

  static const double boxSize = 100;

  @override
  State<KartoniyaCompanion> createState() => _KartoniyaCompanionState();
}

class _KartoniyaCompanionState extends State<KartoniyaCompanion>
    with SingleTickerProviderStateMixin {
  static const _quips = <String>[
    'سلام! من پاندای فندقی هستم؛ از این به بعد هرجا بری دنبالت میام! 🐾',
    'یه دور خیلی سریع چرخیدم تا سرم گیج بره... گیج رفت! 😵',
    'خخخخ! فقط برای خنده‌ات نبود، خودم هم خنده‌ام گرفت!',
    'می‌دونی عینکم چی رو نشون می‌ده؟ اینکه باید یه کارتون باحال ببینیم!',
    'به دُمم دست نزن... خیلی خارش می‌آره! هیهی 😂',
    'من رقص یخی بلدم ولی الان هوا یخ نیست که دُمم گرم بمونه!',
    'دستپاچه پریدم؛ قهرمانی یعنی همین شادی!',
    'هیهی! دوباره بزن ببینم چکار می‌کنم!',
    'مشکلی پیش اومده؟ یه چرخ بزنم شاید حل بشه! هیهی',
    'نمی‌دونی چقدر گشنه‌ام... بهونه بیا حلوا بخورم!',
    'اگه سرعت دستت خوب باشه من از خواب هم بیدار می‌شم!',
    'برای اینکه راهنماییت کنم، یه لحظه دستت رو روی من نگه دار!',
  ];

  late final AnimationController _react;

  Offset? _topLeft;
  String? _quip;
  Timer? _quipTimer;
  Timer? _holdTimer;

  int? _activePointer;
  Offset _downGlobal = Offset.zero;
  Offset _topLeftAtDown = Offset.zero;
  int _downMs = 0;
  bool _moved = false;
  int? _lastQuickTapMs;

  int _actCounter = 0;
  int _currentAct = 0;

  @override
  void initState() {
    super.initState();
    _react = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1300),
    );
  }

  @override
  void dispose() {
    _holdTimer?.cancel();
    _quipTimer?.cancel();
    _react.dispose();
    super.dispose();
  }

  Offset _defaultTopLeft(Size screen) {
    final bottomInset = MediaQuery.maybePaddingOf(context)?.bottom ?? 0;
    final dy = math.max(
      64.0,
      screen.height - bottomInset - 230.0 - KartoniyaCompanion.boxSize,
    );
    return Offset(10, dy);
  }

  Offset _clampPos(Offset pos, Size screen) {
    final maxX = math.max(4.0, screen.width - KartoniyaCompanion.boxSize - 4.0);
    final maxY = math.max(4.0, screen.height - KartoniyaCompanion.boxSize - 4.0);
    return Offset(
      pos.dx.clamp(4.0, maxX).toDouble(),
      pos.dy.clamp(4.0, maxY).toDouble(),
    );
  }

  void _onDown(PointerDownEvent event, Size screen) {
    if (_activePointer != null) {
      return;
    }
    _activePointer = event.pointer;
    _downGlobal = event.position;
    _topLeftAtDown = _topLeft ?? _defaultTopLeft(screen);
    _downMs = event.timeStamp.inMilliseconds;
    _moved = false;
    _holdTimer?.cancel();
    _holdTimer = Timer(const Duration(milliseconds: 620), () {
      if (!mounted || _moved || _activePointer == null) {
        return;
      }
      _activePointer = null;
      _holdTimer = null;
      unawaited(_openGuide());
    });
  }

  void _onMove(PointerMoveEvent event, Size screen) {
    if (event.pointer != _activePointer) {
      return;
    }
    final delta = event.position - _downGlobal;
    if (!_moved && delta.distance > 10) {
      _moved = true;
      _holdTimer?.cancel();
      _holdTimer = null;
    }
    if (_moved) {
      setState(() {
        _topLeft = _clampPos(_topLeftAtDown + delta, screen);
      });
    }
  }

  void _onUp(PointerUpEvent event, Size screen) {
    if (event.pointer != _activePointer) {
      return;
    }
    _activePointer = null;
    _holdTimer?.cancel();
    _holdTimer = null;
    final elapsed = event.timeStamp.inMilliseconds - _downMs;
    if (_moved) {
      final cur = _topLeft ?? _topLeftAtDown;
      final snapLeft = cur.dx + KartoniyaCompanion.boxSize / 2 < screen.width / 2;
      setState(() {
        _topLeft = _clampPos(
          Offset(
            snapLeft ? 8.0 : screen.width - KartoniyaCompanion.boxSize - 8.0,
            cur.dy,
          ),
          screen,
        );
      });
      return;
    }
    final lastTap = _lastQuickTapMs;
    _lastQuickTapMs = event.timeStamp.inMilliseconds;
    if (lastTap != null && _lastQuickTapMs! - lastTap < 320) {
      _lastQuickTapMs = null;
      unawaited(_openGuide());
      return;
    }
    if (elapsed < 900) {
      _playFun();
    }
  }

  void _onCancel(PointerCancelEvent event) {
    if (event.pointer != _activePointer) {
      return;
    }
    _activePointer = null;
    _moved = false;
    _holdTimer?.cancel();
    _holdTimer = null;
  }

  void _playFun() {
    MascotFeedback.poke();
    final act = _actCounter % 8;
    _actCounter++;
    _currentAct = act;
    var quip = _quips[_actCounter % _quips.length];
    if (_actCounter == 1) {
      quip = 'سلام! من پاندای فندقی هستم؛ از این به بعد هرجا بری دنبالت میام! 🐾';
    }
    if (context.motion.enabled) {
      _react.forward(from: 0);
    }
    _quipTimer?.cancel();
    setState(() => _quip = quip);
    _quipTimer = Timer(const Duration(milliseconds: 2800), () {
      if (mounted) {
        setState(() => _quip = null);
      }
    });
  }

  Future<void> _openGuide() async {
    final nav = kartoniyaRootNavigatorKey.currentState;
    final overlayContext = nav?.overlay?.context;
    if (nav == null || overlayContext == null || !mounted) {
      return;
    }
    final destination = await showKartoniyaGuide(overlayContext);
    if (destination == null || !mounted) {
      return;
    }

    switch (destination) {
      case GuideDestination.popular:
        nav.popUntil((route) => route.isFirst);
        kartoniyaShellTab.value = 1;
      case GuideDestination.categories:
        try {
          ProviderScope.containerOf(context, listen: false)
              .read(selectedCategoryProvider.notifier)
              .state = null;
        } catch (_) {
      // خطای غیربحرانی نادیده گرفته می‌شود تا اجرای اصلی ادامه یابد.
    }
        nav.popUntil((route) => route.isFirst);
        kartoniyaShellTab.value = 2;
      case GuideDestination.search:
        nav.popUntil((route) => route.isFirst);
        nav.push<void>(MaterialPageRoute<void>(
          builder: (_) => const SearchRoutePage(),
        ));
      case GuideDestination.favorites:
        nav.popUntil((route) => route.isFirst);
        kartoniyaShellTab.value = 3;
      case GuideDestination.cinema:
        unawaited(
          nav.push<void>(kartoniyaPageRoute<void>(page: const CinemaPage())),
        );
      case GuideDestination.parents:
        unawaited(
          nav.push<void>(kartoniyaPageRoute<void>(page: const ProfilePage())),
        );
    }
  }

  String _currentFrame(double t) {
    switch (_currentAct) {
      case 0:
        const frames = <String>[
          PandaAssets.pandaWave0,
          PandaAssets.pandaWave1,
          PandaAssets.pandaWave2,
          PandaAssets.pandaWave1,
        ];
        return frames[(t * 8).floor() % 4];
      case 1:
        return (t * 6).floor() % 2 == 0
            ? PandaAssets.pandaLaugh0
            : PandaAssets.pandaLaugh1;
      case 2:
        return t < .72 ? PandaAssets.pandaIdle0 : PandaAssets.pandaTumble;
      case 3:
        if (t < .2) {
          return PandaAssets.pandaCrouch;
        }
        if (t < .7) {
          return PandaAssets.pandaJump;
        }
        return PandaAssets.pandaCheer;
      case 4:
        return (t * 10).floor() % 2 == 0
            ? PandaAssets.pandaClap0
            : PandaAssets.pandaClap1;
      case 5:
        return PandaAssets.pandaShy;
      case 6:
        return t < .5 ? PandaAssets.pandaCurious0 : PandaAssets.pandaCurious1;
      default:
        return PandaAssets.pandaWiggle;
    }
  }

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context);
    final reduced = !context.motion.enabled;
    return ValueListenableBuilder<int>(
      valueListenable: CompanionGate.count,
      builder: (context, depth, _) {
        if (depth > 0 || CompanionGate.isHidden) {
          return const SizedBox.shrink();
        }
        final topLeft = _clampPos(_topLeft ?? _defaultTopLeft(screen), screen);
        return Stack(
          fit: StackFit.expand,
          children: [
            Positioned(
              left: topLeft.dx,
              top: topLeft.dy,
              child: AnimatedBuilder(
                animation: _react,
                builder: (context, _) {
                  final animating = _react.isAnimating && !reduced;
                  final t = animating ? _react.value : 1.0;
                  final pose =
                      animating ? _currentFrame(t) : PandaAssets.pandaIdle0;

                  var angle = 0.0;
                  var scale = 1.0;
                  var lift = 0.0;
                  if (animating) {
                    switch (_currentAct) {
                      case 1:
                        scale = 1 + .06 * math.sin(t * 8 * math.pi);
                      case 2:
                        if (t < .72) {
                          angle = (t / .72) * 2 * math.pi;
                          lift = -screen.height *
                              .02 *
                              math.sin(t / .72 * math.pi);
                        }
                      case 3:
                        lift = -16 * math.sin(t * math.pi);
                      case 5:
                        angle = .09 * math.sin(t * 4 * math.pi);
                      case 7:
                        angle = .2 * math.sin(t * 6 * math.pi);
                      default:
                        break;
                    }
                  }
                  return Semantics(
                    button: true,
                    label: 'پاندای فندقی',
                    child: Listener(
                      behavior: HitTestBehavior.opaque,
                      onPointerDown: (e) => _onDown(e, screen),
                      onPointerMove: (e) => _onMove(e, screen),
                      onPointerUp: (e) => _onUp(e, screen),
                      onPointerCancel: _onCancel,
                      child: SizedBox(
                        width: KartoniyaCompanion.boxSize,
                        height: KartoniyaCompanion.boxSize,
                        child: IgnorePointer(
                          child: Transform.translate(
                            offset: Offset(0, lift),
                            child: Transform.rotate(
                              angle: angle,
                              child: Transform.scale(
                                scale: scale,
                                child: Image.asset(
                                  pose,
                                  width: KartoniyaCompanion.boxSize,
                                  height: KartoniyaCompanion.boxSize,
                                  fit: BoxFit.contain,
                                  gaplessPlayback: true,
                                  excludeFromSemantics: true,
                                  filterQuality: FilterQuality.medium,
                                  errorBuilder: (context, error, stackTrace) =>
                                      const SizedBox.shrink(),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            if (_quip != null) _bubble(topLeft, screen),
          ],
        );
      },
    );
  }

  Widget _bubble(Offset topLeft, Size screen) {
    final bubbleW = math.min(236.0, math.max(160.0, screen.width - 32));
    final rawLeft = topLeft.dx + KartoniyaCompanion.boxSize / 2 - bubbleW / 2;
    final left = rawLeft
        .clamp(12.0, math.max(12.0, screen.width - bubbleW - 12.0))
        .toDouble();
    final above = topLeft.dy > 130;
    return Positioned(
      left: left,
      top: above ? null : topLeft.dy + KartoniyaCompanion.boxSize + 2,
      bottom: above ? screen.height - topLeft.dy + 4 : null,
      width: bubbleW,
      child: IgnorePointer(
        child: Material(
          color: context.surfaceColor,
          elevation: 6,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(color: context.softBorderColor),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            child: Text(
              _quip!,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: context.appText.bodySmall?.copyWith(
                fontSize: 12.5,
                height: 1.45,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
