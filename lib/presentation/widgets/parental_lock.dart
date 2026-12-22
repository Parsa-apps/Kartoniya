import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/fa_digits.dart';

/// یک پرسش حاصل‌ضرب ساده برای باز کردن قفل والدین (سخت برای کودک، آسان برای والدین).
class ParentalMathQuestion {
  ParentalMathQuestion._({
    required this.a,
    required this.b,
    required this.options,
  }) : answer = a * b;

  factory ParentalMathQuestion.random([math.Random? random]) {
    final rng = random ?? math.Random();
    final a = 3 + rng.nextInt(8); // ۳ تا ۱۰
    final b = 4 + rng.nextInt(6); // ۴ تا ۹
    final answer = a * b;

    final candidates = <int>[
      answer - 1,
      answer + 1,
      answer - 2,
      answer + 2,
      answer - a,
      answer + a,
      answer - b,
      answer + b,
      answer + 3,
      answer - 4,
      answer + 5,
      answer - 6,
    ]..shuffle(rng);

    final wrong = <int>[];
    for (final value in candidates) {
      if (value <= 0 || value == answer || wrong.contains(value)) {
        continue;
      }
      wrong.add(value);
      if (wrong.length == 3) {
        break;
      }
    }
    var fill = 7;
    while (wrong.length < 3) {
      final candidate = answer + fill;
      if (candidate > 0 && candidate != answer && !wrong.contains(candidate)) {
        wrong.add(candidate);
      }
      fill += 3;
    }

    final all = <int>[answer, ...wrong]..shuffle(rng);
    return ParentalMathQuestion._(
      a: a,
      b: b,
      options: List<int>.unmodifiable(all),
    );
  }

  final int a;
  final int b;
  final int answer;

  /// چهار گزینهٔ یکتا شامل پاسخ درست، به‌هم‌ریخته.
  final List<int> options;

  String get prompt =>
      '${toFaDigits(a.toString())} × ${toFaDigits(b.toString())} = ؟';
}

/// باز کردن پنجرهٔ بازگشایی قفل والدین با محدودیت ریاضی و اعداد فارسی.
///
/// بیرون زدن دست کودک روی صفحه (`barrierDismissible: false`) دیالوگ را نمی‌بندد.
/// اگر بازگشت سیستم زده شود، فقط دیالوگ بسته می‌شود و `false` برمی‌گردد؛ پخش‌کننده
/// همچنان قفل باقی می‌ماند (`PopScope` در خود پخش‌کننده خروج از آن را هم می‌گیرد).
/// فقط با انتخاب پاسخ درست `true` برمی‌گردد و پخش‌کننده قفل را باز می‌کند.
Future<bool> showParentalUnlockDialog(BuildContext context) async {
  final ok = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => const _ParentalUnlockDialog(),
  );
  return ok ?? false;
}

class _ParentalUnlockDialog extends StatefulWidget {
  const _ParentalUnlockDialog();

  @override
  State<_ParentalUnlockDialog> createState() => _ParentalUnlockDialogState();
}

class _ParentalUnlockDialogState extends State<_ParentalUnlockDialog> {
  ParentalMathQuestion _q = ParentalMathQuestion.random();
  bool _showWrongHint = false;

  void _pick(int value) {
    if (value == _q.answer) {
      Navigator.of(context).pop(true);
      return;
    }
    setState(() {
      _q = ParentalMathQuestion.random();
      _showWrongHint = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Dialog(
        backgroundColor: const Color(0xFF152238),
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: const BorderSide(color: Color(0x47FFC53D)),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 370),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: const TextScaler.linear(1),
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.lock_rounded,
                          color: AppColors.gold,
                          size: 22,
                        ),
                        SizedBox(width: 8),
                        Text(
                          'فقط برای والدین',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'برای باز کردن قفل صفحه، حاصل این ضرب را بگو.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Color(0xC7FFFFFF),
                        fontSize: 13,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      _q.prompt,
                      textDirection: TextDirection.ltr,
                      style: const TextStyle(
                        color: AppColors.goldLight,
                        fontSize: 28,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 12),
                    for (var row = 0; row < 2; row++) ...[
                      if (row > 0) const SizedBox(height: 8),
                      Row(
                        children: [
                          for (var col = 0; col < 2; col++) ...[
                            if (col > 0) const SizedBox(width: 10),
                            Expanded(
                              child: _optionButton(
                                _q.options[row * 2 + col],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                    if (_showWrongHint) ...[
                      const SizedBox(height: 10),
                      const Text(
                        'پاسخ درست نبود؛ این پرسش تازه را امتحان کن.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: AppColors.coralLight,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _optionButton(int value) {
    return SizedBox(
      height: 42,
      child: Material(
        color: const Color(0xFF263B5E),
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: ValueKey<String>('parental_option_$value'),
          onTap: () => _pick(value),
          child: Center(
            child: Text(
              toFaDigits(value.toString()),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
