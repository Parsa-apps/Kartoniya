import '../../data/models/game_model.dart';

enum PlusProductKind { offlinePack }

enum OfflinePack { lifetime }

class PlusProduct {
  const PlusProduct(this.id, this.title, this.description, this.kind,
      {this.pack});
  final String id;
  final String title;
  final String description;
  final PlusProductKind kind;
  final OfflinePack? pack;
  static const lifetime = PlusProduct(
      'kartoniya_plus_lifetime',
      'خرید دائمی کارتونیا پلاس',
      'یک‌بار پرداخت برای باز شدن تمام ۷۵ بازی اختصاصی فعلی؛ بدون تمدید یا هزینهٔ دوره‌ای.',
      PlusProductKind.offlinePack,
      pack: OfflinePack.lifetime);
  static const all = [lifetime];
  static PlusProduct? lookup(String id) => id == lifetime.id ? lifetime : null;
}

/// The basic tier has a balanced selection across all 15 original game tabs.
/// No videos or parental controls are part of this entitlement boundary.
const basicGameIds = <String>{
  'memory_classic',
  'memory_animals',
  'memory_toddler',
  'puzzle_slide_3',
  'puzzle_jigsaw_2',
  'difference_forest',
  'difference_sea',
  'hidden_room',
  'hidden_beach',
  'focus_odd_one',
  'focus_find_star',
  'shadow_animals',
  'shapes_toddler',
  'letters_alefba',
  'letters_missing',
  'numbers_count_10',
  'numbers_add_simple',
  'coloring_animals',
  'coloring_numbers',
  'riddle_what_is',
  'reaction_tap_green',
  'toddler_pop_balloon2',
  'maze_easy',
  'sorting_wild_pet',
  'guess_blur_animals',
};

OfflinePack? packForGame(GameModel game) =>
    basicGameIds.contains(game.id) ? null : OfflinePack.lifetime;
