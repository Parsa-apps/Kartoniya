import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../data/providers/cartoons_provider.dart';

/// نوار خلاصهٔ علاقه‌مندی کارتون، کاملاً بیرون و «زیر» کادر ویدیو.
///
/// به درخواست والدین و با تمرکز بر سادگی و آرامش ذهن کودک، امتیاز ستاره‌ای و
/// لایک/دیس‌لایک حذف شده‌اند و تنها دکمهٔ قلب «علاقه‌مندی‌ها» باقی مانده است.
/// قلب به `favoritesProvider` متصل است (کلید ذخیره‌سازی `favorite_cartoon_ids`)
/// و وقتی قفل والدین فعال باشد ([enabled] برابر false) غیرفعال است.
class PlayerFeedbackBar extends StatefulWidget {
  const PlayerFeedbackBar({
    required this.cartoonId,
    super.key,
    this.enabled = true,
  });

  final String cartoonId;
  final bool enabled;

  @override
  State<PlayerFeedbackBar> createState() => _PlayerFeedbackBarState();
}

class _PlayerFeedbackBarState extends State<PlayerFeedbackBar> {
  bool _favorite = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _loadFallback();
  }

  void _loadFallback() {
    unawaited(() async {
      try {
        final prefs = await SharedPreferences.getInstance();
        final list = prefs.getStringList('favorite_cartoon_ids') ?? const <String>[];
        if (mounted) setState(() => _favorite = list.contains(widget.cartoonId));
      } on Object {
        // محیط آزمون/حافظهٔ محلی آماده نیست؛ قلب در وضعیت اولیه می‌ماند.
      }
    }());
  }

  Set<String>? _containerFavorites() {
    try {
      final container = ProviderScope.containerOf(context, listen: false);
      return container.read(favoritesProvider);
    } on Object {
      return null;
    }
  }

  Future<void> _toggleFavorite() async {
    if (!widget.enabled || _busy) return;
    setState(() => _busy = true);
    final nextValue = !_favorite;
    setState(() => _favorite = nextValue);
    try {
      final container = ProviderScope.containerOf(context, listen: false);
      container.read(favoritesProvider.notifier).toggle(widget.cartoonId);
      if (mounted) {
        setState(() {
          final current = container.read(favoritesProvider);
          _favorite = current.contains(widget.cartoonId);
          _busy = false;
        });
        return;
      }
    } on Object {
      // بیرون از ProviderScope (مانند بعضی آزمون‌های چیدمان) با حافظهٔ محلی کار می‌کند.
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      final set = (prefs.getStringList('favorite_cartoon_ids') ?? const <String>[]).toSet();
      if (_favorite) {
        set.add(widget.cartoonId);
      } else {
        set.remove(widget.cartoonId);
      }
      await prefs.setStringList('favorite_cartoon_ids', set.toList());
    } on Object {
      if (mounted) setState(() => _favorite = !nextValue);
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final containerSet = _containerFavorites();
    final isFav = containerSet?.contains(widget.cartoonId) ?? _favorite;
    final color = !widget.enabled
        ? Colors.grey.shade500
        : (isFav ? const Color(0xFFE5486C) : Colors.grey.shade600);

    return Material(
      color: Colors.transparent,
      child: SizedBox(
        height: 44,
        child: Center(
          child: Tooltip(
            message: isFav ? 'حذف از علاقه‌مندی‌ها' : 'افزودن به علاقه‌مندی‌ها',
            child: InkWell(
              key: const ValueKey<String>('player_favorite_only_button'),
              borderRadius: BorderRadius.circular(22),
              onTap: widget.enabled ? _toggleFavorite : null,
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      isFav
                          ? Icons.favorite_rounded
                          : Icons.favorite_border_rounded,
                      color: color,
                      size: 24,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      fit: FlexFit.loose,
                      child: Text(
                        isFav ? 'علاقه‌مندی‌هایم' : 'افزودن به علاقه‌مندی‌ها',
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: widget.enabled
                              ? null
                              : Colors.grey.shade600,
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
    );
  }
}
