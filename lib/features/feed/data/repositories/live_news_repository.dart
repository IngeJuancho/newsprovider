import '../../domain/models/article.dart';
import '../../domain/repositories/news_repository.dart';
import '../datasources/rss_news_datasource.dart';
import '../datasources/serverless_feed_datasource.dart';
import '../datasources/entity_detection_service.dart';
import 'mock_news_repository.dart';
import '../../../../core/config/news_sources_config.dart';
import '../../../../core/services/seen_articles_service.dart';
import '../../../preferences/domain/models/user_preferences.dart';

class LiveNewsRepository implements NewsRepository {
  final RssNewsDataSource rssDataSource;
  final ServerlessFeedDataSource? serverlessDataSource;
  final SeenArticlesService? seenArticlesService;
  final MockNewsRepository mockRepository;
  final EntityDetectionService entityDetectionService;

  final Map<String, bool> _bookmarks = {};
  List<Article> _cachedArticles = [];
  bool _loadedFromServerlessMl = false;
  bool _usingOfflineCache = false;
  DateTime? _lastFetchTime;
  String _lastPreferencesSignature = '';

  bool get isUsingOfflineCache => _usingOfflineCache;

  LiveNewsRepository({
    required this.rssDataSource,
    this.serverlessDataSource,
    this.seenArticlesService,
    MockNewsRepository? mockRepository,
    this.entityDetectionService = const EntityDetectionService(),
  }) : mockRepository = mockRepository ?? MockNewsRepository();

  @override
  Future<List<Article>> getFeedArticles({
    required UserPreferences preferences,
    String? categoryFilter,
    bool forceRefresh = false,
  }) async {
    final currentSignature = '${preferences.selectedCountryIds.join(",")}|'
        '${preferences.followedCompanyIds.join(",")}|'
        '${preferences.followedOrganizationIds.join(",")}|'
        '${preferences.selectedCategoryIds.join(",")}';

    final preferencesChanged = currentSignature != _lastPreferencesSignature;

    final shouldFetchNetwork = forceRefresh ||
        _cachedArticles.isEmpty ||
        _lastFetchTime == null ||
        preferencesChanged ||
        DateTime.now().difference(_lastFetchTime!) > const Duration(minutes: 5);

    final seenIds = seenArticlesService != null
        ? await seenArticlesService!.getSeenIds()
        : const <String>{};

    if (shouldFetchNetwork) {
      try {
        final aggregated = <Article>[];
        var usedServerless = false;

        // 1. Primary: Consume pre-ranked serverless feed.json (preserves 80/20 order)
        if (serverlessDataSource != null) {
          final mlFeed = await serverlessDataSource!.fetchRankedFeed(
            bypassCache: forceRefresh,
          );
          if (mlFeed.isNotEmpty) {
            aggregated.addAll(mlFeed);
            usedServerless = true;
          }
        }

        // Check how many unseen ML articles remain; if pull-to-refresh runs and
        // fewer than 5 unseen articles remain, supplement with fresh live RSS discovery
        final unseenMlCount =
            aggregated.where((a) => !seenIds.contains(a.id)).length;
        final needsLiveFallbackOrSupplement =
            !usedServerless || (forceRefresh && unseenMlCount < 5);

        if (needsLiveFallbackOrSupplement) {
          if (!usedServerless) {
            final generalFutures = NewsSourcesConfig.defaultChannels.map((channel) {
              return rssDataSource.fetchChannelArticles(channel, preferences: preferences);
            });
            final generalResults = await Future.wait(generalFutures);
            for (final list in generalResults) {
              aggregated.addAll(list);
            }
          }

          final targetedQueries = <String>[];
          for (final country in preferences.allCountries) {
            if (preferences.selectedCountryIds.contains(country.id)) {
              targetedQueries.add(country.name);
            }
          }
          for (final company in preferences.allCompanies) {
            if (preferences.followedCompanyIds.contains(company.id)) {
              targetedQueries.add(company.symbol ?? company.name);
            }
          }

          final activeQueries = targetedQueries.take(4).toList();
          if (activeQueries.isNotEmpty) {
            final targetedFutures = activeQueries.map((q) {
              return rssDataSource.searchLiveArticles(
                q,
                preferences: preferences,
                limit: 4,
              );
            });
            final targetedResults = await Future.wait(targetedFutures);
            for (final list in targetedResults) {
              aggregated.addAll(list);
            }
          }
        }

        // 3. Deduplicate preserving order
        final uniqueArticles = <String, Article>{};
        for (final a in aggregated) {
          final key = a.url.isNotEmpty ? a.url : a.title;
          if (!uniqueArticles.containsKey(key)) {
            uniqueArticles[key] = a;
          }
        }

        if (uniqueArticles.isNotEmpty) {
          _cachedArticles = uniqueArticles.values.toList();
          _loadedFromServerlessMl = usedServerless;
          _usingOfflineCache =
              usedServerless && (serverlessDataSource?.lastFetchUsedOfflineCache ?? false);
          _lastFetchTime = DateTime.now();
          _lastPreferencesSignature = currentSignature;
        } else if (_cachedArticles.isEmpty) {
          _cachedArticles =
              await mockRepository.getFeedArticles(preferences: preferences);
          _loadedFromServerlessMl = false;
          _usingOfflineCache = true;
        }
      } catch (_) {
        if (_cachedArticles.isEmpty) {
          _cachedArticles =
              await mockRepository.getFeedArticles(preferences: preferences);
          _loadedFromServerlessMl = false;
          _usingOfflineCache = true;
        }
      }
    }

    // Dynamic re-tagging & bookmarks application with current preferences
    var articles = _cachedArticles.map((a) {
      final updatedTags = entityDetectionService.detectTags(
        title: a.title,
        description: a.summary,
        preferences: preferences,
      );

      final mergedTags = List.of(updatedTags);
      for (final orig in a.tags) {
        if (!mergedTags.any((t) => t.id == orig.id)) {
          mergedTags.add(orig);
        }
      }

      return a.copyWith(
        isBookmarked: _bookmarks[a.id] ?? false,
        tags: mergedTags.isNotEmpty ? mergedTags : a.tags,
      );
    }).toList();

    // Filter by category if selected
    if (categoryFilter != null &&
        categoryFilter.isNotEmpty &&
        categoryFilter != 'all') {
      articles = articles
          .where((a) => a.tags.any((t) => t.id == categoryFilter))
          .toList();
    }

    // Preserve 80/20 ML interleaved ranking when coming from serverless feed.json;
    // only sort locally when running in RSS/Mock fallback mode.
    if (!_loadedFromServerlessMl) {
      articles.sort((a, b) {
        final scoreA = _calculateRelevanceScore(a, preferences);
        final scoreB = _calculateRelevanceScore(b, preferences);

        if ((scoreA - scoreB).abs() > 0.001) {
          return scoreB.compareTo(scoreA);
        }
        return b.publishedAt.compareTo(a.publishedAt);
      });
    }

    // Rotate unseen articles to the top while preserving 80/20 order inside each bucket
    if (seenIds.isNotEmpty && articles.isNotEmpty) {
      final unseen = <Article>[];
      final seen = <Article>[];
      for (final art in articles) {
        if (seenIds.contains(art.id)) {
          seen.add(art.copyWith(isHero: false, isBreaking: false));
        } else {
          unseen.add(art.copyWith(isHero: false, isBreaking: false));
        }
      }
      if (unseen.isNotEmpty) {
        articles = [...unseen, ...seen];
      }
    }

    // Ensure Hero is assigned to the top visually verified unseen article
    if (articles.isNotEmpty) {
      if (!articles.any((a) => a.isHero)) {
        final heroIdx = articles.indexWhere((a) => a.hasValidImage);
        final targetIdx = heroIdx >= 0 ? heroIdx : 0;
        articles[targetIdx] =
            articles[targetIdx].copyWith(isHero: true, isBreaking: true);
      }
    }

    return articles;
  }

  double _calculateRelevanceScore(Article article, UserPreferences preferences) {
    var score = article.recommendationScore * 10.0;
    for (final tag in article.tags) {
      if (preferences.selectedCountryIds.contains(tag.id)) score += 10.0;
      if (preferences.followedCompanyIds.contains(tag.id)) score += 12.0;
      if (preferences.followedOrganizationIds.contains(tag.id)) score += 8.0;
      if (preferences.selectedCategoryIds.contains(tag.id)) score += 5.0;
    }
    if (!article.hasValidImage) {
      score -= 3.0;
    }
    return score;
  }

  @override
  Future<Article?> getHeroArticle({required UserPreferences preferences}) async {
    final feed = await getFeedArticles(preferences: preferences);
    final hero = feed.where((a) => a.isHero).firstOrNull;
    return hero ?? feed.firstOrNull;
  }

  @override
  Future<Article?> getArticleById(String id) async {
    final cached = _cachedArticles.where((a) => a.id == id).firstOrNull;
    if (cached != null) {
      return cached.copyWith(isBookmarked: _bookmarks[cached.id] ?? false);
    }
    return mockRepository.getArticleById(id);
  }

  @override
  Future<Article> toggleBookmark(String id) async {
    final current = _bookmarks[id] ?? false;
    _bookmarks[id] = !current;
    final article = await getArticleById(id);
    return article!;
  }

  @override
  Future<List<Article>> searchLiveArticles(String query) async {
    final cleanQuery = query.trim();
    if (cleanQuery.isEmpty) return _cachedArticles;

    final localMatches = _cachedArticles.where((a) {
      final inTitle = a.title.toLowerCase().contains(cleanQuery.toLowerCase());
      final inSummary = a.summary.toLowerCase().contains(cleanQuery.toLowerCase());
      final inTags = a.tags.any(
        (t) =>
            t.name.toLowerCase().contains(cleanQuery.toLowerCase()) ||
            (t.symbol?.toLowerCase().contains(cleanQuery.toLowerCase()) ?? false),
      );
      return inTitle || inSummary || inTags;
    }).toList();

    try {
      final results = await Future.wait([
        rssDataSource.searchLiveArticles(cleanQuery),
        serverlessDataSource?.searchArchive(cleanQuery) ??
            Future.value(const <Article>[]),
      ]);
      final liveResults = results[0];
      final archiveResults = results[1];
      final mergedRemote = [...archiveResults, ...liveResults];

      if (mergedRemote.isNotEmpty) {
        for (final a in mergedRemote) {
          if (!_cachedArticles.any((c) => c.id == a.id)) {
            _cachedArticles.add(a);
          }
        }

        final combined = <String, Article>{};
        for (final a in localMatches) {
          combined[a.url] = a;
        }
        for (final a in mergedRemote) {
          combined[a.url] = a;
        }
        return combined.values.toList();
      }
    } catch (_) {}

    if (localMatches.isNotEmpty) return localMatches;
    return mockRepository.searchLiveArticles(cleanQuery);
  }
}
