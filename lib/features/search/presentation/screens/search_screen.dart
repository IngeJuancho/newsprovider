import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:newsprovider/features/search/presentation/providers/search_provider.dart';
import 'package:newsprovider/features/feed/presentation/widgets/standard_article_card.dart';
import 'package:newsprovider/features/feed/presentation/providers/article_feedback_provider.dart';
import 'package:newsprovider/features/bookmarks/presentation/providers/bookmarks_provider.dart';
import 'package:newsprovider/features/preferences/presentation/providers/preferences_provider.dart';
import 'package:newsprovider/core/services/telemetry_service.dart';
import 'package:newsprovider/core/theme/app_colors.dart';
import 'package:newsprovider/core/utils/share_helper.dart';

class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  late final TextEditingController _controller;

  static const List<String> _trendingTopics = [
    'Semiconductores',
    'Inteligencia Artificial',
    'Tasas de Interés',
    'Petróleo Crudo',
    'Wall Street',
    'Bolsa Mexicana',
    'IBEX 35',
  ];

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: ref.read(searchQueryProvider));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<String>(searchQueryProvider, (prev, next) {
      if (_controller.text != next) {
        _controller.text = next;
      }
    });
    final searchResultsAsync = ref.watch(searchResultsProvider);
    final currentQuery = ref.watch(searchQueryProvider);
    final preferences = ref.watch(preferencesProvider);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    // Dynamically compile smart quick suggestions:
    // User followed countries + companies + trending topics
    final suggestions = <String>[];
    for (final c in preferences.allCountries) {
      if (preferences.selectedCountryIds.contains(c.id)) {
        suggestions.add(c.name);
      }
    }
    for (final comp in preferences.allCompanies) {
      if (preferences.followedCompanyIds.contains(comp.id)) {
        suggestions.add(comp.symbol ?? comp.name);
      }
    }
    for (final t in _trendingTopics) {
      if (!suggestions.contains(t)) suggestions.add(t);
    }

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Explorador Global',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 20),
            ),
            Text(
              'Cualquier empresa, país, líder o tema en la web',
              style: TextStyle(
                fontSize: 11,
                color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
              ),
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          // Search Input Bar
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: TextField(
              controller: _controller,
              textInputAction: TextInputAction.search,
              onSubmitted: (val) {
                ref.read(searchQueryProvider.notifier).updateQuery(val);
                ref
                    .read(telemetryServiceProvider)
                    .recordSearch(val, preferences: preferences);
              },
              onChanged: (val) {
                ref.read(searchQueryProvider.notifier).updateQuery(val);
              },
              decoration: InputDecoration(
                hintText: 'Escribe cualquier país, empresa (Toyota, Ferrari, Colombia...)...',
                hintStyle: TextStyle(
                  fontSize: 13,
                  color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                ),
                prefixIcon: const Icon(
                  Icons.travel_explore_rounded,
                  size: 22,
                  color: AppColors.primaryBlue,
                ),
                suffixIcon: currentQuery.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear, size: 18),
                        onPressed: () {
                          _controller.clear();
                          ref.read(searchQueryProvider.notifier).clear();
                        },
                      )
                    : null,
                filled: true,
                fillColor: isDark ? AppColors.darkSurface : const Color(0xFFF3F4F6),
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(
                    color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                    width: 1,
                  ),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(
                    color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                    width: 1,
                  ),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(
                    color: AppColors.primaryBlue,
                    width: 1.5,
                  ),
                ),
              ),
            ),
          ),

          // Quick Filter Suggestions (User Topics + Trending)
          SizedBox(
            height: 38,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              itemCount: suggestions.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final query = suggestions[index];
                final isSelected = currentQuery.toLowerCase() == query.toLowerCase();

                return ActionChip(
                  label: Text(query),
                  labelStyle: TextStyle(
                    fontSize: 11,
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                    color: isSelected
                        ? Colors.white
                        : (isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary),
                  ),
                  backgroundColor: isSelected
                      ? AppColors.primaryBlue
                      : (isDark ? AppColors.darkSurface : Colors.white),
                  side: BorderSide(
                    color: isSelected
                        ? AppColors.primaryBlue
                        : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
                    width: 0.8,
                  ),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  onPressed: () {
                    _controller.text = query;
                    ref.read(searchQueryProvider.notifier).updateQuery(query);
                    ref
                        .read(telemetryServiceProvider)
                        .recordSearch(query, preferences: preferences);
                  },
                );
              },
            ),
          ),

          const SizedBox(height: 8),

          // Search Results
          Expanded(
            child: searchResultsAsync.when(
              loading: () => Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const CircularProgressIndicator(color: AppColors.primaryBlue),
                    const SizedBox(height: 16),
                    Text(
                      'Buscando en la red en tiempo real...',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              error: (err, _) => Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.wifi_off_rounded, size: 40, color: AppColors.marketLoss),
                      const SizedBox(height: 8),
                      Text(
                        'Error en la búsqueda en vivo: $err',
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 12),
                      FilledButton.icon(
                        onPressed: () => ref.invalidate(searchResultsProvider),
                        icon: const Icon(Icons.refresh_rounded),
                        label: const Text('Reintentar'),
                      ),
                    ],
                  ),
                ),
              ),
              data: (articles) {
                if (articles.isEmpty) {
                  return RefreshIndicator(
                    color: AppColors.primaryBlue,
                    onRefresh: () => ref.refresh(searchResultsProvider.future),
                    child: LayoutBuilder(
                      builder: (context, constraints) => SingleChildScrollView(
                        physics: const AlwaysScrollableScrollPhysics(
                          parent: BouncingScrollPhysics(),
                        ),
                        child: ConstrainedBox(
                          constraints: BoxConstraints(minHeight: constraints.maxHeight),
                          child: Center(
                            child: Padding(
                              padding: const EdgeInsets.all(32),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.search_off_rounded,
                                    size: 48,
                                    color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                                  ),
                                  const SizedBox(height: 12),
                                  Text(
                                    'Sin resultados para "$currentQuery"',
                                    style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    'Verifica la ortografía o prueba con palabras más generales (ej. país, sector o empresa).',
                                    textAlign: TextAlign.center,
                                    style: theme.textTheme.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                }

                final bookmarkedIds = ref.watch(bookmarksProvider).map((b) => b.id).toSet();
                final feedbackMap = ref.watch(articleFeedbackProvider);
                final visibleArticles = articles
                    .where((a) => feedbackMap[a.id] != 'dislike')
                    .toList();

                return RefreshIndicator(
                  color: AppColors.primaryBlue,
                  onRefresh: () => ref.refresh(searchResultsProvider.future),
                  child: ListView.builder(
                    padding: const EdgeInsets.only(top: 4, bottom: 40),
                    physics: const AlwaysScrollableScrollPhysics(
                      parent: BouncingScrollPhysics(),
                    ),
                    itemCount: visibleArticles.length,
                  itemBuilder: (context, index) {
                    final rawArticle = visibleArticles[index];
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
                          ScaffoldMessenger.of(context).hideCurrentSnackBar();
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
                          ScaffoldMessenger.of(context).hideCurrentSnackBar();
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: const Text(
                                  '👎 Mostraremos menos noticias como esta'),
                              action: SnackBarAction(
                                label: 'Deshacer',
                                onPressed: () {
                                  ref
                                      .read(articleFeedbackProvider.notifier)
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
                        await ref.read(bookmarksProvider.notifier).toggleBookmark(article);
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
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
