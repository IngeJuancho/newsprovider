import '../models/article.dart';
import 'package:newsprovider/features/preferences/domain/models/user_preferences.dart';

abstract class NewsRepository {
  /// Fetches articles prioritized and filtered by user preferences
  Future<List<Article>> getFeedArticles({
    required UserPreferences preferences,
    String? categoryFilter,
    bool forceRefresh = false,
  });

  /// Fetches the current featured/breaking hero article
  Future<Article?> getHeroArticle({
    required UserPreferences preferences,
  });

  /// Fetches an article by its unique ID
  Future<Article?> getArticleById(String id);

  /// Toggles bookmark state for an article
  Future<Article> toggleBookmark(String id);

  /// Searches the open web in real-time for any country, company or topic
  Future<List<Article>> searchLiveArticles(String query);
}
