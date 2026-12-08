import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:newsprovider/features/preferences/presentation/providers/preferences_provider.dart';
import 'package:newsprovider/features/bookmarks/presentation/providers/bookmarks_provider.dart';
import 'package:newsprovider/features/search/presentation/providers/search_provider.dart';
import '../../../../core/services/seen_articles_service.dart';
import '../../../../core/services/telemetry_service.dart';
import '../../../../core/utils/share_helper.dart';
import '../../data/repositories/live_news_repository.dart';
import '../../domain/models/article.dart';
import '../providers/feed_providers.dart';
import '../providers/article_feedback_provider.dart';
import '../widgets/ticker_bar.dart';
import '../widgets/feed_category_chips.dart';
import '../widgets/hero_article_card.dart';
import '../widgets/standard_article_card.dart';
import '../../../../core/theme/app_colors.dart';

class FeedScreen extends ConsumerStatefulWidget {
  const FeedScreen({super.key});

  @override
  ConsumerState<FeedScreen> createState() => _FeedScreenState();
}

class _FeedScreenState extends ConsumerState<FeedScreen> {
  final ScrollController _scrollController = ScrollController();
  bool _showScrollToTop = false;
  List<Article> _currentVisibleArticles = const [];
  final Set<String> _sessionMarkedSeen = {};

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    Future.microtask(
      () => unawaited(ref.read(telemetryServiceProvider).flushPendingSignals()),
    );
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final offset = _scrollController.offset;
    final shouldShow = offset > 450;
    if (shouldShow != _showScrollToTop) {
      setState(() => _showScrollToTop = shouldShow);
    }
    _markVisibleItemsSeen(offset);
  }

  void _markVisibleItemsSeen(double offset) {
    if (_currentVisibleArticles.isEmpty) return;
    final estimatedMaxIdx =
        ((offset / 280.0).floor() + 2).clamp(0, _currentVisibleArticles.length - 1);
    final toMark = <String>[];
    for (int i = 0; i <= estimatedMaxIdx; i++) {
      final id = _currentVisibleArticles[i].id;
      if (_sessionMarkedSeen.add(id)) {
        toMark.add(id);
      }
    }
    if (toMark.isNotEmpty) {
      ref.read(seenArticlesServiceProvider).markSeenBatch(toMark);
    }
  }

  void _scrollToTop() {
    if (!_scrollController.hasClients) return;
    _scrollController.animateTo(
      0,
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<int>(feedScrollToTopTriggerProvider, (prev, next) {
      if (prev != next) {
        _scrollToTop();
      }
    });

    final feedAsync = ref.watch(feedArticlesProvider);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final nowFormatted = DateFormat('EEEE, d MMMM', 'es').format(DateTime.now());
    final capitalizedDate = nowFormatted.isNotEmpty
        ? '${nowFormatted[0].toUpperCase()}${nowFormatted.substring(1)}'
        : '';

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              capitalizedDate,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.5,
                color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
              ),
            ),
            const SizedBox(height: 2),
            Row(
              children: [
                const Text(
                  'Global',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 20),
                ),
                Text(
                  'Pulse',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 20,
                    color: isDark ? AppColors.vibrantCyan : AppColors.primaryBlue,
                  ),
                ),
              ],
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Personalizar preferencias y países',
            icon: Stack(
              clipBehavior: Clip.none,
              children: [
                const Icon(Icons.tune_rounded, size: 22),
                Positioned(
                  top: -2,
                  right: -2,
                  child: Container(
                    width: 7,
                    height: 7,
                    decoration: const BoxDecoration(
                      color: AppColors.primaryBlue,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              ],
            ),
            onPressed: () => context.push('/preferences'),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Column(
        children: [
          // Financial & Corporate Ticker Bar
          const TickerBar(),

          // Category Chips Bar
          const FeedCategoryChips(),

          // Feed Content List
          Expanded(
            child: RefreshIndicator(
              color: AppColors.primaryBlue,
              onRefresh: () async {
                final repo = ref.read(newsRepositoryProvider);
                final prefs = ref.read(preferencesProvider);
                final cat = ref.read(selectedCategoryFilterProvider);
                await repo.getFeedArticles(
                  preferences: prefs,
                  categoryFilter: cat,
                  forceRefresh: true,
                );
                unawaited(ref.read(telemetryServiceProvider).flushPendingSignals());
                ref.invalidate(feedArticlesProvider);
                ref.invalidate(liveTickerQuotesProvider);
                ref.invalidate(mlProfileSummaryProvider);
              },
              child: feedAsync.when(
                loading: () => const Center(
                  child: CircularProgressIndicator(color: AppColors.primaryBlue),
                ),
                error: (error, stack) => Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.cloud_off_rounded, size: 48, color: AppColors.marketLoss),
                        const SizedBox(height: 12),
                        Text(
                          'No se pudieron cargar las noticias',
                          style: theme.textTheme.titleMedium,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Verifica tu conexión a internet o intenta nuevamente.',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodySmall,
                        ),
                        const SizedBox(height: 16),
                        ElevatedButton.icon(
                          onPressed: () => ref.invalidate(feedArticlesProvider),
                          icon: const Icon(Icons.refresh),
                          label: const Text('Reintentar'),
                        ),
                      ],
                    ),
                  ),
                ),
                data: (articles) {
                  final activeFilter = ref.watch(selectedCategoryFilterProvider);
                  if (articles.isEmpty) {
                    final prefs = ref.watch(preferencesProvider);
                    final filterLabel = prefs.allCountries
                            .where((c) => c.id == activeFilter)
                            .firstOrNull
                            ?.name ??
                        prefs.allCompanies
                            .where((c) => c.id == activeFilter)
                            .firstOrNull
                            ?.name;

                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(32),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.filter_list_off_rounded,
                              size: 48,
                              color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'Sin noticias para estos filtros',
                              style: theme.textTheme.titleMedium,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              filterLabel != null
                                  ? 'No hay noticias recientes de $filterLabel en este lote. Puedes buscarlo en vivo en la web.'
                                  : 'Prueba ajustando tus países, empresas o categorías preferidas.',
                              textAlign: TextAlign.center,
                              style: theme.textTheme.bodySmall,
                            ),
                            const SizedBox(height: 16),
                            if (filterLabel != null) ...[
                              ElevatedButton.icon(
                                onPressed: () {
                                  ref
                                      .read(searchQueryProvider.notifier)
                                      .updateQuery(filterLabel);
                                  context.go('/search');
                                },
                                icon: const Icon(Icons.search, size: 18),
                                label: Text('Buscar en vivo "$filterLabel"'),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.primaryBlue,
                                  foregroundColor: Colors.white,
                                ),
                              ),
                              const SizedBox(height: 8),
                            ],
                            OutlinedButton(
                              onPressed: () => context.push('/preferences'),
                              child: const Text('Ajustar Preferencias'),
                            ),
                          ],
                        ),
                      ),
                    );
                  }

                  final feedbackMap = ref.watch(articleFeedbackProvider);
                  final visibleArticles = articles
                      .where((a) => feedbackMap[a.id] != 'dislike')
                      .toList();

                  _currentVisibleArticles = visibleArticles;
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (mounted) {
                      _markVisibleItemsSeen(
                        _scrollController.hasClients ? _scrollController.offset : 0.0,
                      );
                    }
                  });

                  if (visibleArticles.isEmpty) {
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              'Has ocultado todas las noticias de este filtro.',
                              textAlign: TextAlign.center,
                              style: theme.textTheme.bodyMedium,
                            ),
                            const SizedBox(height: 12),
                            OutlinedButton(
                              onPressed: () => ref
                                  .read(selectedCategoryFilterProvider.notifier)
                                  .setCategory('all'),
                              child: const Text('Ver todo el feed'),
                            ),
                          ],
                        ),
                      ),
                    );
                  }

                  final heroArticle =
                      visibleArticles.where((a) => a.isHero).firstOrNull ??
                          visibleArticles.first;
                  final otherArticles = visibleArticles
                      .where((a) => a.id != heroArticle.id)
                      .toList();

                  final bookmarkedIds = ref.watch(bookmarksProvider).map((b) => b.id).toSet();
                  final hydratedHero = heroArticle.copyWith(
                    isBookmarked: bookmarkedIds.contains(heroArticle.id),
                  );
                  final repo = ref.read(newsRepositoryProvider);
                  final isOfflineCache =
                      repo is LiveNewsRepository && repo.isUsingOfflineCache;

                  return FocusTraversalGroup(
                    policy: OrderedTraversalPolicy(),
                    child: Stack(
                      children: [
                        FocusTraversalOrder(
                          order: const NumericFocusOrder(1),
                          child: ListView.builder(
                            controller: _scrollController,
                        physics: const AlwaysScrollableScrollPhysics(
                          parent: BouncingScrollPhysics(),
                        ),
                        padding: const EdgeInsets.only(top: 6, bottom: 40),
                        itemCount: 1 + otherArticles.length,
                        itemBuilder: (context, index) {
                          if (index == 0) {
                            final heroFb = feedbackMap[hydratedHero.id];
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (isOfflineCache)
                                  Container(
                                    margin: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 6,
                                    ),
                                    decoration: BoxDecoration(
                                      color: isDark
                                          ? AppColors.darkSurface
                                          : const Color(0xFFEFF6FF),
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: AppColors.accentFor(isDark)
                                            .withValues(alpha: 0.4),
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        Icon(
                                          Icons.cloud_off_rounded,
                                          size: 16,
                                          color: AppColors.accentFor(isDark),
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Semantics(
                                            container: true,
                                            liveRegion: true,
                                            child: Text(
                                              'Modo sin conexión • Mostrando caché guardado',
                                              style: TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w600,
                                                color: isDark
                                                    ? AppColors.darkTextPrimary
                                                    : AppColors.lightTextPrimary,
                                              ),
                                            ),
                                          ),
                                        ),
                                        TextButton(
                                          onPressed: () {
                                            ref.invalidate(feedArticlesProvider);
                                          },
                                          style: TextButton.styleFrom(
                                            minimumSize: const Size(48, 48),
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                            ),
                                          ),
                                          child: Text(
                                            'Reintentar',
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w700,
                                              color: AppColors.accentFor(isDark),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(18, 2, 18, 4),
                                  child: Row(
                                    children: [
                                      Icon(
                                        Icons.auto_awesome,
                                        size: 13,
                                        color: isDark
                                            ? AppColors.vibrantCyan
                                            : AppColors.primaryBlue,
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        '${visibleArticles.length} noticias seleccionadas para ti',
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                          color: isDark
                                              ? AppColors.darkTextMuted
                                              : AppColors.lightTextMuted,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                HeroArticleCard(
                                  key: ValueKey('hero-${hydratedHero.id}'),
                                  article: hydratedHero,
                                  isLiked: heroFb == 'like',
                                  isDisliked: heroFb == 'dislike',
                                  onBookmarkToggle: () async {
                                    await ref
                                        .read(bookmarksProvider.notifier)
                                        .toggleBookmark(hydratedHero);
                                  },
                                  onShare: () {
                                    ShareHelper.shareArticle(
                                      context,
                                      title: hydratedHero.title,
                                      url: hydratedHero.url,
                                    );
                                  },
                                  onLikeToggle: () async {
                                    final next = await ref
                                        .read(articleFeedbackProvider.notifier)
                                        .toggleFeedback(hydratedHero, 'like');
                                    if (context.mounted && next == 'like') {
                                      ScaffoldMessenger.of(context)
                                          .hideCurrentSnackBar();
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        const SnackBar(
                                          content: Text(
                                              '❤️ Me gusta guardado — el motor priorizará temas similares'),
                                          duration: Duration(seconds: 2),
                                          behavior: SnackBarBehavior.floating,
                                        ),
                                      );
                                    }
                                  },
                                  onDislikeToggle: () async {
                                    await ref
                                        .read(articleFeedbackProvider.notifier)
                                        .toggleFeedback(hydratedHero, 'dislike');
                                    if (context.mounted) {
                                      ScaffoldMessenger.of(context)
                                          .hideCurrentSnackBar();
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(
                                          content: const Text(
                                              '👎 Mostraremos menos noticias como esta'),
                                          action: SnackBarAction(
                                            label: 'Deshacer',
                                            onPressed: () {
                                              ref
                                                  .read(articleFeedbackProvider
                                                      .notifier)
                                                  .toggleFeedback(
                                                      hydratedHero, 'dislike');
                                            },
                                          ),
                                          duration: const Duration(seconds: 3),
                                          behavior: SnackBarBehavior.floating,
                                        ),
                                      );
                                    }
                                  },
                                  onTap: () => context.push(
                                    '/article/${hydratedHero.id}',
                                    extra: hydratedHero,
                                  ),
                                ),
                              ],
                            );
                          }

                          final rawArticle = otherArticles[index - 1];
                          final article = rawArticle.copyWith(
                            isBookmarked: bookmarkedIds.contains(rawArticle.id),
                          );
                          final fb = feedbackMap[article.id];

                          return StandardArticleCard(
                            key: ValueKey(article.id),
                            article: article,
                            isLiked: fb == 'like',
                            isDisliked: fb == 'dislike',
                            onLikeToggle: () async {
                              final next = await ref
                                  .read(articleFeedbackProvider.notifier)
                                  .toggleFeedback(article, 'like');
                              if (context.mounted && next == 'like') {
                                ScaffoldMessenger.of(context)
                                    .hideCurrentSnackBar();
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                        '❤️ Me gusta guardado — el motor priorizará temas similares'),
                                    duration: Duration(seconds: 2),
                                    behavior: SnackBarBehavior.floating,
                                  ),
                                );
                              }
                            },
                            onDislikeToggle: () async {
                              await ref
                                  .read(articleFeedbackProvider.notifier)
                                  .toggleFeedback(article, 'dislike');
                              if (context.mounted) {
                                ScaffoldMessenger.of(context)
                                    .hideCurrentSnackBar();
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: const Text(
                                        '👎 Mostraremos menos noticias como esta'),
                                    action: SnackBarAction(
                                      label: 'Deshacer',
                                      onPressed: () {
                                        ref
                                            .read(articleFeedbackProvider
                                                .notifier)
                                            .toggleFeedback(article, 'dislike');
                                      },
                                    ),
                                    duration: const Duration(seconds: 3),
                                    behavior: SnackBarBehavior.floating,
                                  ),
                                );
                              }
                            },
                            onTap: () => context.push(
                              '/article/${article.id}',
                              extra: article,
                            ),
                            onBookmarkToggle: () async {
                              await ref
                                  .read(bookmarksProvider.notifier)
                                  .toggleBookmark(article);
                            },
                            onShare: () {
                              ShareHelper.shareArticle(
                                context,
                                title: article.title,
                                url: article.url,
                              );
                            },
                          );
                        },
                      ),
                        ),

                      // Floating Top-Right "Subir" pill when scrolled down
                      Positioned(
                        top: 10,
                        right: 14,
                        child: FocusTraversalOrder(
                          order: const NumericFocusOrder(0),
                          child: ExcludeFocus(
                            excluding: !_showScrollToTop,
                            child: ExcludeSemantics(
                              excluding: !_showScrollToTop,
                              child: AnimatedSlide(
                                offset: _showScrollToTop
                                    ? Offset.zero
                                    : const Offset(0, -1.5),
                                duration: const Duration(milliseconds: 220),
                                curve: Curves.easeOut,
                                child: AnimatedOpacity(
                                  opacity: _showScrollToTop ? 1.0 : 0.0,
                                  duration: const Duration(milliseconds: 200),
                                  child: IgnorePointer(
                                    ignoring: !_showScrollToTop,
                                    child: Semantics(
                                      button: true,
                                      label: 'Subir al inicio de la lista',
                                      excludeSemantics: true,
                                      child: Material(
                                        elevation: 4,
                                        shadowColor:
                                            Colors.black.withValues(alpha: 0.25),
                                        borderRadius: BorderRadius.circular(24),
                                        color: AppColors.primaryBlue,
                                        child: InkWell(
                                          onTap: _scrollToTop,
                                          borderRadius:
                                              BorderRadius.circular(24),
                                          child: ConstrainedBox(
                                            constraints: const BoxConstraints(
                                              minWidth: 48,
                                              minHeight: 48,
                                            ),
                                            child: const Padding(
                                              padding: EdgeInsets.symmetric(
                                                horizontal: 14,
                                                vertical: 10,
                                              ),
                                              child: Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Icon(
                                                    Icons.arrow_upward_rounded,
                                                    size: 16,
                                                    color: Colors.white,
                                                  ),
                                                  SizedBox(width: 4),
                                                  Text(
                                                    'Subir',
                                                    style: TextStyle(
                                                      color: Colors.white,
                                                      fontSize: 12,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}
