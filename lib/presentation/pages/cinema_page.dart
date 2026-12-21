import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/navigation/app_routes.dart';
import '../../core/monetization/catalog.dart';
import '../../core/monetization/monetization_provider.dart';
import '../../core/utils/fa_digits.dart';
import '../../data/providers/cartoons_provider.dart';
import '../../domain/cinema.dart';
import '../widgets/cartoon_artwork.dart';
import 'player_page.dart';

const _ink = Color(0xff19143e);
const _mint = Color(0xff91f9db);
const _gold = Color(0xffffdf8c);

String _clock(int seconds) =>
    toFaDigits('${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}');

class CinemaTicket extends StatelessWidget {
  const CinemaTicket({super.key});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
        child: Material(
          borderRadius: BorderRadius.circular(24),
          clipBehavior: Clip.antiAlias,
          child: Ink(
            decoration: const BoxDecoration(
                gradient: LinearGradient(colors: [
              Color(0xff302074),
              Color(0xff6533b2),
              Color(0xff352277)
            ])),
            child: InkWell(
              onTap: () => pushAppPage<void>(context, const CinemaPage()),
              child: const Padding(
                  padding: EdgeInsets.all(16),
                  child: Row(children: [
                    TransformIcon(),
                    SizedBox(width: 12),
                    Expanded(
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                          Text('سینمای من',
                              style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w900,
                                  fontSize: 19)),
                          Text('چند دقیقه وقت داری؟',
                              style:
                                  TextStyle(color: Colors.white, fontSize: 14)),
                        ])),
                    Icon(Icons.chevron_left_rounded, color: _mint, size: 30)
                  ])),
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
          backgroundColor: _gold,
          radius: 23,
          child: Icon(Icons.movie_filter_rounded, color: _ink, size: 27)));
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
    final membership = ref.watch(monetizationProvider);
    return Scaffold(
        backgroundColor: _ink,
        appBar: AppBar(
            backgroundColor: _ink,
            foregroundColor: Colors.white,
            title:
                const Text('سینمای من', style: TextStyle(color: Colors.white))),
        body: SafeArea(
            child: catalogue.when(
                error: (_, __) => Center(
                    child: FilledButton(
                        onPressed: () => ref.invalidate(cartoonsProvider),
                        child: const Text('تلاش دوباره'))),
                loading: () => const Center(
                    child: CircularProgressIndicator(color: _mint)),
                data: (shows) {
                  final playable = storeRelease
                      ? shows.where(membership.canWatch).toList()
                      : shows;
                  final list = makeProgram(playable, minutes, round,
                      only: favorites ? saved : null, history: history);
                  final total = runningTime(list);
                  return ListView(
                      padding: const EdgeInsets.fromLTRB(18, 8, 18, 32),
                      children: [
                        const Text('چند دقیقه وقت داری؟',
                            style: TextStyle(
                                fontSize: 23,
                                color: Colors.white,
                                fontWeight: FontWeight.w900)),
                        const SizedBox(height: 12),
                        Wrap(spacing: 8, runSpacing: 8, children: [
                          for (final t in [5, 10, 15, 30])
                            OutlinedButton(
                                style: OutlinedButton.styleFrom(
                                    backgroundColor: minutes == t
                                        ? _mint
                                        : Colors.transparent,
                                    foregroundColor:
                                        minutes == t ? _ink : Colors.white,
                                    side: const BorderSide(color: _mint),
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 13),
                                    minimumSize: const Size(56, 48)),
                                onPressed: () => setState(() {
                                      minutes = t;
                                      round = 0;
                                    }),
                                child: Semantics(
                                    selected: minutes == t,
                                    child: Text(toFaDigits('$t دقیقه'))))
                        ]),
                        SwitchListTile.adaptive(
                            contentPadding: EdgeInsets.zero,
                            activeColor: _mint,
                            title: const Text('فقط از دلخواه‌هام',
                                style: TextStyle(color: Colors.white)),
                            value: favorites,
                            onChanged: (v) => setState(() {
                                  favorites = v;
                                  round = 0;
                                })),
                        if (list.isEmpty) ...[
                          const SizedBox(height: 8),
                          Text(
                              favorites && saved.isEmpty
                                  ? 'هنوز کارتونی به دلخواه‌هات اضافه نکردی.'
                                  : 'قسمتی با این زمان پیدا نشد. زمان بیشتری انتخاب کن.',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                  color: Colors.white, fontSize: 17)),
                          if (favorites)
                            TextButton(
                                onPressed: () => setState(() {
                                      favorites = false;
                                      round = 0;
                                    }),
                                child: const Text('پیشنهاد از همهٔ کارتون‌ها',
                                    style: TextStyle(color: _mint))),
                        ] else ...[
                          DecoratedBox(
                              decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(26),
                                  gradient: const LinearGradient(colors: [
                                    Color(0xff493099),
                                    Color(0xff312663)
                                  ])),
                              child: Padding(
                                  padding: const EdgeInsets.all(16),
                                  child: Column(children: [
                                    Row(children: [
                                      const Icon(
                                          Icons.confirmation_number_rounded,
                                          color: _gold),
                                      const SizedBox(width: 10),
                                      Expanded(
                                          child: Text(
                                              toFaDigits('${list.length} قسمت'),
                                              style: const TextStyle(
                                                  color: Colors.white,
                                                  fontWeight:
                                                      FontWeight.bold))),
                                      Text(_clock(total),
                                          textDirection: TextDirection.ltr,
                                          style: const TextStyle(
                                              fontWeight: FontWeight.w900,
                                              fontSize: 24,
                                              color: _gold)),
                                    ]),
                                    const SizedBox(height: 10),
                                    ClipRRect(
                                        borderRadius: BorderRadius.circular(9),
                                        child: LinearProgressIndicator(
                                            value: total / (minutes * 60),
                                            color: _mint,
                                            backgroundColor: Colors.white24,
                                            minHeight: 7)),
                                    const SizedBox(height: 12),
                                    const Text(
                                        'زمان تقریبی ویدیوهاست. برای پخش، روی هر قسمت بزن.',
                                        style: TextStyle(color: Colors.white)),
                                  ]))),
                          for (final item in list)
                            Padding(
                                padding: const EdgeInsets.only(top: 12),
                                child: Material(
                                    color: const Color(0xff292252),
                                    borderRadius: BorderRadius.circular(20),
                                    clipBehavior: Clip.antiAlias,
                                    child: InkWell(
                                        onTap: () => pushAppPageFade<void>(
                                            context,
                                            PlayerPage(
                                                cartoon: item.show,
                                                episode: item.episode)),
                                        child: Padding(
                                            padding: const EdgeInsets.all(12),
                                            child: Row(children: [
                                              SizedBox.square(
                                                  dimension: 64,
                                                  child: CartoonArtwork(
                                                      cartoon: item.show,
                                                      borderRadius: 14,
                                                      showPlayAffordance:
                                                          false)),
                                              const SizedBox(width: 12),
                                              Expanded(
                                                  child: Column(
                                                      crossAxisAlignment:
                                                          CrossAxisAlignment
                                                              .start,
                                                      children: [
                                                    Text(item.episode.title,
                                                        style: const TextStyle(
                                                            fontSize: 16,
                                                            fontWeight:
                                                                FontWeight.bold,
                                                            color:
                                                                Colors.white)),
                                                    Text(item.show.title,
                                                        style: const TextStyle(
                                                            color: Color(
                                                                0xffd0cafa))),
                                                    Text(
                                                        _clock(item.episode
                                                            .durationSeconds),
                                                        textDirection:
                                                            TextDirection.ltr,
                                                        style: const TextStyle(
                                                            color: _mint)),
                                                  ])),
                                              const Icon(
                                                  Icons
                                                      .play_circle_fill_rounded,
                                                  color: _mint,
                                                  size: 34)
                                            ]))))),
                          const SizedBox(height: 18),
                          if (makeProgram(playable, minutes, round + 1,
                                      only: favorites ? saved : null,
                                      history: history)
                                  .first
                                  .episode
                                  .id !=
                              list.first.episode.id)
                            FilledButton.icon(
                                style: FilledButton.styleFrom(
                                    backgroundColor: _mint,
                                    foregroundColor: _ink,
                                    minimumSize: const Size(0, 52)),
                                onPressed: () => setState(() => round++),
                                icon: const Icon(Icons.shuffle_rounded),
                                label: const Text('یه پیشنهاد دیگه')),
                        ],
                      ]);
                })));
  }
}
