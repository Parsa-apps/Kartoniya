import '../data/models/cartoon_model.dart';
import '../core/monetization/catalog.dart';

typedef Pick = ({CartoonModel show, EpisodeModel episode});

int runningTime(List<Pick> items) =>
    items.fold<int>(0, (total, p) => total + p.episode.durationSeconds);

/// Keep at most three different shows. Each round tries a different first
/// episode, then fits the longest pair that will fit beside it.
List<Pick> makeProgram(List<CartoonModel> shows, int minutes, int round,
    {Set<String>? only, Map<String, double> history = const {}}) {
  final limit = minutes * 60;
  final seen = <String>{};
  final choices = <Pick>[];
  for (final show in shows) {
    if (!titleEligible(show) ||
        !show.verification.isReviewed ||
        (only != null && !only.contains(show.id))) continue;
    for (final e in eligibleEpisodes(show)) {
      if (e.verification.isReviewed &&
          e.durationSeconds > 0 &&
          e.durationSeconds <= limit &&
          e.playableMediaKey != null &&
          seen.add(e.playableMediaKey!)) {
        choices.add((show: show, episode: e));
      }
    }
  }
  if (choices.isEmpty) return [];
  int watched(Pick p) => (history[p.episode.id] ?? 0) >= .995 ? 1 : 0;
  choices.sort((a, b) {
    final order = watched(a).compareTo(watched(b));
    if (order != 0) return order;
    final byTime =
        b.episode.durationSeconds.compareTo(a.episode.durationSeconds);
    return byTime != 0 ? byTime : a.episode.id.compareTo(b.episode.id);
  });
  final first = choices[round % choices.length];
  var best = [first];
  int score(List<Pick> list) =>
      runningTime(list) - limit * list.fold<int>(0, (s, p) => s + watched(p));
  void consider(List<Pick> candidate) {
    if (runningTime(candidate) <= limit && score(candidate) > score(best)) {
      best = candidate;
    }
  }

  for (var i = 0; i < choices.length; i++) {
    final second = choices[i];
    if (second.show.id == first.show.id ||
        runningTime([first, second]) > limit) {
      continue;
    }
    consider([first, second]);
    for (final third in choices.skip(i + 1)) {
      if (third.show.id != first.show.id && third.show.id != second.show.id) {
        consider([first, second, third]);
      }
    }
  }
  return best;
}
