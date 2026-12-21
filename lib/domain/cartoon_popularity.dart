import '../data/models/cartoon_model.dart';
import '../data/repositories/aparat_popularity.dart';

const pinnedCartoons = ['paw_patrol', 'super_why', 'minions'];

/// Sum the public view counts of unique active episodes; unknowns are not ratings.
int? publicViews(CartoonModel cartoon) {
  final hashes = cartoon.activeEpisodes
      .map((e) => e.aparatVideoHash)
      .whereType<String>()
      .toSet();
  final views =
      hashes.map((h) => aparatViewCounts[h]).whereType<int>().toList();
  return views.isEmpty ? null : views.reduce((a, b) => a + b);
}

int comparePopularity(CartoonModel a, CartoonModel b) {
  final ai = pinnedCartoons.indexOf(a.id), bi = pinnedCartoons.indexOf(b.id);
  if (ai != bi) {
    if (ai < 0 && bi >= 0) return 1;
    if (bi < 0 && ai >= 0) return -1;
    if (ai >= 0 && bi >= 0) return ai.compareTo(bi);
  }
  final comparison = (publicViews(b) ?? -1).compareTo(publicViews(a) ?? -1);
  return comparison != 0 ? comparison : a.id.compareTo(b.id);
}

List<CartoonModel> rankedCartoons(Iterable<CartoonModel> cartoons) =>
    [...cartoons]..sort(comparePopularity);
