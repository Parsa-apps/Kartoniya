import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kartoniya/core/theme/app_motion.dart';
import 'package:kartoniya/presentation/widgets/kartoniya_mascot.dart';

void main() {
  testWidgets('lifecycle ticker wrapper keeps tickers running in foreground',
      (tester) async {
    // The paused branch of [AppLifecycleTickerMode] cannot be asserted here:
    // SchedulerBinding disables frames while the app lifecycle is paused, so
    // no rebuild could ever be pumped. This covers the foreground contract and
    // that the observer registers and is released without leaking.
    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.rtl,
        child: AppLifecycleTickerMode(child: _TickerModeProbe()),
      ),
    );
    expect(find.text('active'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    expect(tester.takeException(), isNull);
  });

  testWidgets('turning on reduced motion completes an active reveal',
      (tester) async {
    await tester.pumpWidget(const _RevealHost(reduced: false));
    await tester.pump(const Duration(milliseconds: 120));
    final before = tester.widget<FadeTransition>(find.byType(FadeTransition));
    expect(before.opacity.value, lessThan(1));

    await tester.pumpWidget(const _RevealHost(reduced: true));
    await tester.pump();
    final after = tester.widget<FadeTransition>(find.byType(FadeTransition));
    expect(after.opacity.value, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('system accessibility setting still reduces motion',
      (tester) async {
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.rtl,
        child: MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: MotionScope(
            info: const MotionInfo(reduced: false),
            child: Builder(
              builder: (context) => Text(
                context.motion.enabled ? 'motion-enabled' : 'motion-reduced',
              ),
            ),
          ),
        ),
      ),
    );

    expect(find.text('motion-reduced'), findsOneWidget);
  });

  testWidgets('mascot reacts to touch and is exposed as a button',
      (tester) async {
    var taps = 0;
    final semanticsHandle = tester.ensureSemantics();

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: KartoniyaMascot(
              size: 96,
              float: false,
              onTap: () => taps++,
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    // The semantics tree shows what a screen reader receives; the Semantics
    // widget itself only keeps its flags inside SemanticsProperties.
    final mascot = find.byType(KartoniyaMascot);
    expect(
      tester.getSemantics(mascot),
      containsSemantics(
        isButton: true,
        label: 'پاندای فندقی، شخصیت کارتونی کارتونیا',
      ),
    );
    // Dispose inside the test body: flutter_test fails a test whose semantics
    // handle is still open when the body finishes.
    semanticsHandle.dispose();

    await tester.tap(mascot);
    await tester.pump(const Duration(milliseconds: 180));
    expect(taps, 1);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
  });
}

class _RevealHost extends StatelessWidget {
  const _RevealHost({required this.reduced});

  final bool reduced;

  @override
  Widget build(BuildContext context) => Directionality(
        textDirection: TextDirection.rtl,
        child: MotionScope(
          info: MotionInfo(reduced: reduced),
          child: const StaggeredReveal(
            index: 0,
            child: Text('reveal'),
          ),
        ),
      );
}

class _TickerModeProbe extends StatelessWidget {
  const _TickerModeProbe();

  @override
  Widget build(BuildContext context) =>
      Text(TickerMode.of(context) ? 'active' : 'muted');
}
