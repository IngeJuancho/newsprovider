import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:newsprovider/features/feed/domain/models/article.dart';
import 'package:newsprovider/features/feed/domain/models/entity_tag.dart';
import 'package:newsprovider/features/bookmarks/presentation/providers/bookmarks_provider.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('BookmarksNotifier Tests', () {
    final sampleArticle = Article(
      id: 'test-001',
      title: 'Noticia de Prueba',
      summary: 'Resumen de prueba',
      url: 'https://example.com',
      publishedAt: DateTime.now(),
      sourceName: 'Fuente Test',
      tags: const [
        EntityTag(id: 'mx', name: 'México', type: EntityType.country),
      ],
    );

    test('Article JSON serialization roundtrip preserves all fields', () {
      final json = sampleArticle.toJson();
      final restored = Article.fromJson(json);

      expect(restored.id, equals(sampleArticle.id));
      expect(restored.title, equals(sampleArticle.title));
      expect(restored.summary, equals(sampleArticle.summary));
      expect(restored.tags.first.id, equals('mx'));
    });

    test('Toggle bookmark adds and removes article correctly', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final notifier = container.read(bookmarksProvider.notifier);

      expect(container.read(bookmarksProvider), isEmpty);

      // Add to bookmarks
      await notifier.toggleBookmark(sampleArticle);
      expect(container.read(bookmarksProvider).length, equals(1));
      expect(container.read(bookmarksProvider).first.id, equals(sampleArticle.id));
      expect(notifier.isBookmarked(sampleArticle.id), isTrue);

      // Remove from bookmarks
      await notifier.toggleBookmark(sampleArticle);
      expect(container.read(bookmarksProvider), isEmpty);
      expect(notifier.isBookmarked(sampleArticle.id), isFalse);
    });
  });
}
