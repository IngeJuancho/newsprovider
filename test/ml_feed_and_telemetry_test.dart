import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:newsprovider/core/services/telemetry_service.dart';
import 'package:newsprovider/core/services/translation_service.dart';
import 'package:newsprovider/features/feed/domain/models/article.dart';
import 'package:newsprovider/features/feed/presentation/widgets/article_image_banner.dart';
import 'package:newsprovider/features/feed/presentation/widgets/standard_article_card.dart';

void main() {
  group('ML Feed Article Schema & Compact Card Tests', () {
    test('Article.fromJson parses ML recommendation and visualQuality fields', () {
      final json = {
        'id': 'np-12345',
        'title': 'Nvidia supera expectativas globales',
        'summary': 'Resumen de mercado',
        'url': 'https://example.com/news',
        'imageUrl': null,
        'publishedAt': '2026-12-01T12:00:00Z',
        'sourceName': 'Global Wire',
        'visualQuality': 0.0,
        'hasValidImage': false,
        'imageExtractionLevel': 4,
        'recommendationScore': 0.875,
        'semanticSimilarity': 0.79,
        'feedBucket': 'exploration',
        'discoveredByQuery': 'Nvidia',
      };

      final article = Article.fromJson(json);
      expect(article.hasValidImage, isFalse);
      expect(article.visualQuality, equals(0.0));
      expect(article.imageExtractionLevel, equals(4));
      expect(article.recommendationScore, equals(0.875));
      expect(article.feedBucket, equals('exploration'));
      expect(article.discoveredByQuery, equals('Nvidia'));
    });

    testWidgets('StandardArticleCard renders compact typographic card when hasValidImage is false',
        (tester) async {
      final compactArticle = Article(
        id: 'compact-1',
        title: 'Noticia sin portada válida usa tarjeta tipográfica compacta',
        summary: 'El motor de cascada marcó esta noticia en nivel 4.',
        url: 'https://example.com/compact',
        imageUrl: null,
        publishedAt: DateTime.now(),
        sourceName: 'Reuters Wire',
        hasValidImage: false,
        visualQuality: 0.0,
        imageExtractionLevel: 4,
        feedBucket: 'exploration',
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StandardArticleCard(
              article: compactArticle,
              onTap: () {},
            ),
          ),
        ),
      );

      expect(find.byType(ArticleImageBanner), findsNothing);
      expect(find.text('Noticia sin portada válida usa tarjeta tipográfica compacta'), findsOneWidget);
      expect(find.text('✨ Descubrir'), findsOneWidget);
    });

    testWidgets('StandardArticleCard renders Like (heart) and Dislike buttons and handles taps',
        (tester) async {
      bool liked = false;
      bool disliked = false;

      final article = Article(
        id: 'fb-1',
        title: 'Noticia de prueba para Like y Dislike',
        summary: 'Resumen de prueba',
        url: 'https://example.com/fb',
        publishedAt: DateTime.now(),
        sourceName: 'TestSource',
        hasValidImage: false,
        imageExtractionLevel: 4,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StandardArticleCard(
              article: article,
              isLiked: liked,
              isDisliked: disliked,
              onLikeToggle: () => liked = !liked,
              onDislikeToggle: () => disliked = !disliked,
              onTap: () {},
            ),
          ),
        ),
      );

      await tester.tap(find.byIcon(Icons.favorite_border));
      expect(liked, isTrue);

      await tester.tap(find.byIcon(Icons.thumb_down_alt_outlined));
      expect(disliked, isTrue);
    });
  });

  group('TelemetryService Tests', () {
    test('Records search counts and dwell-time interactions locally', () async {
      SharedPreferences.setMockInitialValues({});
      final telemetry = TelemetryService();

      await telemetry.recordSearch('Nvidia');
      await telemetry.recordSearch('Nvidia');
      await telemetry.recordSearch('Colombia');

      final counts = await telemetry.getSearchCounts();
      expect(counts['Nvidia'], equals(2));
      expect(counts['Colombia'], equals(1));

      final article = Article(
        id: 'art-t1',
        title: 'Test Article',
        summary: 'Test Summary',
        url: 'https://example.com',
        publishedAt: DateTime.now(),
        sourceName: 'TestSource',
      );

      await telemetry.recordInteraction(
        article: article,
        eventType: 'read',
        dwellTimeSec: 22.5,
      );

      final interactions = await telemetry.getInteractions();
      expect(interactions.length, equals(1));
      expect(interactions.first['eventType'], equals('read'));
      expect(interactions.first['dwellTimeSec'], equals(22.5));
    });
  });

  group('TranslationService Tests', () {
    test('Detects language heuristics and mismatch with preferred language', () {
      const esText = 'La economía de México crece tras el anuncio del banco central';
      const enText = 'Nvidia shares surge after strong data center earnings report';

      expect(TranslationService.looksSpanish(esText), isTrue);
      expect(TranslationService.looksSpanish(enText), isFalse);

      expect(TranslationService.detectLanguageHeuristic(esText), equals('es'));
      expect(TranslationService.detectLanguageHeuristic(enText), equals('en'));

      expect(
        TranslationService.isDifferentFromPreferredLanguage(enText, 'es'),
        isTrue,
      );
      expect(
        TranslationService.isDifferentFromPreferredLanguage(esText, 'es'),
        isFalse,
      );
      expect(
        TranslationService.isDifferentFromPreferredLanguage(enText, 'en'),
        isFalse,
      );
    });
  });
}
