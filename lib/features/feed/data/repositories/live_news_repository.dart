import '../../domain/models/article.dart';
import '../../domain/repositories/news_repository.dart';
import '../datasources/rss_news_datasource.dart';
import '../datasources/entity_detection_service.dart';
import 'mock_news_repository.dart';
import '../../../../core/config/news_sources_config.dart';
import '../../../preferences/domain/models/user_preferences.dart';

class LiveNewsRepository implements NewsRepository {
  final RssNewsDataSource rssDataSource;
  final MockNewsRepository mockRepository;
  final EntityDetectionService entityDetectionService;

  final Map<String, bool> _bookmarks = {};
  List<Article> _cachedArticles = [];
  DateTime? _lastFetchTime;
  String _lastPreferencesSignature = '';

  LiveNewsRepository({
    required this.rssDataSource,
    MockNewsRepository? mockRepository,
    this.entityDetectionService = const EntityDetectionService(),
  }) : mockRepository = mockRepository ?? MockNewsRepository();

  @override
  Future<List<Article>> getFeedArticles({
    required UserPreferences preferences,
    String? categoryFilter,
    bool forceRefresh = false,
  }) async {
    // Current preferences signature to detect if user changed preferences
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

    if (shouldFetchNetwork) {
      try {
        final aggregated = <Article>[];

        // 1. Fetch general baseline channels
        final generalFutures = NewsSourcesConfig.defaultChannels.map((channel) {
          return rssDataSource.fetchChannelArticles(channel, preferences: preferences);
        });

        final generalResults = await Future.wait(generalFutures);
        for (final list in generalResults) {
          aggregated.addAll(list);
        }

        // 2. Fetch targeted wire news for user-selected countries and companies
        // Focus on active followed items to enrich the feed with their specific news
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

        // Take top 4 followed entities to keep initial fetch fast and responsive
        final activeQueries = targetedQueries.take(4).toList();
        if (activeQueries.isNotEmpty) {
          final targetedFutures = activeQueries.map((q) {
            return rssDataSource.searchLiveArticles(
              q,
              preferences: preferences,
              limit: 5,
            );
          });

          final targetedResults = await Future.wait(targetedFutures);
          for (final list in targetedResults) {
            aggregated.addAll(list);
          }
        }

        // 3. Deduplicate by URL or title
        final uniqueArticles = <String, Article>{};
        for (final a in aggregated) {
          final key = a.url.isNotEmpty ? a.url : a.title;
          if (!uniqueArticles.containsKey(key)) {
            uniqueArticles[key] = a;
          }
        }

        if (uniqueArticles.isNotEmpty) {
          _cachedArticles = uniqueArticles.values.toList();
          _lastFetchTime = DateTime.now();
          _lastPreferencesSignature = currentSignature;
        } else if (_cachedArticles.isEmpty) {
          _cachedArticles = await mockRepository.getFeedArticles(preferences: preferences);
        }
      } catch (_) {
        if (_cachedArticles.isEmpty) {
          _cachedArticles = await mockRepository.getFeedArticles(preferences: preferences);
        }
      }
    }

    // Dynamic re-tagging & bookmarks application with current preferences
    var articles = _cachedArticles.map((a) {
      // Re-evaluate tags against latest user preferences so custom additions trigger immediately
      final updatedTags = entityDetectionService.detectTags(
        title: a.title,
        description: a.summary,
        preferences: preferences,
      );

      return a.copyWith(
        isBookmarked: _bookmarks[a.id] ?? false,
        tags: updatedTags.isNotEmpty ? updatedTags : a.tags,
      );
    }).toList();

    // Filter by category if selected
    if (categoryFilter != null && categoryFilter.isNotEmpty && categoryFilter != 'all') {
      articles = articles.where((a) => a.tags.any((t) => t.id == categoryFilter)).toList();
    }

    // Sort by prioritizing user preferences (matching countries, companies, orgs, categories)
    articles.sort((a, b) {
      final scoreA = _calculateRelevanceScore(a, preferences);
      final scoreB = _calculateRelevanceScore(b, preferences);

      if (scoreA != scoreB) {
        return scoreB.compareTo(scoreA); // Higher priority first
      }
      return b.publishedAt.compareTo(a.publishedAt); // Newest first
    });

    // Mark the top article as hero if appropriate
    if (articles.isNotEmpty) {
      final first = articles.first;
      articles[0] = first.copyWith(isHero: true, isBreaking: true);
    }

    return articles;
  }

  int _calculateRelevanceScore(Article article, UserPreferences preferences) {
    var score = 0;
    for (final tag in article.tags) {
      if (preferences.selectedCountryIds.contains(tag.id)) score += 10;
      if (preferences.followedCompanyIds.contains(tag.id)) score += 12;
      if (preferences.followedOrganizationIds.contains(tag.id)) score += 8;
      if (preferences.selectedCategoryIds.contains(tag.id)) score += 5;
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

    // 1. Check local matches in cached feed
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

    // 2. Query open web live search
    try {
      final liveResults = await rssDataSource.searchLiveArticles(cleanQuery);
      if (liveResults.isNotEmpty) {
        for (final a in liveResults) {
          if (!_cachedArticles.any((c) => c.id == a.id)) {
            _cachedArticles.add(a);
          }
        }

        final combined = <String, Article>{};
        for (final a in localMatches) {
          combined[a.url] = a;
        }
        for (final a in liveResults) {
          combined[a.url] = a;
        }
        return combined.values.toList();
      }
    } catch (_) {}

    if (localMatches.isNotEmpty) return localMatches;
    return mockRepository.searchLiveArticles(cleanQuery);
  }
}
