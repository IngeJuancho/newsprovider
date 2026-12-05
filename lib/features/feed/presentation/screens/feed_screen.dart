import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:newsprovider/features/preferences/presentation/providers/preferences_provider.dart';
import 'package:newsprovider/features/bookmarks/presentation/providers/bookmarks_provider.dart';
import '../../../../core/services/seen_articles_service.dart';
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

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final shouldShow = _scrollController.offset > 450;
    if (shouldShow != _showScrollToTop) {
      setState(() => _showScrollToTop = shouldShow);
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
                ref.invalidate(feedArticlesProvider);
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
                  if (articles.isEmpty) {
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
                              'Prueba ajustando tus países, empresas o categorías preferidas.',
                              textAlign: TextAlign.center,
                              style: theme.textTheme.bodySmall,
                            ),
                            const SizedBox(height: 16),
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

                  if (visibleArticles.isEmpty) {
                    return Center(
                      child: Text(
                        'Has ocultado todas las noticias de este filtro.',
                        style: theme.textTheme.bodyMedium,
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

                  return Stack(
                    children: [
                      ListView.builder(
                        controller: _scrollController,
                        physics: const AlwaysScrollableScrollPhysics(
                          parent: BouncingScrollPhysics(),
                        ),
                        padding: const EdgeInsets.only(top: 8, bottom: 40),
                        itemCount: 1 + otherArticles.length,
                        itemBuilder: (context, index) {
                          if (index == 0) {
                            ref
                                .read(seenArticlesServiceProvider)
                                .markSeen(heroArticle.id);
                            final heroFb = feedbackMap[heroArticle.id];
                            return HeroArticleCard(
                              article: heroArticle.copyWith(
                                isBookmarked:
                                    bookmarkedIds.contains(heroArticle.id),
                              ),
                              isLiked: heroFb == 'like',
                              isDisliked: heroFb == 'dislike',
                              onLikeToggle: () async {
                                final next = await ref
                                    .read(articleFeedbackProvider.notifier)
                                    .toggleFeedback(heroArticle, 'like');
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
                                    .toggleFeedback(heroArticle, 'dislike');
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
                                                  heroArticle, 'dislike');
                                        },
                                      ),
                                      duration: const Duration(seconds: 3),
                                      behavior: SnackBarBehavior.floating,
                                    ),
                                  );
                                }
                              },
                              onTap: () =>
                                  context.push('/article/${heroArticle.id}'),
                            );
                          }

                          final rawArticle = otherArticles[index - 1];
                          ref
                              .read(seenArticlesServiceProvider)
                              .markSeen(rawArticle.id);
                          final article = rawArticle.copyWith(
                            isBookmarked: bookmarkedIds.contains(rawArticle.id),
                          );
                          final fb = feedbackMap[article.id];

                          return StandardArticleCard(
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
                            onTap: () => context.push('/article/${article.id}'),
                            onBookmarkToggle: () async {
                              await ref
                                  .read(bookmarksProvider.notifier)
                                  .toggleBookmark(article);
                            },
                            onShare: () {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content:
                                      Text('Enlace copiado: ${article.url}'),
                                  duration: const Duration(seconds: 2),
                                ),
                              );
                            },
                          );
                        },
                      ),

                      // Floating Top-Right "Subir" pill when scrolled down
                      Positioned(
                        top: 10,
                        right: 14,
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
                              child: Material(
                                elevation: 4,
                                shadowColor: Colors.black.withValues(alpha: 0.25),
                                borderRadius: BorderRadius.circular(24),
                                color: AppColors.primaryBlue,
                                child: InkWell(
                                  onTap: _scrollToTop,
                                  borderRadius: BorderRadius.circular(24),
                                  child: const Padding(
                                    padding: EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 8,
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.arrow_upward_rounded,
                                          size: 15,
                                          color: Colors.white,
                                        ),
                                        SizedBox(width: 4),
                                        Text(
                                          'Subir',
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700,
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
                    ],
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
