import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/services/seen_articles_service.dart';
import '../../domain/models/article.dart';
import '../../domain/repositories/news_repository.dart';
import '../../data/datasources/rss_news_datasource.dart';
import '../../data/datasources/serverless_feed_datasource.dart';
import '../../data/repositories/live_news_repository.dart';
import '../../../preferences/presentation/providers/preferences_provider.dart';

final apiClientProvider = Provider<ApiClient>((ref) {
  return ApiClient();
});

final rssNewsDataSourceProvider = Provider<RssNewsDataSource>((ref) {
  final client = ref.watch(apiClientProvider);
  return RssNewsDataSource(apiClient: client);
});

final serverlessFeedDataSourceProvider = Provider<ServerlessFeedDataSource>((ref) {
  final client = ref.watch(apiClientProvider);
  return ServerlessFeedDataSource(apiClient: client);
});

final newsRepositoryProvider = Provider<NewsRepository>((ref) {
  final rssDataSource = ref.watch(rssNewsDataSourceProvider);
  final serverlessDataSource = ref.watch(serverlessFeedDataSourceProvider);
  final seenArticlesService = ref.watch(seenArticlesServiceProvider);
  return LiveNewsRepository(
    rssDataSource: rssDataSource,
    serverlessDataSource: serverlessDataSource,
    seenArticlesService: seenArticlesService,
  );
});

class SelectedCategoryNotifier extends Notifier<String> {
  @override
  String build() => 'all';

  void setCategory(String category) {
    state = category;
  }
}

final selectedCategoryFilterProvider = NotifierProvider<SelectedCategoryNotifier, String>(() {
  return SelectedCategoryNotifier();
});

class FeedScrollToTopNotifier extends Notifier<int> {
  @override
  int build() => 0;

  void trigger() => state++;
}

final feedScrollToTopTriggerProvider =
    NotifierProvider<FeedScrollToTopNotifier, int>(() {
  return FeedScrollToTopNotifier();
});

final feedArticlesProvider = FutureProvider<List<Article>>((ref) async {
  final repository = ref.watch(newsRepositoryProvider);
  final preferences = ref.watch(preferencesProvider);
  final categoryFilter = ref.watch(selectedCategoryFilterProvider);

  return repository.getFeedArticles(
    preferences: preferences,
    categoryFilter: categoryFilter,
  );
});

final heroArticleProvider = FutureProvider<Article?>((ref) async {
  final repository = ref.watch(newsRepositoryProvider);
  final preferences = ref.watch(preferencesProvider);

  return repository.getHeroArticle(preferences: preferences);
});

final articleDetailProvider = FutureProvider.family<Article?, String>((ref, id) async {
  final repository = ref.watch(newsRepositoryProvider);
  return repository.getArticleById(id);
});
