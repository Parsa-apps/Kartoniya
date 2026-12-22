import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/services/app_haptics.dart';
import '../../core/services/mascot_feedback.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_motion.dart';

/// حالت‌های احساسی شخصیت «پاندای فندقی»، پاندای قرمز سه‌بعدی کارتونیا.
enum MascotMood { happy, sleepy, confused, cheering, sad }

/// دارایی‌های سه‌بعدی «پاندای فندقی» که از مدل اصلی بلندر کاربر رندر شده‌اند.
///
/// همهٔ پوزها از یک دوربین ثابت در کادر ۳۶۰×۳۶۰ با پس‌زمینهٔ شفاف ساخته شده‌اند
/// تا تعویض فریم‌ها بدون پرش و بدون برش دُم یا دست اجرا شود.
abstract final class PandaAssets {
  static const pandaIdle0 = 'asset/images/panda_idle_0.webp';
  static const pandaIdle1 = 'asset/images/panda_idle_1.webp';
  static const pandaBlink = 'asset/images/panda_blink.webp';
  static const pandaWave0 = 'asset/images/panda_wave_0.webp';
  static const pandaWave1 = 'asset/images/panda_wave_1.webp';
  static const pandaWave2 = 'asset/images/panda_wave_2.webp';
  static const pandaLaugh0 = 'asset/images/panda_laugh_0.webp';
  static const pandaLaugh1 = 'asset/images/panda_laugh_1.webp';
  static const pandaCrouch = 'asset/images/panda_crouch.webp';
  static const pandaJump = 'asset/images/panda_jump.webp';
  static const pandaCheer = 'asset/images/panda_cheer.webp';
  static const pandaClap0 = 'asset/images/panda_clap_0.webp';
  static const pandaClap1 = 'asset/images/panda_clap_1.webp';
  static const pandaSleepy0 = 'asset/images/panda_sleepy_0.webp';
  static const pandaSleepy1 = 'asset/images/panda_sleepy_1.webp';
  static const pandaSad0 = 'asset/images/panda_sad_0.webp';
  static const pandaSad1 = 'asset/images/panda_sad_1.webp';
  static const pandaCurious0 = 'asset/images/panda_curious_0.webp';
  static const pandaCurious1 = 'asset/images/panda_curious_1.webp';
  static const pandaShy = 'asset/images/panda_shy.webp';
  static const pandaTumble = 'asset/images/panda_tumble.webp';
  static const pandaWiggle = 'asset/images/panda_wiggle.webp';
  static const pandaBow = 'asset/images/panda_bow.webp';
  static const pandaPoint = 'asset/images/panda_point.webp';

  /// پرترهٔ چهرهٔ پاندای فندقی برای کاشی لوگوی برند.
  static const faceMark = 'asset/images/fandaq/face_mark.webp';

  /// قاب پایهٔ شخصیت برای پیش‌بارگذاری و تست دارایی‌ها.
  static const still = pandaIdle0;

  /// همهٔ ۲۴ پوز کامل سه‌بعدی پاندای فندقی.
  static const all = <String>[
    pandaIdle0,
    pandaIdle1,
    pandaBlink,
    pandaWave0,
    pandaWave1,
    pandaWave2,
    pandaLaugh0,
    pandaLaugh1,
    pandaCrouch,
    pandaJump,
    pandaCheer,
    pandaClap0,
    pandaClap1,
    pandaSleepy0,
    pandaSleepy1,
    pandaSad0,
    pandaSad1,
    pandaCurious0,
    pandaCurious1,
    pandaShy,
    pandaTumble,
    pandaWiggle,
    pandaBow,
    pandaPoint,
  ];
}

/// نام قدیمی کلاس دارایی‌ها به‌صورت مستعار سالم مانده تا نشان برند و بقیهٔ
/// ارجاع‌ها همچنان درست کار کنند؛ محتوا اکنون پاندای فندقیی سه‌بعدی است.
typedef FandaqAssets = PandaAssets;

/// «پاندای فندقی» — شخصیت اصلی و راهنمای کارتونیا با فریم‌های کامل سه‌بعدی.
///
/// به‌جای لایه‌های گردوی قبلی، فریم‌های رندرشده در بلندر را با تنفس و تاب آرام،
/// پلک زدن، سلام دستی و واکنش به لمس ترکیب می‌کند. اندازهٔ ویجت بیرونی همیشه
/// دقیقاً همان `width` و `height` خواسته‌شده است. با «کاهش حرکت» تمام تیکرها
/// متوقف می‌شوند و فریم ثابت همان حالت نمایش داده می‌شود.
class KartoniyaMascot extends StatefulWidget {
  const KartoniyaMascot({
    super.key,
    this.mood = MascotMood.happy,
    this.size = 96,
    this.width,
    this.height,
    this.accent = AppColors.sky,
    this.float = true,
    this.onTap,
    this.semanticLabel = 'پاندای فندقی، شخصیت کارتونی کارتونیا',
    this.interactive = true,
    this.entrance = false,
    this.greet = false,
    this.animate = true,
  });

  final MascotMood mood;
  final double size;
  final double? width;
  final double? height;
  final Color accent;
  final bool float;
  final VoidCallback? onTap;
  final String semanticLabel;
  final bool interactive;
  final bool entrance;
  final bool greet;
  final bool animate;

  @override
  State<KartoniyaMascot> createState() => _KartoniyaMascotState();
}

class _KartoniyaMascotState extends State<KartoniyaMascot>
    with TickerProviderStateMixin {
  late final AnimationController _idle;
  late final AnimationController _react;
  late final AnimationController _greetController;
  late final AnimationController _entranceController;

  static const _funTapPoses = <String>[
    PandaAssets.pandaLaugh0,
    PandaAssets.pandaJump,
    PandaAssets.pandaCheer,
    PandaAssets.pandaTumble,
    PandaAssets.pandaClap1,
    PandaAssets.pandaWiggle,
    PandaAssets.pandaShy,
    PandaAssets.pandaLaugh1,
  ];

  int _tapIndex = 0;
  String _activeTapPose = PandaAssets.pandaLaugh0;
  int _waveFrame = 0;

  @override
  void initState() {
    super.initState();
    final motionOnAtStart = context.motionEnabledAtInit;
    _idle = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 4600),
    );
    _react = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 760),
    );
    _greetController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..addListener(_onGreetTick);
    _entranceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 560),
      value: widget.entrance ? 0 : 1,
    );
    if (widget.entrance && motionOnAtStart) {
      _entranceController.forward();
    } else {
      _entranceController.value = 1;
    }
    if (widget.greet && motionOnAtStart) {
      _greetController.forward(from: 0);
    }
  }

  void _onGreetTick() {
    if (!mounted) {
      return;
    }
    const order = <int>[0, 1, 2, 1];
    final phase = (_greetController.value * 8).floor() % 4;
    final next = order[phase];
    if (_waveFrame != next) {
      setState(() => _waveFrame = next);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncTickers();
  }

  @override
  void didUpdateWidget(covariant KartoniyaMascot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.greet && !oldWidget.greet && context.motion.enabled) {
      _greetController.forward(from: 0);
    }
    if (widget.entrance && !oldWidget.entrance) {
      if (context.motion.enabled) {
        _entranceController.forward(from: 0);
      } else {
        _entranceController.value = 1;
      }
    }
    if (!context.motion.enabled) {
      _greetController.stop();
      _react.stop();
    }
    _syncTickers();
  }

  void _syncTickers() {
    final shouldIdle =
        widget.animate && context.motion.enabled && TickerMode.of(context);
    if (shouldIdle) {
      if (!_idle.isAnimating) {
        _idle.repeat();
      }
    } else {
      if (_idle.isAnimating) {
        _idle.stop();
      }
      if (_idle.value != 0) {
        _idle.value = 0;
      }
    }
  }

  @override
  void dispose() {
    _greetController.removeListener(_onGreetTick);
    _idle.dispose();
    _react.dispose();
    _greetController.dispose();
    _entranceController.dispose();
    super.dispose();
  }

  void _handleTap() {
    if (!widget.interactive) {
      return;
    }
    if (context.motion.enabled) {
      _greetController.stop();
      AppHaptics.selection();
      setState(() {
        _activeTapPose = _funTapPoses[_tapIndex % _funTapPoses.length];
        _tapIndex++;
      });
      _react.forward(from: 0);
    }
    MascotFeedback.poke();
    widget.onTap?.call();
  }

  String _poseFor(double idleT, bool motionEnabled) {
    if (_react.isAnimating && motionEnabled) {
      return _activeTapPose;
    }
    if (_greetController.isAnimating && motionEnabled) {
      return switch (_waveFrame) {
        0 => PandaAssets.pandaWave0,
        1 => PandaAssets.pandaWave1,
        _ => PandaAssets.pandaWave2,
      };
    }
    switch (widget.mood) {
      case MascotMood.sleepy:
        return (motionEnabled && idleT >= .5)
            ? PandaAssets.pandaSleepy1
            : PandaAssets.pandaSleepy0;
      case MascotMood.confused:
        return (motionEnabled && idleT >= .5)
            ? PandaAssets.pandaCurious1
            : PandaAssets.pandaCurious0;
      case MascotMood.sad:
        return (motionEnabled && idleT >= .5)
            ? PandaAssets.pandaSad1
            : PandaAssets.pandaSad0;
      case MascotMood.cheering:
        if (!motionEnabled) {
          return PandaAssets.pandaCheer;
        }
        return const <String>[
          PandaAssets.pandaCheer,
          PandaAssets.pandaJump,
          PandaAssets.pandaClap1,
        ][(idleT * 4).floor() % 3];
      case MascotMood.happy:
        if (motionEnabled &&
            widget.animate &&
            idleT >= .86 &&
            idleT <= .93) {
          return PandaAssets.pandaBlink;
        }
        final flip = motionEnabled && idleT >= .25 && idleT < .62;
        return flip ? PandaAssets.pandaIdle1 : PandaAssets.pandaIdle0;
    }
  }

  @override
  Widget build(BuildContext context) {
    final w = widget.width ?? widget.size;
    final h = widget.height ?? widget.size;
    final motion = context.motion;
    final showSleepZ = widget.mood == MascotMood.sleepy && motion.enabled;
    final entranceOn = widget.entrance && motion.enabled;

    final body = SizedBox(
      width: w,
      height: h,
      child: AnimatedBuilder(
        animation: Listenable.merge(<Listenable>[
          _idle,
          _react,
          _greetController,
          _entranceController,
        ]),
        builder: (context, _) {
          final mOn = motion.enabled && widget.animate;
          final t = mOn ? _idle.value : 0.0;
          final breath = mOn ? math.sin(t * 2 * math.pi * 2) : 0.0;
          final bob = widget.float && mOn ? math.sin(t * 2 * math.pi) : 0.0;
          final dy = widget.float ? bob * h * .018 : breath * h * .006;

          var reactScale = 1.0;
          var reactAngle = 0.0;
          var jumpLift = 0.0;
          if (_react.isAnimating && motion.enabled) {
            final r = _react.value;
            reactScale = 1 + .12 * math.sin(math.pi * r);
            jumpLift = -h * .07 * math.sin(math.pi * r);
            reactAngle = _activeTapPose == PandaAssets.pandaTumble
                ? math.pi * 2 * r
                : .09 * math.sin(r * 4 * math.pi);
          }
          if (_greetController.isAnimating && motion.enabled) {
            reactAngle += .04 * math.sin(_greetController.value * 6 * math.pi);
          }

          final entranceT = entranceOn
              ? AppMotion.curveEntrance.transform(_entranceController.value)
              : 1.0;
          final entranceScale = entranceOn ? (.92 + .08 * entranceT) : 1.0;
          final scaleY =
              ((1 + .024 * breath) * reactScale * entranceScale)
                  .clamp(.4, 2.0)
                  .toDouble();
          final scaleX =
              ((1 - .016 * breath) * (2 - reactScale) * entranceScale)
                  .clamp(.4, 2.0)
                  .toDouble();
          final pose = _poseFor(t, motion.enabled);

          return Stack(
            fit: StackFit.expand,
            children: [
              if (showSleepZ) ...[
                Positioned(
                  left: w * .58,
                  top: h * .15 - (mOn ? ((t * 2 % 1.0) * h * .035) : 0),
                  child: IgnorePointer(
                    child: Text(
                      'z',
                      style: TextStyle(
                        fontSize:
                            (math.min(w, h) * .15).clamp(8.0, 30.0).toDouble(),
                        fontWeight: FontWeight.w900,
                        color: widget.accent,
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: w * .74,
                  top: h * .05 - (mOn ? (((t * 2 + .5) % 1.0) * h * .035) : 0),
                  child: IgnorePointer(
                    child: Text(
                      'z',
                      style: TextStyle(
                        fontSize:
                            (math.min(w, h) * .19).clamp(10.0, 34.0).toDouble(),
                        fontWeight: FontWeight.w900,
                        color: widget.accent,
                      ),
                    ),
                  ),
                ),
              ],
              Transform.translate(
                offset: Offset(
                  0,
                  dy + jumpLift + (entranceOn ? (1 - entranceT) * 14 : 0),
                ),
                child: Transform(
                  alignment: Alignment.bottomCenter,
                  transform: Matrix4.diagonal3Values(scaleX, scaleY, 1),
                  child: Transform.rotate(
                    angle: reactAngle,
                    alignment: Alignment.bottomCenter,
                    child: Opacity(
                      opacity: entranceOn ? entranceT.clamp(0.0, 1.0) : 1.0,
                      child: Image.asset(
                        pose,
                        width: w,
                        height: h,
                        fit: BoxFit.contain,
                        alignment: Alignment.bottomCenter,
                        filterQuality: FilterQuality.medium,
                        gaplessPlayback: true,
                        excludeFromSemantics: true,
                        errorBuilder: (context, error, stackTrace) => Center(
                          child: Icon(
                            Icons.pets_rounded,
                            color: widget.accent,
                            size: math.min(w, h) * .45,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );

    return Semantics(
      container: true,
      button: widget.interactive,
      enabled: widget.interactive,
      label: widget.semanticLabel,
      child: widget.interactive
          ? GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _handleTap,
              child: body,
            )
          : body,
    );
  }
}
