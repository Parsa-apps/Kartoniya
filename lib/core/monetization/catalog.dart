import '../../data/models/cartoon_model.dart';
import '../../data/models/content_source.dart';

enum PlusProductKind { offlinePack }


class PlusProduct {
  const PlusProduct(this.id, this.title, this.description, this.kind);
  final String id;
  final String title;
  final String description;
  final PlusProductKind kind;
  static const lifetime = PlusProduct(
      'kartoniya_plus_lifetime',
      'نسخهٔ کامل کارتونیا',
      'یک‌بار برای همیشه؛ دسترسی دائمی به هر ۱۰۳ کارتون، بدون تمدید یا هزینهٔ دوره‌ای.',
      PlusProductKind.offlinePack);
  static const all = [lifetime];
  static PlusProduct? lookup(String id) => id == lifetime.id ? lifetime : null;
}

/// QA is a separate build condition; store packages can NEVER bypass title access.
const storeRelease = bool.fromEnvironment('KARTONIYA_STORE_RELEASE');
const paidStoreBuild = bool.fromEnvironment('KARTONIYA_ENABLE_MONETIZATION');
const previewUnlockAllowed = !storeRelease && !paidStoreBuild;
const qaReviewEnabled = !storeRelease &&
    bool.fromEnvironment('KARTONIYA_QA_REVIEW', defaultValue: true);
const basicCartoonIds = <String>{
  'felak',
  'alefba',
  'paw_patrol',
  'super_why',
  'minions',
  'pending_001',
  'pending_002',
  'pending_003',
  'pending_004',
  'pending_005',
  'pending_006',
  'pending_007',
  'pending_008',
  'pending_009',
  'pending_010',
  'pending_011',
  'pending_012',
  'pending_013',
  'pending_014',
  'pending_015',
  'pending_016',
};

/// کارتون‌های نسخهٔ عمومی از مخزن `releaseFree` صریح دارند؛ ۲۱ عنوان رایگان
/// (حدود ۲۰٪) و ۸۲ عنوان دیگر (حدود ۸۰٪) در «نسخهٔ کامل کارتونیا» هستند.
bool isFreeCartoon(CartoonModel cartoon) =>
    cartoon.releaseFree ?? basicCartoonIds.contains(cartoon.id);

bool _isPlayableAparatEpisode(EpisodeModel e) =>
    e.isActive && e.aparatVideoHash != null;

bool titleEligible(CartoonModel cartoon, {bool release = storeRelease}) =>
    cartoon.isActive &&
    (cartoon.source == ContentSource.aparat
        ? cartoon.episodes.any(_isPlayableAparatEpisode)
        : (release
            ? cartoon.releaseFree != null &&
                cartoon.verification.isReviewed &&
                cartoon.activeEpisodes
                    .any((e) => e.approvedDirectUri != null)
            : cartoon.verification.isPlayable));

List<EpisodeModel> eligibleEpisodes(CartoonModel cartoon,
    {bool release = storeRelease}) {
  if (!cartoon.isActive) return const [];
  if (cartoon.source == ContentSource.aparat) {
    return cartoon.episodes
        .where(_isPlayableAparatEpisode)
        .toList(growable: false);
  }
  if (!titleEligible(cartoon, release: release)) return const [];
  return cartoon.episodes
      .where((e) =>
          e.isActive &&
          (release
              ? e.approvedDirectUri != null
              : e.verification.isPlayable && e.playableMediaKey != null))
      .toList(growable: false);
}
