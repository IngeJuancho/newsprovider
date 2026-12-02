import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:newsprovider/features/feed/presentation/providers/feed_providers.dart';
import 'package:newsprovider/features/feed/data/repositories/mock_news_repository.dart';
import 'package:newsprovider/features/search/presentation/providers/search_provider.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('SearchProvider Tests', () {
    test('Empty query returns all feed articles', () async {
      final container = ProviderContainer(
        overrides: [
          newsRepositoryProvider.overrideWithValue(MockNewsRepository()),
        ],
      );
      addTearDown(container.dispose);

      // Keep listener open so provider stays alive across async state updates
      final sub = container.listen(searchResultsProvider, (_, _) {});
      addTearDown(sub.close);

      // Wait for mock repository delayed resolution
      await Future<void>.delayed(const Duration(milliseconds: 350));

      final results = container.read(searchResultsProvider).value ?? [];
      expect(results, isNotEmpty);
    });

    test('Query for "Nvidia" filters and finds relevant article', () async {
      final container = ProviderContainer(
        overrides: [
          newsRepositoryProvider.overrideWithValue(MockNewsRepository()),
        ],
      );
      addTearDown(container.dispose);

      final sub = container.listen(searchResultsProvider, (_, _) {});
      addTearDown(sub.close);

      await Future<void>.delayed(const Duration(milliseconds: 350));

      // Update query
      container.read(searchQueryProvider.notifier).updateQuery('Nvidia');
      await Future<void>.delayed(const Duration(milliseconds: 50));

      final results = container.read(searchResultsProvider).value ?? [];
      expect(results, isNotEmpty);
      expect(
        results.every((a) => a.title.contains('Nvidia') || a.tags.any((t) => t.id == 'nvda')),
        isTrue,
      );
    });

    test('Query for country "México" filters properly', () async {
      final container = ProviderContainer(
        overrides: [
          newsRepositoryProvider.overrideWithValue(MockNewsRepository()),
        ],
      );
      addTearDown(container.dispose);

      final sub = container.listen(searchResultsProvider, (_, _) {});
      addTearDown(sub.close);

      await Future<void>.delayed(const Duration(milliseconds: 350));

      container.read(searchQueryProvider.notifier).updateQuery('México');
      await Future<void>.delayed(const Duration(milliseconds: 50));

      final results = container.read(searchResultsProvider).value ?? [];
      expect(results, isNotEmpty);
      expect(
        results.every((a) => a.title.contains('México') || a.tags.any((t) => t.id == 'mx')),
        isTrue,
      );
    });
  });
}
