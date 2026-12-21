import 'package:flutter/material.dart';

/// External destinations require a simple confirmation, not a math puzzle.
Future<bool> showParentalGate(BuildContext context) async =>
    await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('باز کردن پیوند بیرونی'),
        content:
            const Text('این پیوند خارج از کارتونیا باز می‌شود. ادامه می‌دهید؟'),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(dialog).pop(false),
              child: const Text('انصراف')),
          FilledButton(
              onPressed: () => Navigator.of(dialog).pop(true),
              child: const Text('ادامه')),
        ],
      ),
    ) ??
    false;
