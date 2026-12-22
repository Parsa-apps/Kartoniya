import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/fa_digits.dart';
import '../../data/providers/cartoons_provider.dart';

/// نوار بازخورد کارتون، کاملاً بیرون و «زیر» کادر ویدیو.
///
/// شامل خوشت‌آمد / خوشت‌نیومد (که همدیگر را سوییچ می‌کنند و ذخیره می‌شوند)،
/// افزودن و حذف از علاقه‌مندی‌ها (متصل به `favoritesProvider` و کلید ذخیره‌سازی
/// `favorite_cartoon_ids`) و امتیاز ۱ تا ۵ ستاره با ذخیره‌سازی روی دستگاه.
///
/// عمداً `ConsumerWidget` نیست: پخش‌کننده گاهی بدون `ProviderScope` بالا می‌آید
/// (مثل تست چیدمان پلیر). در این حالت هم با تلاش برای خواندن کانتینر یا
/// `SharedPreferences` بدون هیچ استثنا کار می‌کند و وضعیت خود را بلافاصله به‌روز
/// می‌کند. وقتی [enabled] برابر false باشد (قفل والدین فعال) هیچ لمس فعالی روی
/// دکمه‌ها عمل نمی‌کند.
class PlayerFeedbackBar extends StatefulWidget {
  const PlayerFeedbackBar({
    required this.cartoonId,
    super.key,
    this.enabled = true,
  });

  final String cartoonId;
  final bool enabled;

  static const votesKey = 'cartoon_votes';
  static const ratingsKey = 'cartoon_ratings';

  @override
  State<PlayerFeedbackBar> createState() => _PlayerFeedbackBarState();
}

class _PlayerFeedbackBarState extends State<PlayerFeedbackBar> {
  SharedPreferences? _prefs;
  ProviderContainer? _container;
  bool _scopeChecked = false;
  bool _scopeSynced = false;

  int _vote = 0;
  int _rating = 0;
  bool _isFavorite = false;

  @override
  void initState() {
    super.initState();
    unawaited(_loadLocal());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_scopeChecked) {
      return;
    }
    _scopeChecked = true;
    try {
      _container = ProviderScope.containerOf(context, listen: false);
      _isFavorite =
          _container!.read(favoritesProvider).contains(widget.cartoonId);
      _scopeSynced = true;
    } catch (_) {
      _container = null;
    }
  }

  Future<void> _loadLocal() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!mounted) {
        return;
      }
      setState(() {
        _prefs = prefs;
        _vote = _readMap(prefs, PlayerFeedbackBar.votesKey)[widget.cartoonId] ?? 0;
        _rating =
            _readMap(prefs, PlayerFeedbackBar.ratingsKey)[widget.cartoonId] ?? 0;
        if (!_scopeSynced) {
          _isFavorite = (prefs.getStringList('favorite_cartoon_ids') ??
                  const <String>[])
              .contains(widget.cartoonId);
        }
      });
    } catch (_) {}
  }

  static Map<String, int> _readMap(SharedPreferences? prefs, String key) {
    if (prefs == null) {
      return <String, int>{};
    }
    final raw = prefs.getString(key);
    if (raw == null || raw.isEmpty) {
      return <String, int>{};
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) {
        return <String, int>{};
      }
      final out = <String, int>{};
      decoded.forEach((k, v) {
        if (v is num) {
          out[k] = v.toInt();
        }
      });
      return out;
    } on FormatException {
      return <String, int>{};
    }
  }

  Future<void> _persistMap(String key, Map<String, int> map) async {
    try {
      final prefs = _prefs ?? await SharedPreferences.getInstance();
      _prefs = prefs;
      await prefs.setString(key, jsonEncode(map));
    } catch (_) {}
  }

  void _tapVote(int value) {
    if (!widget.enabled) {
      return;
    }
    final next = _vote == value ? 0 : value;
    setState(() => _vote = next);
    final map = _readMap(_prefs, PlayerFeedbackBar.votesKey);
    if (next == 0) {
      map.remove(widget.cartoonId);
    } else {
      map[widget.cartoonId] = next;
    }
    unawaited(_persistMap(PlayerFeedbackBar.votesKey, map));
  }

  void _tapStar(int value) {
    if (!widget.enabled) {
      return;
    }
    final next = _rating == value ? 0 : value;
    setState(() => _rating = next);
    final map = _readMap(_prefs, PlayerFeedbackBar.ratingsKey);
    if (next == 0) {
      map.remove(widget.cartoonId);
    } else {
      map[widget.cartoonId] = next;
    }
    unawaited(_persistMap(PlayerFeedbackBar.ratingsKey, map));
  }

  void _tapFavorite() {
    if (!widget.enabled) {
      return;
    }
    final container = _container;
    if (container != null) {
      try {
        container.read(favoritesProvider.notifier).toggle(widget.cartoonId);
        setState(() {
          _isFavorite =
              container.read(favoritesProvider).contains(widget.cartoonId);
        });
        return;
      } catch (_) {
        _container = null;
      }
    }
    final next = !_isFavorite;
    setState(() => _isFavorite = next);
    unawaited(_saveFavLocal(next));
  }

  Future<void> _saveFavLocal(bool value) async {
    try {
      final prefs = _prefs ?? await SharedPreferences.getInstance();
      _prefs = prefs;
      final ids = <String>{
        ...(prefs.getStringList('favorite_cartoon_ids') ?? const <String>[]),
      };
      if (value) {
        ids.add(widget.cartoonId);
      } else {
        ids.remove(widget.cartoonId);
      }
      final sorted = ids.toList()..sort();
      await prefs.setStringList('favorite_cartoon_ids', sorted);
    } catch (_) {}
  }

  Widget _actionButton({
    required IconData icon,
    required Color color,
    required String label,
    required VoidCallback onTap,
    double width = 36,
  }) {
    return Semantics(
      label: label,
      button: true,
      enabled: widget.enabled,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: widget.enabled ? onTap : null,
          borderRadius: BorderRadius.circular(18),
          child: SizedBox(
            width: width,
            height: 30,
            child: Center(child: Icon(icon, size: 20, color: color)),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const muted = Color(0xFFB6C4DA);
    const bg = Color(0xFF162136);

    return Material(
      color: bg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: const BorderSide(color: Color(0x22FFFFFF)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _actionButton(
                icon: Icons.thumb_up_rounded,
                color: _vote == 1 ? AppColors.gold : muted,
                label: 'خوشت اومده',
                onTap: () => _tapVote(1),
              ),
              const SizedBox(width: 2),
              _actionButton(
                icon: Icons.thumb_down_rounded,
                color: _vote == -1 ? AppColors.coral : muted,
                label: 'خوشت نیومده',
                onTap: () => _tapVote(-1),
              ),
              const SizedBox(width: 4),
              _actionButton(
                icon: _isFavorite
                    ? Icons.favorite_rounded
                    : Icons.favorite_border_rounded,
                color: _isFavorite ? AppColors.pink : muted,
                label: _isFavorite
                    ? 'حذف از علاقه‌مندی‌ها'
                    : 'ذخیره در علاقه‌مندی‌ها',
                onTap: _tapFavorite,
              ),
              Container(
                width: 1,
                height: 18,
                margin: const EdgeInsets.symmetric(horizontal: 6),
                color: Colors.white24,
              ),
              for (var i = 1; i <= 5; i++)
                _actionButton(
                  icon: i <= _rating ? Icons.star_rounded : Icons.star_border,
                  color: i <= _rating ? AppColors.gold : muted,
                  label:
                      'امتیاز ${toFaDigits(i.toString())} ستاره',
                  width: 29,
                  onTap: () => _tapStar(i),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
