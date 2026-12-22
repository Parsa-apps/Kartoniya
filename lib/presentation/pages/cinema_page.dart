import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/navigation/app_routes.dart';
import '../../core/utils/fa_digits.dart';
import '../../data/providers/cartoons_provider.dart';
import '../../domain/cinema.dart';
import '../widgets/cartoon_artwork.dart';
import 'player_page.dart';

// پالت مخملی عمیق «سینمای من»: شرابیِ کرمسی، زعفرانی ملایم و کرم گرم؛
// خیابانِ آرام و خانوادگی برای انتخاب زمان تماشا.
const _velvetBg = Color(0xff2A0713);
const _velvetTop = Color(0xff4C0E27);
const _velvetCard = Color(0xff58142D);
const _velvetCardDeep = Color(0xff3A0A1C);
const _crimsonButton = Color(0xffA91638);
const _cream = Color(0xfffff2e2);
const _roseText = Color(0xffffd0dc);
const _champagne = Color(0xffffd892);
const _curtainGold = Color(0xffe8b863);

String _clock(int seconds) =>
    toFaDigits('${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}');

class CinemaTicket extends StatelessWidget {
  const CinemaTicket({super.key});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
        child: Material(
          borderRadius: BorderRadius.circular(26),
          clipBehavior: Clip.antiAlias,
          elevation: 4,
          shadowColor: const Color(0xff3A0A1C).withOpacity(.35),
          child: Ink(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
                colors: [_velvetCard, _velvetCardDeep, Color(0xff6A1635)],
              ),
            ),
            child: InkWell(
              onTap: () => pushAppPage<void>(context, const CinemaPage()),
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Row(
                  children: [
                    const TransformIcon(),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text(
                            'سینمای من',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: _cream,
                              fontWeight: FontWeight.w900,
                              fontSize: 21,
                            ),
                          ),
                          const SizedBox(height: 3),
                          const Text(
                            'چند دقیقه وقت داری؟',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: _roseText, fontSize: 14),
                          ),
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_left_rounded,
                        color: _champagne, size: 30),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
}

class TransformIcon extends StatelessWidget {
  const TransformIcon({super.key});
  @override
  Widget build(BuildContext context) => Transform.rotate(
        angle: -.18,
        child: const CircleAvatar(
          backgroundColor: _champagne,
          radius: 25,
          child: Icon(
            Icons.confirmation_number_rounded,
            color: Color(0xff6E122D),
            size: 28,
          ),
        ),
      );
}

class CinemaPage extends ConsumerStatefulWidget {
  const CinemaPage({super.key});
  @override
  ConsumerState<CinemaPage> createState() => _CinemaState();
}

class _CinemaState extends ConsumerState<CinemaPage> {
  int minutes = 10, round = 0;
  bool favorites = false;

  @override
  Widget build(BuildContext context) {
    final catalogue = ref.watch(cartoonsProvider);
    final saved = ref.watch(favoritesProvider);
    final history = ref.watch(watchHistoryProvider);
    return Scaffold(
      backgroundColor: _velvetBg,
      appBar: AppBar(
        backgroundColor: _velvetBg,
        elevation: 0,
        scrolledUnderElevation: 0,
        foregroundColor: _cream,
        iconTheme: const IconThemeData(color: _cream),
        title: const Text(
          'سینمای من',
          style: TextStyle(
            color: _cream,
            fontWeight: FontWeight.w900,
            fontSize: 24,
          ),
        ),
      ),
      body: SafeArea(
        child: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [_velvetTop, _velvetBg, Color(0xff1B040C)],
              stops: [0.0, 0.32, 1.0],
            ),
          ),
          child: catalogue.when(
            error: (_, __) => Center(
              child: FilledButton(
                style: FilledButton.styleFrom(backgroundColor: _crimsonButton),
                onPressed: () => ref.invalidate(cartoonsProvider),
                child: const Text('تلاش دوباره',
                    style: TextStyle(color: _cream, fontSize: 16)),
              ),
            ),
            loading: () => const Center(
              child: CircularProgressIndicator(color: _champagne),
            ),
            data: (shows) {
              final list = makeProgram(shows, minutes, round,
                  only: favorites ? saved : null, history: history);
              final total = runningTime(list);
              return ListView(
                padding: const EdgeInsets.fromLTRB(18, 8, 18, 32),
                children: [
                  const Text(
                    'چند دقیقه وقت داری؟',
                    style: TextStyle(
                      fontSize: 26,
                      color: _cream,
                      fontWeight: FontWeight.w900,
                      height: 1.3,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'سالن دنج و مخملی فقط برای توست؛ بلیتت را بگیر و با خیال راحت بنشین.',
                    style: TextStyle(color: _roseText, fontSize: 14.5, height: 1.5),
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      for (final t in [5, 10, 15, 30])
                        OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            backgroundColor: minutes == t
                                ? _champagne
                                : const Color(0xff3D0B1E),
                            foregroundColor:
                                minutes == t ? _velvetCardDeep : _cream,
                            side: BorderSide(
                              color: minutes == t
                                  ? _champagne
                                  : _curtainGold.withOpacity(.75),
                              width: 1.4,
                            ),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 12),
                            minimumSize: const Size(72, 50),
                            textStyle: const TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w800,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                          onPressed: () => setState(() {
                            minutes = t;
                            round = 0;
                          }),
                          child: Semantics(
                            selected: minutes == t,
                            child: Text(toFaDigits('$t دقیقه')),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Container(
                    decoration: BoxDecoration(
                      color: const Color(0xff390B1C),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: _curtainGold.withOpacity(.26),
                      ),
                    ),
                    child: SwitchListTile.adaptive(
                      contentPadding:
                          const EdgeInsets.symmetric(horizontal: 14),
                      activeColor: _champagne,
                      activeTrackColor: _crimsonButton,
                      inactiveThumbColor: _cream,
                      inactiveTrackColor: const Color(0xff6A2040),
                      title: const Text(
                        'فقط از دلخواه‌هام',
                        style: TextStyle(
                          color: _cream,
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      value: favorites,
                      onChanged: (v) => setState(() {
                        favorites = v;
                        round = 0;
                      }),
                    ),
                  ),
                  if (list.isEmpty) ...[
                    const SizedBox(height: 22),
                    Text(
                      favorites && saved.isEmpty
                          ? 'هنوز کارتونی به دلخواه‌هات اضافه نکردی.'
                          : 'قسمتی با این زمان پیدا نشد. زمان بیشتری انتخاب کن.',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: _cream,
                        fontSize: 17,
                        height: 1.6,
                      ),
                    ),
                    if (favorites)
                      Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: TextButton(
                          style: TextButton.styleFrom(
                            foregroundColor: _champagne,
                            minimumSize: const Size(0, 48),
                            textStyle: const TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          onPressed: () => setState(() {
                            favorites = false;
                            round = 0;
                          }),
                          child: const Text('پیشنهاد از همهٔ کارتون‌ها'),
                        ),
                      ),
                  ] else ...[
                    const SizedBox(height: 6),
                    Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(26),
                        gradient: const LinearGradient(
                          begin: Alignment.topRight,
                          end: Alignment.bottomLeft,
                          colors: [_crimsonButton, _velvetCard, _velvetCardDeep],
                        ),
                        border: Border.all(
                          color: _curtainGold.withOpacity(.55),
                          width: 1.4,
                        ),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(18),
                        child: Column(
                          children: [
                            Row(
                              children: [
                                const Icon(Icons.confirmation_number_rounded,
                                    color: _champagne, size: 26),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    toFaDigits('${list.length} قسمت'),
                                    style: const TextStyle(
                                      color: _cream,
                                      fontSize: 17,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                                Text(
                                  _clock(total),
                                  textDirection: TextDirection.ltr,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w900,
                                    fontSize: 26,
                                    color: _champagne,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(10),
                              child: LinearProgressIndicator(
                                value: total / (minutes * 60),
                                color: _champagne,
                                backgroundColor: Colors.white24,
                                minHeight: 8,
                              ),
                            ),
                            const SizedBox(height: 12),
                            const Text(
                              'زمان تقریبی ویدیوهاست. برای پخش، روی هر قسمت بزن.',
                              style: TextStyle(color: _cream, fontSize: 14),
                            ),
                          ],
                        ),
                      ),
                    ),
                    for (final item in list)
                      Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: Material(
                          color: const Color(0xff3F0D21),
                          borderRadius: BorderRadius.circular(20),
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            onTap: () => pushAppPageFade<void>(
                              context,
                              PlayerPage(
                                cartoon: item.show,
                                episode: item.episode,
                              ),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.all(12),
                              child: Row(
                                children: [
                                  SizedBox.square(
                                    dimension: 68,
                                    child: CartoonArtwork(
                                      cartoon: item.show,
                                      borderRadius: 14,
                                      showPlayAffordance: false,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          item.episode.title,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 15.5,
                                            height: 1.3,
                                            fontWeight: FontWeight.w800,
                                            color: _cream,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          item.show.title,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 13,
                                            color: _roseText,
                                          ),
                                        ),
                                        const SizedBox(height: 3),
                                        Text(
                                          _clock(item.episode.durationSeconds),
                                          textDirection: TextDirection.ltr,
                                          style: const TextStyle(
                                            color: _champagne,
                                            fontWeight: FontWeight.w700,
                                            fontSize: 13.5,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  const Icon(
                                    Icons.play_circle_fill_rounded,
                                    color: _champagne,
                                    size: 38,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    const SizedBox(height: 18),
                    if (makeProgram(shows, minutes, round + 1,
                                    only: favorites ? saved : null,
                                    history: history)
                                .first
                                .episode
                                .id !=
                            list.first.episode.id)
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: _champagne,
                          foregroundColor: _velvetCardDeep,
                          minimumSize: const Size(0, 54),
                          textStyle: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        onPressed: () => setState(() => round++),
                        icon: const Icon(Icons.shuffle_rounded),
                        label: const Text('یه پیشنهاد دیگه'),
                      ),
                  ],
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
