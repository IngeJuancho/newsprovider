import 'package:flutter_test/flutter_test.dart';
import 'package:newsprovider/core/network/api_client.dart';
import 'package:newsprovider/features/feed/data/datasources/rss_news_datasource.dart';
import 'package:newsprovider/features/feed/data/repositories/live_news_repository.dart';
import 'package:newsprovider/features/preferences/domain/models/user_preferences.dart';

void main() {
  group('LiveNewsRepository Tests', () {
    test('Returns prioritized articles based on user preferences', () async {
      final repository = LiveNewsRepository(
        rssDataSource: RssNewsDataSource(apiClient: ApiClient()),
      );

      // User interested strictly in Mexico and Economy
      const preferences = UserPreferences(
        selectedCountryIds: {'mx'},
        followedCompanyIds: {},
        followedOrganizationIds: {},
        selectedCategoryIds: {'economy'},
      );

      final articles = await repository.getFeedArticles(preferences: preferences);

      expect(articles, isNotEmpty);
      // The hero or top articles should favor Mexico or Economy
      final firstArticle = articles.first;
      expect(firstArticle.tags.any((t) => t.id == 'mx' || t.id == 'economy'), isTrue);
    });

    test('Bookmarks can be toggled and reflected in articles', () async {
      final repository = LiveNewsRepository(
        rssDataSource: RssNewsDataSource(apiClient: ApiClient()),
      );

      const preferences = UserPreferences();
      final articles = await repository.getFeedArticles(preferences: preferences);
      final first = articles.first;

      expect(first.isBookmarked, isFalse);

      final toggled = await repository.toggleBookmark(first.id);
      expect(toggled.isBookmarked, isTrue);

      final toggledBack = await repository.toggleBookmark(first.id);
      expect(toggledBack.isBookmarked, isFalse);
    });
  });
}
