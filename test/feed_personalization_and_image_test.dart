import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:newsprovider/features/feed/domain/models/article.dart';
import 'package:newsprovider/features/feed/domain/models/entity_tag.dart';
import 'package:newsprovider/features/feed/data/datasources/entity_detection_service.dart';
import 'package:newsprovider/features/preferences/domain/models/user_preferences.dart';
import 'package:newsprovider/core/network/image_resolver_service.dart';
import 'package:newsprovider/features/feed/presentation/widgets/article_image_banner.dart';

void main() {
  group('Feed Personalization & Entity Detection Tests', () {
    const service = EntityDetectionService();

    test('Detects user-added countries like Colombia and Spain with correct flags', () {
      const prefs = UserPreferences(
        selectedCountryIds: {'co', 'es'},
        customCountries: [
          EntityTag(id: 'co', name: 'Colombia', type: EntityType.country, icon: '🇨🇴'),
          EntityTag(id: 'es', name: 'España', type: EntityType.country, icon: '🇪🇸'),
        ],
      );

      final tags = service.detectTags(
        title: 'Ecopetrol y el gobierno de Colombia firman acuerdo de transición energética',
        description: 'La delegación de Bogotá viaja a España para concretar alianzas con Repsol en Madrid.',
        preferences: prefs,
      );

      expect(tags.any((t) => t.id == 'co'), isTrue);
      expect(tags.any((t) => t.name == 'Colombia'), isTrue);
      expect(tags.any((t) => t.id == 'es'), isTrue);
    });

    test('Detects custom corporate tickers like Ferrari (RACE) and Toyota (TM)', () {
      const prefs = UserPreferences(
        followedCompanyIds: {'race', 'tm'},
        customCompanies: [
          EntityTag(id: 'race', name: 'Ferrari N.V.', symbol: 'RACE', type: EntityType.company),
          EntityTag(id: 'tm', name: 'Toyota Motor', symbol: 'TM', type: EntityType.company),
        ],
      );

      final tags = service.detectTags(
        title: 'Ferrari reporta récord de ingresos y Toyota lidera el mercado automotriz en Asia',
        description: 'Las acciones de RACE y TM registran alzas tras anuncios de nuevos modelos.',
        preferences: prefs,
      );

      expect(tags.any((t) => t.id == 'race' || t.symbol == 'RACE'), isTrue);
      expect(tags.any((t) => t.id == 'tm' || t.symbol == 'TM'), isTrue);
    });
  });

  group('ArticleImageBanner Tests', () {
    testWidgets('Renders editorial fallback cleanly when imageUrl is null', (tester) async {
      final article = Article(
        id: 'no-img-001',
        title: 'Noticia sin imagen externa',
        summary: 'Resumen de prueba para verificar que el banner editorial se muestra.',
        content: 'Contenido completo',
        url: '',
        imageUrl: null,
        publishedAt: DateTime.now(),
        sourceName: 'BBC Mundo',
        tags: const [
          EntityTag(id: 'co', name: 'Colombia', type: EntityType.country, icon: '🇨🇴'),
        ],
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ArticleImageBanner(article: article),
          ),
        ),
      );

      expect(find.byType(ArticleImageBanner), findsOneWidget);
      expect(find.text('🇨🇴'), findsAtLeastNWidgets(1));
      expect(find.textContaining('BBC Mundo'), findsOneWidget);
    });
  });

  group('ImageResolverService Tests', () {
    test('Normalizes XML-escaped URLs, protocol-relative URLs and upgrades BBC thumbnails', () {
      expect(
        ImageResolverService.normalizeImageUrl('//static.dw.com/image/123.jpg'),
        equals('https://static.dw.com/image/123.jpg'),
      );
      expect(
        ImageResolverService.normalizeImageUrl('https://example.com/img.jpg?w=800&amp;q=80'),
        equals('https://example.com/img.jpg?w=800&q=80'),
      );
      expect(
        ImageResolverService.normalizeImageUrl('https://ichef.bbci.co.uk/ace/ws/240/cpsprodpb/abc.jpg'),
        equals('https://ichef.bbci.co.uk/ace/ws/800/cpsprodpb/abc.jpg'),
      );
      expect(ImageResolverService.normalizeImageUrl(''), isNull);
    });

    test('Identifies direct publisher URLs vs Google News RSS redirects', () {
      expect(
        ImageResolverService.canResolveFromPage('https://www.dw.com/es/noticia/a-12345'),
        isTrue,
      );
      expect(
        ImageResolverService.canResolveFromPage('https://news.google.com/rss/articles/CBMi...'),
        isFalse,
      );
    });
  });
}
