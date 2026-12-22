// ignore_for_file: unused_import, unused_local_variable, unused_field, prefer_final_fields, dangling_library_doc_comments, deprecated_member_use, curly_braces_in_flow_control_structures, prefer_const_constructors, prefer_const_literals_to_create_immutables, prefer_const_declarations, unnecessary_null_comparison, invalid_constant, undefined_method, missing_required_argument, undefined_named_parameter
import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import '../../core/services/app_haptics.dart';
import '../../core/services/mascot_feedback.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/navigation/app_routes.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_motion.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/fa_digits.dart';
import '../../data/models/cartoon_model.dart';
import '../../domain/cartoon_popularity.dart';
import '../../data/providers/cartoons_provider.dart';
import '../widgets/animated_progress.dart';
import '../widgets/aurora_background.dart';
import '../widgets/cartoon_artwork.dart';
import '../widgets/cartoon_card.dart';
import '../widgets/cartoon_nav_icon.dart';
import '../widgets/child_avatar.dart';
import '../widgets/category_tile.dart';
import '../widgets/featured_carousel.dart';
import '../widgets/kartoniya_logo.dart';
import '../widgets/kartoniya_guide.dart';
import '../widgets/kartoniya_mascot.dart';
import '../widgets/kartoniya_nav_bar.dart';
import '../widgets/kartoniya_story_banner.dart';
import '../widgets/section_header.dart';
import '../widgets/shimmer_loader.dart';
import '../widgets/state_views.dart';
import 'categories_page.dart';
import 'cinema_page.dart';
import 'cartoon_detail_page.dart';
import 'favorites_page.dart';
import 'player_page.dart';
import 'profile_page.dart';
import 'popular_page.dart';
import 'search_page.dart';

/// پوستهٔ اصلی برنامه. IndexedStack وضعیت هر برگه (به‌ویژه جست‌وجو) را هنگام
/// جابه‌جایی در نوار پایین حفظ می‌کند؛ نوار پیمایش اختصاصی کارتونیا است.
class HomePage extends ConsumerStatefulWidget {
  const HomePage({super.key});

  @override
  ConsumerState<HomePage> createState() => _HomePageState();
}

class _HomePageState extends ConsumerState<HomePage> {
  // همیشه از برگهٔ خانه شروع می‌کنیم؛ `kartoniyaShellTab` فقط درخواست تغییر
  // برگه از بیرون (راهنمای پیشی کوچولو) برای نمونهٔ در حال نمایش است، نه وضعیت ذخیره.
  var _selectedIndex = 0;

  @override
  void initState() {
    super.initState();
    kartoniyaShellTab.addListener(_onExternalTabChange);
  }

  void _onExternalTabChange() {
    if (!mounted || _selectedIndex == kartoniyaShellTab.value) return;
    setState(() => _selectedIndex = kartoniyaShellTab.value);
  }

  @override
  void dispose() {
    kartoniyaShellTab.removeListener(_onExternalTabChange);
    super.dispose();
  }


  final List<_BubbleSpec> _bubbles = <_BubbleSpec>[];
  int _bubbleSeq = 0;

  void _onHomePopInvoked(bool didPop) {
    if (didPop || !mounted) return;
    final route = ModalRoute.of(context);
    if (route != null && !route.isCurrent) return;
    if (_selectedIndex != 0) {
      _selectTab(0);
      return;
    }
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('می‌خواهی کارتونیا را ببندی؟'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset(
              'asset/images/panda_wave_0.webp',
              width: 116,
              height: 130,
              fit: BoxFit.contain,
            ),
            const SizedBox(height: 10),
            const Text(
              'پیشی کوچولو دیدنت عالی بود! می‌خواهی بمانی و بازی و تماشا کنی یا فعلاً خداحافظی کنیم؟',
              textAlign: TextAlign.center,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('می‌مانم'),
          ),
          FilledButton(
            onPressed: () => SystemNavigator.pop(),
            child: const Text('خروج'),
          ),
        ],
      ),
    );
  }

  void _onHomePointerDown(PointerDownEvent event) {
    if (!mounted || _bubbles.length >= 5) return;
    final size = MediaQuery.sizeOf(context);
    final maxX = (size.width - 76).clamp(0.0, size.width).toDouble();
    final maxY = (size.height - 160).clamp(8.0, size.height).toDouble();
    final dx = (event.localPosition.dx + 18).clamp(8.0, maxX).toDouble();
    final dy = (event.localPosition.dy - 86).clamp(8.0, maxY).toDouble();
    final id = ++_bubbleSeq;
    setState(() {
      _bubbles.add(_BubbleSpec(id: id, dx: dx, dy: dy));
    });
  }

  void _removeBubble(int id) {
    if (!mounted) return;
    if (_bubbles.any((b) => b.id == id)) {
      setState(() {
        _bubbles.removeWhere((b) => b.id == id);
      });
    }
  }

  void _selectTab(int index) {
    if (_selectedIndex == index) return;
    setState(() => _selectedIndex = index);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvoked: _onHomePopInvoked,
      child: Scaffold(
      extendBody: true,
      backgroundColor: Colors.transparent,
      body: Stack(
        children: [
          Listener(
            onPointerDown: _onHomePointerDown,
            child: AuroraBackground(
        child: SafeArea(
          bottom: false,
          child: IndexedStack(
            index: _selectedIndex,
            children: [
              _DiscoverTab(
                onOpenCategories: () => _selectTab(2),
                onOpenProfile: () =>
                    pushAppPage<void>(context, const ProfilePage()),
                onOpenFavorites: () => _selectTab(3),
                onOpenSearch: () => openCartoonSearch(context),
                onOpenPopular: () => _selectTab(1),
              ),
              const PopularPage(),
              const CategoriesPage(),
              FavoritesPage(onBrowse: () => _selectTab(0)),
              const ProfilePage(embedded: true),
            ],
          ),
        ),
      ),
          ),
          Positioned.fill(
            child: Stack(
              children: [
                for (final b in _bubbles)
                  Positioned(
                    key: ValueKey<int>(b.id),
                    left: b.dx,
                    top: b.dy,
                    child: _PoppableBubble(
                      onDone: () => _removeBubble(b.id),
                    ),
                  ),
              ],
            ),
          ),
        ],
        ),
      bottomNavigationBar: KartoniyaNavBar(
        selectedIndex: _selectedIndex,
        onSelected: _selectTab,
        items: const [
          KartoniyaNavItem(
            icon: Icons.home_outlined,
            activeIcon: Icons.home_rounded,
            label: 'خانه',
            kind: CartoonNavKind.home,
          ),
          KartoniyaNavItem(
            icon: Icons.local_fire_department_outlined,
            activeIcon: Icons.local_fire_department_rounded,
            label: 'محبوب‌ها',
            kind: CartoonNavKind.popular,
          ),
          KartoniyaNavItem(
            icon: Icons.grid_view_outlined,
            activeIcon: Icons.grid_view_rounded,
            label: 'دسته‌ها',
            kind: CartoonNavKind.categories,
          ),
          KartoniyaNavItem(
            icon: Icons.favorite_border_rounded,
            activeIcon: Icons.favorite_rounded,
            label: 'دلخواه',
            kind: CartoonNavKind.favorite,
          ),
          KartoniyaNavItem(
            icon: Icons.person_outline_rounded,
            activeIcon: Icons.person_rounded,
            label: 'پروفایل',
          ),
        ],
      ),
    ),
    );
  }
}

class _DiscoverTab extends ConsumerStatefulWidget {
  const _DiscoverTab({
    required this.onOpenCategories,
    required this.onOpenProfile,
    required this.onOpenFavorites,
    required this.onOpenSearch,
    required this.onOpenPopular,
  });

  final VoidCallback onOpenCategories;
  final VoidCallback onOpenProfile;
  final VoidCallback onOpenFavorites;
  final VoidCallback onOpenSearch;
  final VoidCallback onOpenPopular;

  @override
  ConsumerState<_DiscoverTab> createState() => _DiscoverTabState();
}

class _DiscoverTabState extends ConsumerState<_DiscoverTab> {
  void _searchFor(String query) {
    ref.read(searchQueryProvider.notifier).state = query;
    widget.onOpenSearch();
  }

  void _openDetail(CartoonModel cartoon) {
    pushAppPage<void>(context, CartoonDetailPage(cartoon: cartoon));
  }

  void _play(CartoonModel cartoon) {
    pushAppPageFade<void>(
      context,
      PlayerPage(cartoon: cartoon, episode: cartoon.firstEpisode),
    );
  }

  Future<void> _openGuide() async {
    final destination = await showKartoniyaGuide(context);
    if (!mounted || destination == null) return;
    switch (destination) {
      case GuideDestination.popular:
        widget.onOpenPopular();
      case GuideDestination.categories:
        ref.read(selectedCategoryProvider.notifier).state = null;
        widget.onOpenCategories();
      case GuideDestination.search:
        widget.onOpenSearch();
      case GuideDestination.favorites:
        widget.onOpenFavorites();
      case GuideDestination.cinema:
        pushAppPage<void>(context, const CinemaPage());
      case GuideDestination.parents:
        widget.onOpenProfile();
    }
  }

  int _luckyIndex = 0;

  void _openLuckyBox() {
    final list = ref.read(cartoonsProvider).valueOrNull ?? const <CartoonModel>[];
    if (list.isEmpty) return;
    final pick = list[_luckyIndex % list.length];
    _luckyIndex++;
    AppHaptics.light();
    _openDetail(pick);
  }

  Future<void> _refresh() async {
    ref.invalidate(cartoonsProvider);
    ref.invalidate(categoriesProvider);
    // خطای شبکه/منبع نباید RefreshIndicator را با exception رها کند؛
    // همان خطا در ویجت‌ها با ErrorStateView نمایش داده می‌شود.
    try {
      await ref.read(cartoonsProvider.future);
    } catch (_) {
      // intentionally ignored
    }
  }

  @override
  Widget build(BuildContext context) {
    final cartoons = ref.watch(cartoonsProvider);
    final categories = ref.watch(categoriesProvider);
    final newOnes = ref.watch(newCartoonsProvider);
    final continueWatching = ref.watch(continueWatchingProvider);
    final recentAparat = ref.watch(recentAparatEntriesProvider);
    final favorites = ref.watch(favoritesProvider);
    final childProfile = ref.watch(childProfileProvider);

    final catalogue = cartoons.valueOrNull ?? const <CartoonModel>[];
    final ranked = rankedCartoons(catalogue);
    final pinned = <CartoonModel>[
      for (final id in pinnedCartoons)
        ...ranked.where((cartoon) => cartoon.id == id),
    ];
    // Never lose the preview entry point on an incomplete local/test catalog.
    final picks = pinned.isNotEmpty
        ? pinned
        : ranked
            .where((c) =>
                c.isActive &&
                c.verification.isPlayable &&
                c.activeEpisodes.isNotEmpty)
            .take(3)
            .toList(growable: false);
    final playableCount = catalogue
        .where((c) =>
            c.isActive &&
            c.verification.isPlayable &&
            c.activeEpisodes.isNotEmpty)
        .length;
    final categoryCounts = <String, int>{
      for (final category in categories.valueOrNull ?? const <CategoryModel>[])
        category.name: category.id == 'all'
            ? catalogue.length
            : catalogue
                .where((cartoon) => cartoon.category == category.name)
                .length,
    };

    return RefreshIndicator(
      color: AppColors.sky,
      backgroundColor: context.surfaceColor,
      onRefresh: _refresh,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        slivers: [
          // ——— سربرگ برند + خوشامد کودک ———
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                AppTheme.pageMargin,
                12,
                AppTheme.pageMargin,
                2,
              ),
              child: _HomeHeader(
                childName: childProfile.hasName ? childProfile.name : null,
                avatarIndex: childProfile.avatarIndex,
                avatarColor: Color(childProfile.avatar.colorValue),
                onProfileTap: widget.onOpenProfile,
              ),
            ),
          ),
          // ——— دسترسی سریع به جست‌وجو ———
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                AppTheme.pageMargin,
                10,
                AppTheme.pageMargin,
                2,
              ),
              child: _SearchPrompt(key: const ValueKey<String>('home_search_prompt'), onTap: widget.onOpenSearch),
            ),
          ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppTheme.pageMargin, 2, AppTheme.pageMargin, 8,
                ),
                child: OutlinedButton.icon(
                  onPressed: _openLuckyBox,
                  icon: const Icon(Icons.card_giftcard_rounded),
                  label: const Text(
                    'جعبهٔ شانسی',
                    overflow: TextOverflow.ellipsis,
                  ),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 48),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(
                        AppTheme.radiusMedium,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                AppTheme.pageMargin,
                12,
                AppTheme.pageMargin,
                0,
              ),
              child: KartoniyaGuideCard(onTap: _openGuide),
            ),
          ),
          // ——— منتخب این هفته ———
          const SliverToBoxAdapter(
            child: SectionHeader(
              title: 'سه انتخاب ویژه',
              subtitle: 'برای شروع، با کارتونیا آشنا شو',
              icon: Icons.auto_awesome_rounded,
              accent: AppColors.coral,
            ),
          ),
          SliverToBoxAdapter(
            child: StaggeredReveal(
              index: 0,
              offsetY: 14,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 2),
                child: cartoons.when(
                  data: (_) => picks.isEmpty
                      ? const SizedBox.shrink()
                      : FeaturedCarousel(
                          cartoons: picks,
                          onOpen: _openDetail,
                          onPlay: _play,
                          isFavorite: (cartoon) =>
                              favorites.contains(cartoon.id),
                          onToggleFavorite: (cartoon) => ref
                              .read(favoritesProvider.notifier)
                              .toggle(cartoon.id),
                        ),
                  loading: () => const Padding(
                    padding: EdgeInsets.symmetric(vertical: 4),
                    child: ShimmerHeroBanner(height: 232),
                  ),
                  error: (_, __) => ErrorStateView(
                    title: 'بنر منتخب باز نشد',
                    message: 'اتصال یا فهرست محتوا را بررسی کنید.',
                    onRetry: () => ref.invalidate(cartoonsProvider),
                    compact: true,
                  ),
                ),
              ),
            ),
          ),
          if (catalogue.isNotEmpty)
            const SliverToBoxAdapter(child: CinemaTicket()),
          // ——— دسته‌بندی‌ها ———
          SliverToBoxAdapter(
            child: SectionHeader(
              title: 'دسته‌ها',
              subtitle: 'با یک لمس، دنیای دلخواهت را پیدا کن',
              icon: Icons.grid_view_rounded,
              accent: AppColors.violet,
              actionLabel: 'همه',
              onAction: widget.onOpenCategories,
            ),
          ),
          SliverToBoxAdapter(
            child: StaggeredReveal(
              index: 1,
              offsetY: 12,
              child: categories.when(
                data: (items) => CategoryPillRow(
                  categories: items,
                  selectedName: null,
                  includeAll: true,
                  counts: categoryCounts,
                  onSelected: (category) {
                    ref.read(selectedCategoryProvider.notifier).state =
                        category?.name;
                    widget.onOpenCategories();
                  },
                ),
                loading: () => const _ChipsLoading(),
                error: (_, __) => const SizedBox.shrink(),
              ),
            ),
          ),
          // ——— ادامهٔ تماشا ———
          SliverToBoxAdapter(
            child: continueWatching.when(
              data: (entries) {
                if (entries.isEmpty) return const SizedBox.shrink();
                return Column(
                  children: [
                    const SectionHeader(
                      title: 'ادامهٔ تماشا',
                      subtitle: 'از همان‌جا که رها کردی ادامه بده',
                      icon: Icons.play_circle_fill_rounded,
                      accent: AppColors.teal,
                    ),
                    StaggeredReveal(
                      index: 2,
                      offsetY: 12,
                      child: SizedBox(
                        height: 116,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          physics: const BouncingScrollPhysics(),
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppTheme.pageMargin,
                          ),
                          itemCount: entries.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(width: 10),
                          itemBuilder: (context, index) => _ContinueCard(
                            entry: entries[index],
                            onPlay: () => pushAppPageFade<void>(
                              context,
                              PlayerPage(
                                cartoon: entries[index].cartoon,
                                episode: entries[index].episode,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
              loading: () => const SizedBox.shrink(),
              error: (_, __) => const SizedBox.shrink(),
            ),
          ),
          SliverToBoxAdapter(
            child: recentAparat.maybeWhen(
              data: (entries) => entries.isEmpty
                  ? const SizedBox.shrink()
                  : Column(
                      children: [
                        const SectionHeader(
                          title: 'اخیراً بازشده',
                          subtitle: 'قسمت‌های آپارات را دوباره باز کن',
                          icon: Icons.history_rounded,
                          accent: AppColors.teal,
                        ),
                        SizedBox(
                          height: 112,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            padding: const EdgeInsets.symmetric(
                                horizontal: AppTheme.pageMargin),
                            itemCount: entries.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(width: 10),
                            itemBuilder: (context, index) {
                              final item = entries[index];
                              return _RecentEpisodeCard(
                                entry: item,
                                onPlay: () => pushAppPageFade<void>(
                                  context,
                                  PlayerPage(
                                      cartoon: item.cartoon,
                                      episode: item.episode),
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                    ),
              orElse: () => const SizedBox.shrink(),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
              child: _PopularShortcut(onTap: widget.onOpenPopular),
            ),
          ),
          // ——— تازه‌ها ———
          SliverToBoxAdapter(
            child: StaggeredReveal(
              index: 3,
              offsetY: 12,
              child: newOnes.maybeWhen(
                data: (items) => items.isEmpty
                    ? const SizedBox.shrink()
                    : _RailSection(
                        title: 'تازه‌ها',
                        subtitle: 'قصه‌های تازه‌رسیده',
                        icon: Icons.auto_awesome_rounded,
                        accent: AppColors.gold,
                        cartoons: items,
                        onTap: _openDetail,
                      ),
                orElse: () => const _RailLoading(title: 'تازه‌ها'),
              ),
            ),
          ),
          // ——— دعوت برندی پیشی کوچولو ———
          SliverToBoxAdapter(
            child: StaggeredReveal(
              index: 4,
              offsetY: 14,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppTheme.pageMargin,
                  18,
                  AppTheme.pageMargin,
                  2,
                ),
                child: KartoniyaStoryBanner(
                  // صحنهٔ رنگیِ بدون شخصیت؛ خود پیشی کوچولوِ زنده سمت راست
                  // می‌نشیند تا شخصیت دوتایی نشود.
                  scene: KartoniyaScene.fandaqNight,
                  height: 172,
                  showMascot: true,
                  mood: MascotMood.cheering,
                  greet: true,
                  eyebrow: 'همراه پیشی کوچولو',
                  title: childProfile.hasName
                      ? '${childProfile.name}، امروز کجا بریم؟'
                      : 'امروز کجا بریم؟',
                  subtitle: 'یک قصهٔ تازه همیشه منتظر توست.',
                  actionLabel: 'دیدن دسته‌ها',
                  onAction: widget.onOpenCategories,
                  semanticLabel: 'پیشی کوچولو در جزیرهٔ ابری کارتونیا',
                ),
              ),
            ),
          ),
          // ——— کارتون‌های محبوب ———
          SliverToBoxAdapter(
            child: StaggeredReveal(
              index: 5,
              offsetY: 12,
              child: cartoons.maybeWhen(
                data: (_) => ranked.isEmpty
                    ? const SizedBox.shrink()
                    : _RailSection(
                        title: 'محبوب‌ترین‌ها',
                        subtitle: 'انتخاب‌های ویژه و بازدید عمومی ثبت‌شده',
                        icon: Icons.local_fire_department_rounded,
                        accent: AppColors.coral,
                        cartoons: ranked,
                        onTap: _openDetail,
                        showRank: true,
                        onSeeAll: widget.onOpenPopular,
                      ),
                orElse: () => const _RailLoading(title: 'محبوب‌ترین‌ها'),
              ),
            ),
          ),
          // ——— پیشنهاد آرام شب ———
          SliverToBoxAdapter(
            child: StaggeredReveal(
              index: 6,
              offsetY: 14,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppTheme.pageMargin,
                  18,
                  AppTheme.pageMargin,
                  2,
                ),
                child: KartoniyaStoryBanner(
                  scene: KartoniyaScene.cloudworld,
                  height: 158,
                  showMascot: true,
                  mood: MascotMood.sleepy,
                  eyebrow: 'وقت خواب',
                  title: 'قصه‌های آرام شب',
                  subtitle: 'پیشی کوچولو قصه‌های خیلی آرام را پیشنهاد می‌دهد.',
                  actionLabel: 'قصه‌های شب',
                  onAction: () => _searchFor('خواب'),
                  semanticLabel: 'پیشی کوچولو خوابیده روی ابرها',
                ),
              ),
            ),
          ),
          // ——— همهٔ کارتون‌ها ———
          SliverToBoxAdapter(
            child: SectionHeader(
              title: 'همهٔ کارتون‌ها',
              subtitle: catalogue.isEmpty
                  ? null
                  : '${toFaDigits('$playableCount')} کارتون آمادهٔ تماشا',
              icon: Icons.movie_filter_rounded,
              accent: AppColors.sky,
            ),
          ),
          cartoons.when(
            data: (items) => items.isEmpty
                ? SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 12, bottom: 40),
                      child: EmptyStateView(
                        title: 'هنوز کارتونی آماده نیست',
                        message: 'کاتالوگ خالی است؛ با «تلاش دوباره» بررسی کن '
                            'یا کمی بعد برگرد.',
                        accent: AppColors.sky,
                        action: OutlinedButton.icon(
                          onPressed: () {
                            ref.invalidate(cartoonsProvider);
                            ref.invalidate(categoriesProvider);
                          },
                          icon: const Icon(Icons.refresh_rounded),
                          label: const Text('تلاش دوباره'),
                        ),
                      ),
                    ),
                  )
                : _CartoonGridSliver(
                    cartoons: ranked,
                    onTap: _openDetail,
                  ),
            loading: () => const _CartoonGridLoadingSliver(),
            error: (_, __) => SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.only(top: 12, bottom: 40),
                child: ErrorStateView(
                  title: 'کاتالوگ باز نشد',
                  message: 'اتصال اینترنت را بررسی کن و دوباره تلاش کن.',
                  onRetry: () {
                    ref.invalidate(cartoonsProvider);
                    ref.invalidate(featuredCartoonsProvider);
                    ref.invalidate(categoriesProvider);
                  },
                ),
              ),
            ),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 118)),
        ],
      ),
    );
  }
}

class _PopularShortcut extends StatelessWidget {
  const _PopularShortcut({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fill = Color.alphaBlend(
        AppColors.coral.withOpacity(.12), context.surfaceColor);
    return Material(
      color: fill,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(26),
        side: BorderSide(color: AppColors.coral.withOpacity(.24)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(children: [
            const CartoonNavIcon(kind: CartoonNavKind.popular, size: 70),
            const SizedBox(width: 10),
            Expanded(
                child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('بریم سراغ محبوب‌ها!',
                    style: context.appText.titleLarge
                        ?.copyWith(fontWeight: FontWeight.w900)),
                Text('فهرست رتبه‌بندی همهٔ کارتون‌ها',
                    style: context.appText.bodySmall?.copyWith(
                        color: AppColors.readableOn(
                            fill, context.secondaryTextColor))),
              ],
            )),
            Icon(Icons.chevron_left_rounded,
                color: AppColors.readableOn(fill, AppColors.coralDeep)),
          ]),
        ),
      ),
    );
  }
}

/// سربرگ خانه: نشان برند، خوشامد زمان‌محور و آواتار کودک.
class _HomeHeader extends StatelessWidget {
  const _HomeHeader({
    required this.childName,
    required this.avatarIndex,
    required this.avatarColor,
    required this.onProfileTap,
  });

  final String? childName;
  final int avatarIndex;
  final Color avatarColor;
  final VoidCallback onProfileTap;

  static String _timeGreeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'صبح بخیر';
    if (hour < 17) return 'بعدازظهر بخیر';
    if (hour < 21) return 'عصر بخیر';
    return 'شب بخیر';
  }

  @override
  Widget build(BuildContext context) {
    final name = childName;
    final greeting = name == null || name.isEmpty
        ? '${_timeGreeting()}!'
        : '${_timeGreeting()}، $name!';
    return Row(
      children: [
        const KartoniyaLogoMark(size: 42),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                greeting,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontSize: 19,
                    ),
              ),
              Text(
                'امروز چه کارتونی ببینیم؟',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: context.secondaryTextColor,
                    ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Semantics(
          button: true,
          label: 'پروفایل کودک و تنظیمات',
          onTap: onProfileTap,
          excludeSemantics: true,
          child: PressableScale(
            onTap: onProfileTap,
            pressedScale: .92,
            child: Container(
              width: 48,
              height: 48,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                  colors: [
                    Color.lerp(avatarColor, Colors.white, .55)!,
                    avatarColor,
                  ],
                ),
                border: Border.all(
                  color: Colors.white.withOpacity(.9),
                  width: 2,
                ),
                boxShadow: AppTheme.glow(avatarColor, opacity: .3, lift: 5),
              ),
              child: ChildAvatar(index: avatarIndex, size: 44),
            ),
          ),
        ),
      ],
    );
  }
}

/// نوار جست‌وجوی فشرده در خانه؛ با لمس به برگهٔ جست‌وجو می‌رود.
class _SearchPrompt extends StatelessWidget {
  const _SearchPrompt({required this.onTap, super.key});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'جست‌وجوی کارتون',
      excludeSemantics: true,
      child: PressableScale(
        onTap: onTap,
        pressedScale: .985,
        child: Container(
          constraints: const BoxConstraints(minHeight: 52),
          padding: const EdgeInsetsDirectional.only(
            start: 9,
            end: 16,
            top: 8,
            bottom: 8,
          ),
          decoration: BoxDecoration(
            color: context.surfaceColor,
            borderRadius: BorderRadius.circular(AppTheme.radiusLarge - 4),
            border: Border.all(color: context.softBorderColor),
            boxShadow: AppTheme.softShadow(context),
          ),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  gradient: AppColors.primaryGradient,
                  borderRadius: BorderRadius.circular(12),
                  boxShadow:
                      AppTheme.glow(AppColors.sky, opacity: .28, lift: 4),
                ),
                child: const Icon(
                  Icons.search_rounded,
                  color: Colors.white,
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'دنبال چه کارتونی می‌گردی؟',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: context.secondaryTextColor,
                      ),
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 11,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: AppColors.sky.withOpacity(.12),
                  borderRadius: BorderRadius.circular(AppTheme.radiusCircular),
                ),
                child: Text(
                  'جست‌وجو',
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: AppColors.skyDeep,
                        fontWeight: FontWeight.w800,
                        fontSize: 11.5,
                      ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ContinueCard extends StatelessWidget {
  const _ContinueCard({required this.entry, required this.onPlay});

  final ContinueWatchingEntry entry;
  final VoidCallback onPlay;

  @override
  Widget build(BuildContext context) {
    final percent = (entry.progress * 100).round();
    final color = AppColors.categoryColor(entry.cartoon.category);
    return Semantics(
      button: true,
      label: 'ادامهٔ ${entry.cartoon.title}، ${entry.episode.title}، '
          '${toFaDigits('$percent')} درصد دیده‌شده',
      excludeSemantics: true,
      child: PressableScale(
        onTap: onPlay,
        child: Container(
          width: 272,
          decoration: BoxDecoration(
            color: context.surfaceColor,
            borderRadius: BorderRadius.circular(AppTheme.radiusLarge - 2),
            border: Border.all(color: context.softBorderColor),
            boxShadow: AppTheme.softShadow(context),
          ),
          child: Padding(
            padding: const EdgeInsets.all(9),
            child: Row(
              children: [
                SizedBox(
                  width: 94,
                  height: 96,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
                    child: CartoonArtwork(
                      cartoon: entry.cartoon,
                      borderRadius: 0,
                      showPlayAffordance: false,
                    ),
                  ),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        entry.cartoon.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style:
                            Theme.of(context).textTheme.titleMedium?.copyWith(
                                  fontSize: 13.5,
                                ),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        entry.episode.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: context.secondaryTextColor,
                              fontSize: 11,
                            ),
                      ),
                      const SizedBox(height: 9),
                      AnimatedProgressBar(value: entry.progress, color: color),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${toFaDigits('$percent')}٪ تماشا شده',
                              style: Theme.of(context)
                                  .textTheme
                                  .labelMedium
                                  ?.copyWith(
                                    color: AppColors.readableOn(
                                      context.surfaceColor,
                                      color,
                                    ),
                                    fontWeight: FontWeight.w700,
                                    fontSize: 10.5,
                                  ),
                            ),
                          ),
                          Icon(
                            Icons.play_circle_fill_rounded,
                            color: color,
                            size: 21,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 4),
                ProgressRing(
                  value: entry.progress,
                  color: color,
                  size: 32,
                  strokeWidth: 3.4,
                  child: const Icon(Icons.play_arrow_rounded, size: 17),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RecentEpisodeCard extends StatelessWidget {
  const _RecentEpisodeCard({required this.entry, required this.onPlay});
  final RecentAparatEpisode entry;
  final VoidCallback onPlay;

  @override
  Widget build(BuildContext context) => Semantics(
        label:
            'باز کردن دوبارهٔ ${entry.cartoon.title}، ${entry.episode.title}',
        button: true,
        child: PressableScale(
          onTap: onPlay,
          child: Container(
            width: 258,
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              color: context.surfaceColor,
              borderRadius: BorderRadius.circular(AppTheme.radiusLarge),
              border: Border.all(color: context.softBorderColor),
            ),
            child: Row(
              children: [
                SizedBox(
                  width: 84,
                  child: CartoonArtwork(
                    cartoon: entry.cartoon,
                    borderRadius: AppTheme.radiusMedium,
                    showPlayAffordance: false,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(entry.cartoon.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleSmall),
                      const SizedBox(height: 4),
                      Text(entry.episode.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall),
                    ],
                  ),
                ),
                Icon(Icons.replay_circle_filled_rounded,
                    color: context.scheme.primary, size: 28),
              ],
            ),
          ),
        ),
      );
}

/// یک ردیف افقی کامل با سرتیتر یکپارچه.
class _RailSection extends StatelessWidget {
  const _RailSection({
    required this.title,
    required this.subtitle,
    required this.accent,
    required this.cartoons,
    required this.onTap,
    required this.icon,
    this.showRank = false,
    this.onSeeAll,
  });

  final String title;
  final String subtitle;
  final Color accent;
  final List<CartoonModel> cartoons;
  final ValueChanged<CartoonModel> onTap;
  final IconData icon;
  final bool showRank;
  final VoidCallback? onSeeAll;

  @override
  Widget build(BuildContext context) {
    if (cartoons.isEmpty) return const SizedBox.shrink();
    final visible = cartoons.take(10).toList(growable: false);
    return Column(
      children: [
        SectionHeader(
          title: title,
          subtitle: subtitle,
          icon: icon,
          accent: accent,
          actionLabel: onSeeAll != null ? 'همه' : null,
          onAction: onSeeAll,
        ),
        SizedBox(
          // با «اندازهٔ فونت» بزرگ‌تر، ریل هم بزرگ می‌شود تا ناحیهٔ اطلاعات
          // کارت جا داشته باشد؛ در حالت عادی همان ۱۹۸/۱۶۸ قبلی است.
          height: cartoonRailHeight(context),
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.symmetric(
              horizontal: AppTheme.pageMargin,
            ),
            itemCount: visible.length,
            separatorBuilder: (_, __) => const SizedBox(width: 11),
            itemBuilder: (context, index) => SizedBox(
              width: cartoonRailWidth(context),
              child: CartoonCard(
                cartoon: visible[index],
                rank: showRank ? index + 1 : null,
                compact: true,
                onTap: () => onTap(visible[index]),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _RailLoading extends StatelessWidget {
  const _RailLoading({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        SectionHeader(title: title),
        SizedBox(
          height: cartoonRailHeight(context),
          child: Padding(
            padding: const EdgeInsets.only(top: 4, bottom: 12),
            child: ShimmerCompactRow(
              itemWidth: cartoonRailWidth(context),
              itemCount: 3,
            ),
          ),
        ),
      ],
    );
  }
}

class _ChipsLoading extends StatelessWidget {
  const _ChipsLoading();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 46,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: AppTheme.pageMargin),
        itemCount: 4,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (_, __) => Container(
          width: 92,
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surfaceVariant,
            borderRadius: BorderRadius.circular(AppTheme.radiusCircular),
          ),
        ),
      ),
    );
  }
}

class _CartoonGridSliver extends StatelessWidget {
  const _CartoonGridSliver({required this.cartoons, required this.onTap});

  final List<CartoonModel> cartoons;
  final ValueChanged<CartoonModel> onTap;

  @override
  Widget build(BuildContext context) {
    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(
        AppTheme.pageMargin,
        AppTheme.spacingSm,
        AppTheme.pageMargin,
        AppTheme.spacingLg,
      ),
      sliver: SliverGrid(
        gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
          maxCrossAxisExtent: 210,
          mainAxisSpacing: 14,
          crossAxisSpacing: 14,
          childAspectRatio: cartoonGridAspectRatio(context),
        ),
        delegate: SliverChildBuilderDelegate(
          (context, index) => CartoonCard(
            cartoon: cartoons[index],
            rank: index + 1,
            onTap: () => onTap(cartoons[index]),
          ),
          childCount: cartoons.length,
        ),
      ),
    );
  }
}

class _CartoonGridLoadingSliver extends StatelessWidget {
  const _CartoonGridLoadingSliver();

  @override
  Widget build(BuildContext context) {
    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(
        AppTheme.pageMargin,
        AppTheme.spacingSm,
        AppTheme.pageMargin,
        AppTheme.spacingLg,
      ),
      sliver: SliverGrid(
        gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
          maxCrossAxisExtent: 210,
          mainAxisSpacing: 14,
          crossAxisSpacing: 14,
          childAspectRatio: cartoonGridAspectRatio(context),
        ),
        delegate: SliverChildBuilderDelegate(
          (context, index) => const ShimmerCard(),
          childCount: 6,
        ),
      ),
    );
  }
}

class _BubbleSpec {
  const _BubbleSpec({required this.id, required this.dx, required this.dy});

  final int id;
  final double dx;
  final double dy;
}

/// حباب نورانی که فقط با لمس کاربر روی صفحه ظاهر می‌شود و با یک انیمیشن متناهیِ ۱ ثانیه‌ای
/// محو می‌شود؛ `IgnorePointer` دارد تا هیچ لمس دیگری روی دکمه‌ها یا کارت‌ها را نبلعد.
class _PoppableBubble extends StatefulWidget {
  const _PoppableBubble({required this.onDone});

  final VoidCallback onDone;

  @override
  State<_PoppableBubble> createState() => _PoppableBubbleState();
}

class _PoppableBubbleState extends State<_PoppableBubble>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    );
    _controller.addStatusListener(_onStatus);
    _controller.forward();
  }

  void _onStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed) {
      widget.onDone();
    }
  }

  @override
  void dispose() {
    _controller.removeStatusListener(_onStatus);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, child) {
          final t = _controller.value;
          return Opacity(
            opacity: (1.0 - t).clamp(0.0, 1.0),
            child: Transform.translate(
              offset: Offset(0, -26 * t),
              child: Transform.scale(scale: 0.55 + 0.75 * t, child: child),
            ),
          );
        },
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              colors: [
                Colors.white.withOpacity(.82),
                AppColors.sky.withOpacity(.42),
              ],
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
            ),
            border: Border.all(color: Colors.white.withOpacity(.85), width: 1.4),
          ),
          child: const Icon(
            Icons.bubble_chart_rounded,
            size: 20,
            color: Colors.white,
          ),
        ),
      ),
    );
  }
}
