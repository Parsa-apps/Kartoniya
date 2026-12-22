import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:video_player/video_player.dart';

import 'app_haptics.dart';

/// پخش امن و متنوع افکت‌های صوتی و لرزش هنگام لمس «پاندای فندقی» و حباب‌های شاد.
///
/// هشت فایل صوتی کوتاه در `asset/sounds/` بسته‌بندی شده‌اند و هر لمس پیاپی
/// یک صدای متفاوت از پُف‌شدهٔ تصادفی (با ضمانت عدم تکرار پشت‌سرهم) پخش می‌کند.
/// هنگام اجرای آزمون‌های Flutter (`FLUTTER_TEST`) فقط حافظهٔ داخلی و لرزش
/// ایمنِ [AppHaptics] فراخوانی می‌شوند و هیچ کانال بومی/پلیر پلتفرمی ساخته
/// نمی‌شود تا هیچ خطای MissingPlugin یا زمان‌بندی‌ای در تست‌ها رخ ندهد.
class MascotFeedback {
  MascotFeedback._();

  static const soundAssets = <String>[
    'asset/sounds/pishi_meow_1.wav',
    'asset/sounds/pishi_meow_2.wav',
    'asset/sounds/pishi_meow_3.wav',
    'asset/sounds/pishi_pop.wav',
    'asset/sounds/pishi_boing.wav',
    'asset/sounds/pishi_chime.wav',
    'asset/sounds/pishi_trill.wav',
    'asset/sounds/pishi_squeak.wav',
  ];

  static final bool isFlutterTest =
      Platform.environment.containsKey('FLUTTER_TEST');

  static final math.Random _random = math.Random(2026);
  static final List<int> _bag = <int>[];
  static int _lastIndex = -1;

  /// تاریخچهٔ صدهایی که واقعاً به دستگاه کاربر/تست ارائه شده‌اند.
  @visibleForTesting
  static final List<String> playedAssets = <String>[];

  /// شمارندهٔ لرزش‌های ثبت‌شده برای بررسی در آزمون‌های واحد.
  @visibleForTesting
  static int hapticTriggers = 0;

  static final Map<String, VideoPlayerController> _controllers =
      <String, VideoPlayerController>{};
  static final Map<String, Future<void>> _pendingInit =
      <String, Future<void>>{};

  /// هر ضربه/پره: هم لرزش حساس و هم یک افکت صوتی تازه و متفاوت از قبلی.
  static void poke({bool vibration = true}) {
    if (vibration) {
      hapticTriggers++;
      AppHaptics.vibrate();
    } else {
      AppHaptics.selection();
    }
    playNextSound();
  }

  /// یک صدای بعدی از مخزن ۸تایی را پخش می‌کند (بدون تکرار دو بار پیاپی).
  static void playNextSound() {
    final asset = soundAssets[_nextIndex()];
    playedAssets.add(asset);
    if (!isFlutterTest) {
      _playReal(asset);
    }
  }

  static int _nextIndex() {
    if (_bag.isEmpty) {
      _bag.addAll(List<int>.generate(soundAssets.length, (i) => i));
      _bag.shuffle(_random);
      if (_bag.last == _lastIndex) {
        // مبادله با خانهٔ ابتدایی باعث می‌شود اولین عنصرِ خارج‌شده (آخر لیست)
        // هرگز همان صدای قبلی نباشد؛ سپس در همین دور همهٔ ۸ صدا یک بار می‌آیند.
        final tmp = _bag.first;
        _bag.first = _bag.last;
        _bag.last = tmp;
      }
    }
    final next = _bag.removeLast();
    _lastIndex = next;
    return next;
  }

  static void _playReal(String asset) {
    unawaited(() async {
      try {
        var controller = _controllers[asset];
        if (controller == null || !controller.value.isInitialized) {
          if (controller == null) {
            controller = VideoPlayerController.asset(asset);
            _controllers[asset] = controller;
          }
          final initTarget = controller;
          final future = _pendingInit[asset] ??
              initTarget.initialize().then((_) async {
                try {
                  await initTarget.setVolume(1.0);
                } catch (_) {
                  // اگر تنظیم حجم پلتفرم پشتیبانی نشد، با صدای پیش‌فرض پخش ادامه می‌دهد.
                }
              });
          _pendingInit[asset] = future;
          try {
            await future;
          } on Object {
            // کد نصب/پلیر موقتاً در دسترس نیست؛ تلاش بعدی از سر گرفته می‌شود.
            _pendingInit.remove(asset);
          }
        }
        final ready = _controllers[asset];
        if (ready != null && ready.value.isInitialized) {
          await ready.seekTo(Duration.zero);
          await ready.play();
        }
      } on Object {
        // بازخورد صوتی تزئینی است و هرگز نباید لمس کاربر یا ناوبری را متوقف کند.
      }
    }());
  }

  @visibleForTesting
  static void resetHistory() {
    playedAssets.clear();
    hapticTriggers = 0;
  }
}
