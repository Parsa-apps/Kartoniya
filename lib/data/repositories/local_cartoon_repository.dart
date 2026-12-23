// ignore_for_file: unused_import, unused_local_variable, unused_field, prefer_final_fields, dangling_library_doc_comments, deprecated_member_use, curly_braces_in_flow_control_structures, prefer_const_constructors, prefer_const_literals_to_create_immutables, prefer_const_declarations, unnecessary_null_comparison, invalid_constant, undefined_method, missing_required_argument, undefined_named_parameter
import '../../core/monetization/catalog.dart';
import '../../domain/repositories/cartoon_repository.dart';
import '../models/cartoon_model.dart';
import '../models/content_source.dart';
import 'aparat_preview_catalog.dart';

/// کاتالوگ یکپارچهٔ کارتونیا — ۱۰۳ عنوان و ۱۱۱ قسمت از آپارات.
/// در نسخهٔ فروشگاهی و غیرفروشگاهی کاملاً یکی است و همهٔ عنوان‌ها مستقیماً
/// با پخش‌کنندهٔ آپارات قابل تماشا هستند.

/// نگاشت ثابت پوستر هر ۱۰۳ کارتون: ۱۰۲ پوستر تازه در `asset/posters/` و پوستر خواب در پوشهٔ قدیمی.
const Map<String, String> kCartoonPosterAssets = <String, String>{
  'felak': 'asset/posters/felak.webp',
  'alefba': 'asset/posters/alefba.webp',
  'math': 'asset/posters/math.webp',
  'bedtime': 'asset/images/posters/bedtime.webp',
  'kitchen': 'asset/posters/kitchen.webp',
  'rainbow': 'asset/posters/rainbow.webp',
  'lab': 'asset/posters/lab.webp',
  'melody': 'asset/posters/melody.webp',
  'paw_patrol': 'asset/posters/paw_patrol.webp',
  'super_why': 'asset/posters/super_why.webp',
  'minions': 'asset/posters/minions.webp',
  'pending_001': 'asset/posters/pending_001.webp',
  'pending_002': 'asset/posters/pending_002.webp',
  'pending_003': 'asset/posters/pending_003.webp',
  'pending_004': 'asset/posters/pending_004.webp',
  'pending_005': 'asset/posters/pending_005.webp',
  'pending_006': 'asset/posters/pending_006.webp',
  'pending_007': 'asset/posters/pending_007.webp',
  'pending_008': 'asset/posters/pending_008.webp',
  'pending_009': 'asset/posters/pending_009.webp',
  'pending_010': 'asset/posters/pending_010.webp',
  'pending_011': 'asset/posters/pending_011.webp',
  'pending_012': 'asset/posters/pending_012.webp',
  'pending_013': 'asset/posters/pending_013.webp',
  'pending_014': 'asset/posters/pending_014.webp',
  'pending_015': 'asset/posters/pending_015.webp',
  'pending_016': 'asset/posters/pending_016.webp',
  'pending_017': 'asset/posters/pending_017.webp',
  'pending_018': 'asset/posters/pending_018.webp',
  'pending_019': 'asset/posters/pending_019.webp',
  'pending_020': 'asset/posters/pending_020.webp',
  'pending_021': 'asset/posters/pending_021.webp',
  'pending_022': 'asset/posters/pending_022.webp',
  'pending_023': 'asset/posters/pending_023.webp',
  'pending_024': 'asset/posters/pending_024.webp',
  'pending_025': 'asset/posters/pending_025.webp',
  'pending_026': 'asset/posters/pending_026.webp',
  'pending_027': 'asset/posters/pending_027.webp',
  'pending_028': 'asset/posters/pending_028.webp',
  'pending_029': 'asset/posters/pending_029.webp',
  'pending_030': 'asset/posters/pending_030.webp',
  'pending_031': 'asset/posters/pending_031.webp',
  'pending_032': 'asset/posters/pending_032.webp',
  'pending_033': 'asset/posters/pending_033.webp',
  'pending_034': 'asset/posters/pending_034.webp',
  'pending_035': 'asset/posters/pending_035.webp',
  'pending_036': 'asset/posters/pending_036.webp',
  'pending_037': 'asset/posters/pending_037.webp',
  'pending_038': 'asset/posters/pending_038.webp',
  'pending_039': 'asset/posters/pending_039.webp',
  'pending_040': 'asset/posters/pending_040.webp',
  'pending_041': 'asset/posters/pending_041.webp',
  'pending_042': 'asset/posters/pending_042.webp',
  'pending_043': 'asset/posters/pending_043.webp',
  'pending_044': 'asset/posters/pending_044.webp',
  'pending_045': 'asset/posters/pending_045.webp',
  'pending_046': 'asset/posters/pending_046.webp',
  'pending_047': 'asset/posters/pending_047.webp',
  'pending_048': 'asset/posters/pending_048.webp',
  'pending_049': 'asset/posters/pending_049.webp',
  'pending_050': 'asset/posters/pending_050.webp',
  'pending_051': 'asset/posters/pending_051.webp',
  'pending_052': 'asset/posters/pending_052.webp',
  'pending_053': 'asset/posters/pending_053.webp',
  'pending_054': 'asset/posters/pending_054.webp',
  'pending_055': 'asset/posters/pending_055.webp',
  'pending_056': 'asset/posters/pending_056.webp',
  'pending_057': 'asset/posters/pending_057.webp',
  'pending_058': 'asset/posters/pending_058.webp',
  'pending_059': 'asset/posters/pending_059.webp',
  'pending_060': 'asset/posters/pending_060.webp',
  'pending_061': 'asset/posters/pending_061.webp',
  'pending_062': 'asset/posters/pending_062.webp',
  'pending_063': 'asset/posters/pending_063.webp',
  'pending_064': 'asset/posters/pending_064.webp',
  'pending_065': 'asset/posters/pending_065.webp',
  'pending_066': 'asset/posters/pending_066.webp',
  'pending_067': 'asset/posters/pending_067.webp',
  'pending_068': 'asset/posters/pending_068.webp',
  'pending_069': 'asset/posters/pending_069.webp',
  'pending_070': 'asset/posters/pending_070.webp',
  'pending_071': 'asset/posters/pending_071.webp',
  'pending_072': 'asset/posters/pending_072.webp',
  'pending_073': 'asset/posters/pending_073.webp',
  'pending_074': 'asset/posters/pending_074.webp',
  'pending_075': 'asset/posters/pending_075.webp',
  'pending_076': 'asset/posters/pending_076.webp',
  'pending_077': 'asset/posters/pending_077.webp',
  'pending_078': 'asset/posters/pending_078.webp',
  'pending_079': 'asset/posters/pending_079.webp',
  'pending_080': 'asset/posters/pending_080.webp',
  'pending_081': 'asset/posters/pending_081.webp',
  'pending_082': 'asset/posters/pending_082.webp',
  'pending_083': 'asset/posters/pending_083.webp',
  'pending_084': 'asset/posters/pending_084.webp',
  'pending_085': 'asset/posters/pending_085.webp',
  'pending_086': 'asset/posters/pending_086.webp',
  'pending_087': 'asset/posters/pending_087.webp',
  'pending_088': 'asset/posters/pending_088.webp',
  'pending_089': 'asset/posters/pending_089.webp',
  'pending_090': 'asset/posters/pending_090.webp',
  'pending_091': 'asset/posters/pending_091.webp',
  'pending_092': 'asset/posters/pending_092.webp',
};

class LocalCartoonRepository implements CartoonRepository {
  LocalCartoonRepository({bool? storeRelease});

  @override
  Future<List<CartoonModel>> fetchCartoons() async =>
      List<CartoonModel>.unmodifiable(_cartoons);

  @override
  Future<List<CategoryModel>> fetchCategories() async =>
      List<CategoryModel>.unmodifiable(_categories);

  EpisodeModel _episode(String cartoonId, int number, String hash, String title,
      int seconds, String publisher) {
    return EpisodeModel(
      id: '$cartoonId-$number',
      title: title,
      description: title,
      durationSeconds: seconds,
      videoUrl: 'https://www.aparat.com/v/$hash',
      isNew: number == 1,
      isActive: true,
      sortOrder: number,
      source: ContentSource.aparat,
      sourcePublisher: publisher,
      verification: VerificationStatus.verified,
    );
  }

  // ۸ عنوان تأییدشدهٔ فعلی (پخش آزمایش‌شده با hash واقعی)
  late final List<CartoonModel> _verified = [
    CartoonModel(
      id: 'felak',
      title: 'ماجراهای اسکار',
      description:
          'ماجراهای بامزهٔ اسکار مارمولک در دنیایی رنگارنگ؛ هر قسمت داستانی کوتاه و شیرین با دوستی و خنده دارد.',
      category: 'ماجراجویی',
      duration: 11,
      rating: 4.8,
      ageRange: '۳ تا ۷',
      artworkEmoji: '☁️',
      artworkColorValue: 0xFFF06A70,
      artworkAsset: 'asset/images/posters/oscar.webp',
      isNew: true,
      isFeatured: true,
      sortOrder: 1,
      source: ContentSource.aparat,
      verification: VerificationStatus.verified,
      tags: const ['دوستی', 'آسمان', 'ماجراجویی'],
      episodes: [
        _episode('felak', 1, 'vsb5i06', 'اسکار مارمولک', 677, 'آپارات نیوا'),
        _episode('felak', 2, 'z803g86', 'ماجراهای جدید اسکار', 425, 'فیلمنما'),
      ],
    ),
    CartoonModel(
      id: 'alefba',
      title: 'الفبای فارسی',
      description:
          'آموزش حروف فارسی با انیمیشن و ترانه‌های شاد برای کودکان کنجکاو.',
      category: 'آموزشی',
      duration: 7,
      rating: 4.9,
      ageRange: '۴ تا ۶',
      artworkEmoji: 'آ',
      artworkColorValue: 0xFF4DB9EE,
      artworkAsset: 'asset/images/posters/alphabet.webp',
      isFeatured: true,
      sortOrder: 2,
      source: ContentSource.aparat,
      verification: VerificationStatus.verified,
      tags: const ['الفبا', 'فارسی', 'یادگیری'],
      episodes: [
        _episode('alefba', 1, 'ddy5427', 'الفبای فارسی با انیمیشن موزیکال', 420,
            'کوچکستان'),
        _episode(
            'alefba', 2, 'SfomR', 'آموزش الفبا؛ الف تا ث', 249, 'سنجاقک آبی'),
      ],
    ),
    CartoonModel(
      id: 'math',
      title: 'شمارش و اعداد',
      description: 'آموزش شمارش یک تا بیست و اعداد صفر تا سی با چوب‌خط.',
      category: 'آموزشی',
      duration: 2,
      rating: 4.7,
      ageRange: '۵ تا ۸',
      artworkEmoji: '🔢',
      artworkColorValue: 0xFF53B86A,
      artworkAsset: 'asset/images/posters/counting.webp',
      isNew: true,
      sortOrder: 3,
      source: ContentSource.aparat,
      verification: VerificationStatus.verified,
      tags: const ['اعداد', 'حل مسئله', 'ریاضی'],
      episodes: [
        _episode('math', 1, 'ymji038', 'آموزش اعداد ۱ تا ۲۰', 121, 'فیکولند'),
        _episode(
            'math', 2, 'rfa2n7f', 'اعداد ۰ تا ۳۰ با چوب‌خط', 151, 'کوچولوها'),
      ],
    ),
    CartoonModel(
      id: 'bedtime',
      title: 'قصه‌های شب',
      description:
          'دو داستان تصویری آرامش‌بخش برای خواب و آرامش شب دربارهٔ قوری مهربان و نور آبی جادویی؛ مناسب برای لحظه‌های قبل از خواب.',
      category: 'سرگرمی',
      duration: 12,
      rating: 4.9,
      ageRange: '۲ تا ۶',
      artworkEmoji: '🌙',
      artworkColorValue: 0xFF9B7CEB,
      artworkAsset: 'asset/images/posters/bedtime.webp',
      isFeatured: true,
      sortOrder: 4,
      source: ContentSource.aparat,
      verification: VerificationStatus.verified,
      tags: const ['قصه', 'خواب', 'آرامش'],
      episodes: [
        _episode('bedtime', 1, 'wyz0s88', 'قصهٔ قوری', 734, 'deliha'),
        _episode('bedtime', 2, 'g0716gm', 'قصهٔ نور آبی', 897, 'deliha'),
      ],
    ),
    CartoonModel(
      id: 'kitchen',
      title: 'آشپزی کوچولو',
      description:
          'تماشای تهیه و تزئین غذای کوچک و کیک؛ انجام آشپزی فقط همراه بزرگ‌ترها.',
      category: 'هنری',
      duration: 1,
      rating: 4.6,
      ageRange: '۵ تا ۹',
      artworkEmoji: '🍓',
      artworkColorValue: 0xFFFF8A50,
      artworkAsset: 'asset/images/posters/cooking.webp',
      sortOrder: 5,
      source: ContentSource.aparat,
      verification: VerificationStatus.verified,
      tags: const ['خلاقیت', 'غذا', 'مهارت زندگی'],
      episodes: [
        _episode(
            'kitchen', 1, 'l0498kh', 'تهیهٔ کیک باب اسفنجی', 59, 'مرد عنکبوتی'),
        _episode(
            'kitchen', 2, 'ncky1g1', 'آشپزی کوچولو', 45, 'The land of gamers'),
      ],
    ),
    CartoonModel(
      id: 'rainbow',
      title: 'آشنایی با حیوانات',
      description:
          'آشنایی با حیوانات مزرعه، باغ وحش و دنیای شگفت‌انگیز آن‌ها با تصاویری رنگارنگ.',
      category: 'سرگرمی',
      duration: 4,
      rating: 4.8,
      ageRange: '۲ تا ۶',
      artworkEmoji: '🌈',
      artworkColorValue: 0xFFFFC83D,
      artworkAsset: 'asset/images/posters/animals.webp',
      isFeatured: true,
      sortOrder: 6,
      source: ContentSource.aparat,
      verification: VerificationStatus.verified,
      tags: const ['طبیعت', 'حیوانات', 'دوستی'],
      episodes: [
        _episode('rainbow', 1, 'd1391q9', 'حیوانات مزرعه و باغ وحش', 214,
            'آپارات گرام'),
        _episode(
            'rainbow', 2, 'j93q0wf', 'آشنایی با حیوانات', 1683, 'آپارات گرام'),
      ],
    ),
    CartoonModel(
      id: 'lab',
      title: 'کشف دنیای علم',
      description:
          'کشف رازهای بدن انسان و آب‌وهوا با زبانی ساده برای کودکان کنجکاو.',
      category: 'علمی',
      duration: 4,
      rating: 4.7,
      ageRange: '۶ تا ۱۰',
      artworkEmoji: '🔬',
      artworkColorValue: 0xFF53B86A,
      artworkAsset: 'asset/images/posters/science.webp',
      isNew: true,
      sortOrder: 7,
      source: ContentSource.aparat,
      verification: VerificationStatus.verified,
      tags: const ['علم', 'تجربه‌های علمی', 'کنجکاوی'],
      episodes: [
        _episode('lab', 1, 'ywrbs8s', 'گوش چطور کار می‌کند؟', 229, 'فیکولند'),
        _episode('lab', 2, 'z0666k3', 'شناخت انواع آب‌و‌هوا', 238, 'فیکولند'),
      ],
    ),
    CartoonModel(
      id: 'melody',
      title: 'ترانه‌های کودکانه',
      description: 'ترانهٔ انگلیسی حیوانات جنگل و آهنگ فارسی منظومهٔ شمسی.',
      category: 'موسیقی',
      duration: 3,
      rating: 4.6,
      ageRange: '۲ تا ۵',
      artworkEmoji: '🎵',
      artworkColorValue: 0xFFFFC83D,
      artworkAsset: 'asset/images/posters/music.webp',
      sortOrder: 8,
      source: ContentSource.aparat,
      verification: VerificationStatus.verified,
      tags: const ['موسیقی', 'ریتم', 'جنگل'],
      episodes: [
        _episode('melody', 1, 'a15fnfv', 'حیوانات جنگل (انگلیسی)', 195,
            'تفریح و سرگرمی'),
        _episode('melody', 2, 'a02g7w9', 'آهنگ منظومهٔ شمسی', 99, 'فیکولند'),
      ],
    ),
  ];

  // ۹۲ عنوان تکمیلی آپارات.
  // شناسه‌های pending_XXX برای حفظ علاقه‌مندی‌های نسخه‌های قدیمی دست نمی‌خورند.
  List<CartoonModel> _buildPreviews() {
    const themes = [
      ('سفر به کهکشان', 'تخیلی و فانتزی', '🚀', 0xFF2E9BEB),
      ('دنیای دایناسورها', 'حیوانات و طبیعت', '🦖', 0xFF53B86A),
      ('ماجراهای جنگل', 'ماجراجویی', '🌲', 0xFF8F7AED),
      ('قصه‌های شیرین', 'داستان آموزنده', '📚', 0xFFFF8A50),
      ('دوستان صمیمی', 'دوستی و همکاری', '🤝', 0xFF17BFA8),
      ('خنده و شادی', 'کمدی و خنده‌دار', '😂', 0xFFFFC53D),
      ('کوچولوی کنجکاو', 'خردسالان', '👶', 0xFF7BC4FF),
      ('جادوی رنگ‌ها', 'هنری', '🎨', 0xFFFF6BA8),
      ('جزیره گنج', 'ماجراجویی', '🏝️', 0xFFC68A1B),
      ('ربات باهوش', 'علمی', '🤖', 0xFF557FA8),
      ('پرواز با دوستان', 'دوستی و همکاری', '🕊️', 0xFF2E9BEB),
      ('قصه شب مهتاب', 'داستان آموزنده', '🌙', 0xFF9B7CEB),
      ('مسابقه بزرگ', 'کمدی و خنده‌دار', '🏁', 0xFFFF5D6C),
      ('حیوانات بامزه', 'حیوانات و طبیعت', '🐾', 0xFFFF8A50),
      ('سفینه کوچک', 'تخیلی و فانتزی', '🛸', 0xFF8F7AED),
      ('انیمیشن کوتاه شاد', 'انیمیشن کوتاه', '🎬', 0xFF53B86A),
      ('کلاسیک دوست‌داشتنی', 'کلاسیک', '🎞️', 0xFF9B765F),
      ('موسیقی شاد', 'موسیقی', '🎵', 0xFFFFC53D),
      ('آموزش الفبا ۲', 'آموزشی', '🔤', 0xFF2E9BEB),
      ('اعداد جادویی', 'آموزشی', '🔢', 0xFF17BFA8),
      ('دکتر کوچولو', 'علمی', '🩺', 0xFFFF6BA8),
      ('باغ وحش', 'حیوانات و طبیعت', '🦁', 0xFFFF8A50),
      ('دریای آبی', 'حیوانات و طبیعت', '🐠', 0xFF7BC4FF),
      ('جنگل اسرارآمیز', 'ماجراجویی', '🌳', 0xFF53B86A),
      ('خانه عروسکی', 'خردسالان', '🏠', 0xFFF5A9C8),
      ('سیرک شاد', 'کمدی و خنده‌دار', '🎪', 0xFFFFC53D),
      ('قهرمان کوچک', 'دوستی و همکاری', '🦸', 0xFFFF5D6C),
      ('ماهی کوچولو', 'حیوانات و طبیعت', '🐟', 0xFF2E9BEB),
      ('قطار دوستی', 'دوستی و همکاری', '🚂', 0xFF8F7AED),
      ('کهکشان دور', 'تخیلی و فانتزی', '🌌', 0xFF557FA8),
    ];

    assert(themes.length == aparatPreviewClips.length);
    final result = <CartoonModel>[];
    var counter = 0;
    for (var repeat = 0; repeat < 4; repeat++) {
      for (var group = 0; group < themes.length; group++) {
        final clips = aparatPreviewClips[group];
        if (repeat >= clips.length) continue;
        counter++;
        final (base, category, emoji, color) = themes[group];
        final clip = clips[repeat];
        final id = 'pending_${counter.toString().padLeft(3, '0')}';
        final formerTitle = repeat == 0 ? base : '$base ${repeat + 1}';
        result.add(CartoonModel(
          id: id,
          title: clip.title,
          description:
              'ماجراهای «${clip.title}»؛ قصه‌ای دیدنی و شاد در دستهٔ $category برای کودکان.',
          category: category,
          duration: (clip.durationSeconds + 59) ~/ 60,
          rating: 0,
          ageRange: '',
          artworkEmoji: emoji,
          artworkColorValue: color,
          isActive: true,
          isNew: false,
          isFeatured: false,
          sortOrder: 8 + counter,
          source: ContentSource.aparat,
          verification: VerificationStatus.verified,
          tags: [base, if (formerTitle != base) formerTitle],
          episodes: [
            EpisodeModel(
              id: '$id-1',
              title: clip.title,
              description: clip.title,
              durationSeconds: clip.durationSeconds,
              videoUrl: 'https://www.aparat.com/v/${clip.hash}',
              sourcePublisher: clip.publisher,
              isActive: true,
              isNew: false,
              verification: VerificationStatus.verified,
              source: ContentSource.aparat,
            ),
          ],
        ));
      }
    }
    assert(result.length == 92);
    return result;
  }

  // سه انتخاب ویژهٔ سردبیر در رأس فهرست.
  CartoonModel _ownerPick(String id, String title, String hash, int duration,
          String emoji, int color, String description) =>
      CartoonModel(
        id: id,
        title: title,
        description: description,
        category: 'سرگرمی',
        duration: (duration + 59) ~/ 60,
        rating: 0,
        ageRange: '',
        artworkEmoji: emoji,
        artworkColorValue: color,
        isActive: true,
        verification: VerificationStatus.verified,
        source: ContentSource.aparat,
        episodes: [
          EpisodeModel(
              id: '$id-1',
              title: title,
              description: title,
              durationSeconds: duration,
              videoUrl: 'https://www.aparat.com/v/$hash',
              verification: VerificationStatus.verified,
              source: ContentSource.aparat)
        ],
      );
  late final List<CartoonModel> _ownerPicks = [
    _ownerPick('paw_patrol', 'سگ‌های نگهبان', 'x2381mm', 1397, '🐶', 0xFF2878D9,
        'ماجراهای هیجان‌انگیز سگ‌های نگهبان و کمک‌های آن‌ها به همسایه‌ها.'),
    _ownerPick('super_why', 'سوپر وای', 'a910228', 293, '📖', 0xFF28A96D,
        'ماجراجویی خیالی سوپر وای و دوستانش در قصه‌ها با آشنایی با کلمات.'),
    _ownerPick('minions', 'مینیون‌ها', 'u43a8cm', 150, '💛', 0xFFFFC43D,
        'سرگرمی و خنده همراه با مینیون‌های بامزه در ماجرایی کوتاه و شاد.'),
  ];

  late final List<CartoonModel> _cartoons = [
    for (final cartoon in [
      ..._verified,
      ..._ownerPicks,
      ..._buildPreviews(),
    ])
      cartoon.copyWith(
        artworkAsset: kCartoonPosterAssets[cartoon.id],
        releaseFree: basicCartoonIds.contains(cartoon.id),
      ),
  ];

  static const List<CategoryModel> _categories = [
    CategoryModel(id: 'all', name: 'همه', emoji: '✨', colorValue: 0xFFFF8A50),
    CategoryModel(
        id: 'adventure',
        name: 'ماجراجویی',
        emoji: '🚀',
        colorValue: 0xFFF06A70),
    CategoryModel(
        id: 'education', name: 'آموزشی', emoji: '📚', colorValue: 0xFF4DB9EE),
    CategoryModel(
        id: 'comedy',
        name: 'کمدی و خنده‌دار',
        emoji: '😂',
        colorValue: 0xFFFFC53D),
    CategoryModel(
        id: 'animals',
        name: 'حیوانات و طبیعت',
        emoji: '🦁',
        colorValue: 0xFF53B86A),
    CategoryModel(
        id: 'educational',
        name: 'داستان آموزنده',
        emoji: '📚',
        colorValue: 0xFF4DB9EE),
    CategoryModel(
        id: 'friendship',
        name: 'دوستی و همکاری',
        emoji: '🤝',
        colorValue: 0xFF17BFA8),
    CategoryModel(
        id: 'fantasy',
        name: 'تخیلی و فانتزی',
        emoji: '🔮',
        colorValue: 0xFF8F7AED),
    CategoryModel(
        id: 'short',
        name: 'انیمیشن کوتاه',
        emoji: '🎬',
        colorValue: 0xFF9B765F),
    CategoryModel(
        id: 'classic', name: 'کلاسیک', emoji: '🎞️', colorValue: 0xFF9B765F),
    CategoryModel(
        id: 'toddler', name: 'خردسالان', emoji: '👶', colorValue: 0xFF7BC4FF),
    CategoryModel(
        id: 'fun', name: 'سرگرمی', emoji: '🎪', colorValue: 0xFFFF6B9D),
    CategoryModel(id: 'art', name: 'هنری', emoji: '🎨', colorValue: 0xFF9B7CEB),
    CategoryModel(
        id: 'science', name: 'علمی', emoji: '🔬', colorValue: 0xFF53B86A),
    CategoryModel(
        id: 'music', name: 'موسیقی', emoji: '🎵', colorValue: 0xFFFFC83D),
  ];
}
