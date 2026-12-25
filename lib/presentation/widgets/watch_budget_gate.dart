import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/services/app_preferences.dart';
import '../../data/providers/cartoons_provider.dart';

/// Measures foreground time in the player (including loading/paused video).
/// Removing the player when time is up disposes either playback implementation.
/// Not a system-level screen time lock; Android data/clock changes can reset it.
class WatchBudgetGate extends ConsumerStatefulWidget {
  const WatchBudgetGate({
    required this.child,
    this.now = DateTime.now,
    super.key,
  });

  final Widget child;
  final DateTime Function() now;

  @override
  ConsumerState<WatchBudgetGate> createState() => _WatchBudgetGateState();
}

class _WatchBudgetGateState extends ConsumerState<WatchBudgetGate>
    with WidgetsBindingObserver {
  late final AppPreferences _preferences;
  late String _day;
  late bool _blocked;
  Timer? _timer;
  int _lastTick = 0;
  int _pending = 0;

  bool get _limitReached {
    final limit = ref.read(watchLimitProvider);
    return limit > 0 &&
        _preferences.watchSecondsForDay(_day) + _pending >= limit * 60;
  }

  @override
  void initState() {
    super.initState();
    _preferences = ref.read(appPreferencesProvider);
    _day = AppPreferences.watchDay(widget.now());
    _blocked = _limitReached;
    WidgetsBinding.instance.addObserver(this);
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    if (lifecycle == null || lifecycle == AppLifecycleState.resumed) {
      _start();
    }
  }

  void _flush() {
    if (_pending == 0) return;
    final seconds = _pending;
    _pending = 0;
    unawaited(_preferences.addWatchSeconds(_day, seconds));
  }

  void _refreshDay() {
    final day = AppPreferences.watchDay(widget.now());
    if (_day != day) {
      _flush();
      _day = day;
    }
  }

  void _setBlocked(bool value) {
    if (value != _blocked && mounted) {
      setState(() => _blocked = value);
    }
  }

  void _start() {
    _timer?.cancel();
    _refreshDay();
    _setBlocked(_limitReached);
    _lastTick = 0;
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      final seconds = timer.tick - _lastTick;
      _lastTick = timer.tick;
      _refreshDay();
      if (!_blocked && !_limitReached) _pending += seconds;
      final blocked = _limitReached;
      if (_pending >= 5 || blocked) _flush();
      _setBlocked(blocked);
    });
  }

  void _stop() {
    _timer?.cancel();
    _timer = null;
    _flush();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _start();
    } else {
      _stop();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_blocked) return widget.child;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.bedtime_rounded,
                      size: 76, color: Theme.of(context).colorScheme.primary),
                  const SizedBox(height: 18),
                  Text('وقت استراحت رسیده!',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.headlineSmall),
                  const SizedBox(height: 12),
                  const Text(
                    'زمان تماشای امروز تمام شده. فردا دوباره می‌تونی کارتون ببینی. بازی‌ها هنوز در دسترس هستند!',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 22),
                  FilledButton.icon(
                    onPressed: () => Navigator.of(context).maybePop(),
                    icon: const Icon(Icons.arrow_forward_rounded),
                    label: const Text('بازگشت'),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                      'والدین می‌توانند مدت تماشا را در تنظیمات تغییر دهند.',
                      textAlign: TextAlign.center),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
