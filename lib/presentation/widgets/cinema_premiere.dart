import 'package:flutter/material.dart';

import '../../core/theme/app_motion.dart';

/// Original, locally rendered cinema diorama. One bounded entrance animation,
/// no auto-playing sound, no network image, and no active idle ticker.
class CinemaPremiere extends StatelessWidget {
  const CinemaPremiere({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final motion = context.motion;
    return Semantics(
      button: true,
      child: Material(
        color: const Color(0xff310b20),
        elevation: 3,
        shadowColor: const Color(0xff250b19).withOpacity(.45),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(26),
          side: const BorderSide(color: Color(0xffb67d45), width: 1.2),
        ),
        clipBehavior: Clip.antiAlias,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final narrow = constraints.maxWidth < 310 ||
                MediaQuery.textScalerOf(context).scale(1) > 1.35;
            return Stack(
              children: [
                Positioned.fill(
                  child: ExcludeSemantics(
                    child: RepaintBoundary(
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: SizedBox(
                          width: constraints.maxWidth * (narrow ? .42 : .60),
                          height: double.infinity,
                          child: TweenAnimationBuilder<double>(
                            tween: Tween(begin: motion.enabled ? .94 : 1, end: 1),
                            duration: motion.dur(AppMotion.slow),
                            curve: AppMotion.curveEntrance,
                            builder: (context, value, child) =>
                                Transform.scale(scale: value, child: child),
                            child: Image.asset(
                              'asset/images/cinema_premiere.webp',
                              fit: BoxFit.cover,
                              alignment: Alignment.center,
                              cacheWidth: 720,
                              errorBuilder: (_, __, ___) =>
                                  const ColoredBox(color: Color(0xff4c1630)),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned.fill(
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.centerRight,
                          end: Alignment.centerLeft,
                          stops: const [0, .35, .65, 1],
                          colors: [
                            const Color(0xff310b20),
                            const Color(0xff310b20).withOpacity(.98),
                            const Color(0xff310b20).withOpacity(.44),
                            const Color(0xff310b20).withOpacity(.08),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned.fill(
                  child: Material(
                    type: MaterialType.transparency,
                    child: InkWell(onTap: onTap),
                  ),
                ),
                IgnorePointer(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                        constraints.maxWidth * (narrow ? .27 : .40),
                        16, 16, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.local_activity_rounded,
                                color: Color(0xffffd892), size: 17),
                            SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                'بلیت سینمایی',
                                style: TextStyle(
                                  color: Color(0xffffd892),
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 7),
                        const Text(
                          'سینمای من',
                          style: TextStyle(
                            color: Color(0xfffff2e2),
                            fontSize: 23,
                            fontWeight: FontWeight.w900,
                            height: 1.25,
                          ),
                        ),
                        const SizedBox(height: 5),
                        const Text(
                          'چند دقیقه وقت داری؟',
                          style: TextStyle(
                            color: Color(0xffffd0dc),
                            fontSize: 13,
                            height: 1.4,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                            color: const Color(0xffffd892),
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Flexible(
                                child: Text('ورود به سالن',
                                    style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w900,
                                        color: Color(0xff310b20))),
                              ),
                              SizedBox(width: 4),
                              Icon(Icons.arrow_back_rounded,
                                  size: 17, color: Color(0xff310b20)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
