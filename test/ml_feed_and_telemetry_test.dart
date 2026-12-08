import 'dart:convert';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:newsprovider/core/network/api_client.dart';
import 'package:newsprovider/core/services/seen_articles_service.dart';
import 'package:newsprovider/core/services/telemetry_service.dart';
import 'package:newsprovider/core/services/translation_service.dart';
import 'package:newsprovider/features/bookmarks/presentation/providers/bookmarks_provider.dart';
import 'package:newsprovider/features/feed/data/datasources/rss_news_datasource.dart';
import 'package:newsprovider/features/feed/data/datasources/serverless_feed_datasource.dart';
import 'package:newsprovider/features/feed/data/repositories/live_news_repository.dart';
import 'package:newsprovider/features/feed/domain/models/article.dart';
import 'package:newsprovider/features/feed/presentation/providers/feed_providers.dart';
import 'package:newsprovider/features/preferences/domain/models/user_preferences.dart';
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

  group('Serverless 80/20 Order Preservation Tests', () {
    test('LiveNewsRepository preserves 80/20 interleaved order from feed.json',
        () async {
      final client = ApiClient();
      final fakeServerless = _FakeServerlessDataSource(
        apiClient: client,
        items: [
          Article(
            id: 'ml-1',
            title: 'Exploitation top',
            summary: 'Summary 1',
            url: 'https://example.com/1',
            publishedAt: DateTime.now(),
            sourceName: 'Wire',
            recommendationScore: 0.90,
            feedBucket: 'exploitation',
          ),
          Article(
            id: 'ml-2',
            title: 'Exploration slot',
            summary: 'Summary 2',
            url: 'https://example.com/2',
            publishedAt: DateTime.now(),
            sourceName: 'Wire',
            recommendationScore: 0.20,
            feedBucket: 'exploration',
          ),
        ],
      );

      final repo = LiveNewsRepository(
        rssDataSource: RssNewsDataSource(apiClient: client),
        serverlessDataSource: fakeServerless,
      );

      final result = await repo.getFeedArticles(
        preferences: const UserPreferences(),
      );

      expect(result.length, equals(2));
      expect(result[0].id, equals('ml-1'));
      expect(result[1].id, equals('ml-2'));
      expect(result[1].feedBucket, equals('exploration'));
    });

    test('LiveNewsRepository rotates unseen articles to top and assigns Hero to unseen item',
        () async {
      SharedPreferences.setMockInitialValues({});
      final seenService = SeenArticlesService();
      await seenService.markSeen('ml-1');

      final client = ApiClient();
      final fakeServerless = _FakeServerlessDataSource(
        apiClient: client,
        items: [
          Article(
            id: 'ml-1',
            title: 'Already seen top article',
            summary: 'Summary 1',
            url: 'https://example.com/1',
            publishedAt: DateTime.now(),
            sourceName: 'Wire',
            isHero: true,
            hasValidImage: true,
          ),
          Article(
            id: 'ml-2',
            title: 'Fresh unseen article',
            summary: 'Summary 2',
            url: 'https://example.com/2',
            publishedAt: DateTime.now(),
            sourceName: 'Wire',
            isHero: false,
            hasValidImage: true,
          ),
        ],
      );

      final repo = LiveNewsRepository(
        rssDataSource: RssNewsDataSource(apiClient: client),
        serverlessDataSource: fakeServerless,
        seenArticlesService: seenService,
      );

      final result = await repo.getFeedArticles(
        preferences: const UserPreferences(),
      );

      expect(result.length, equals(2));
      expect(result[0].id, equals('ml-2'));
      expect(result[0].isHero, isTrue);
      expect(result[1].id, equals('ml-1'));
      expect(result[1].isHero, isFalse);
    });

    test('articleDetailProvider falls back to bookmarksProvider when not in current feed',
        () async {
      SharedPreferences.setMockInitialValues({});
      final bookmarkedArticle = Article(
        id: 'old-bookmark-1',
        title: 'Saved last week',
        summary: 'Old article summary',
        url: 'https://example.com/old',
        publishedAt: DateTime.now(),
        sourceName: 'SavedSource',
      );

      final container = ProviderContainer();
      addTearDown(container.dispose);

      await container
          .read(bookmarksProvider.notifier)
          .toggleBookmark(bookmarkedArticle);

      final loaded =
          await container.read(articleDetailProvider('old-bookmark-1').future);
      expect(loaded, isNotNull);
      expect(loaded!.title, equals('Saved last week'));
    });

    test('ServerlessFeedDataSource consumes Worker /api/feed and falls back cleanly on network error',
        () async {
      SharedPreferences.setMockInitialValues({});
      final client = ApiClient();
      var requestedUrls = <String>[];

      client.dio.httpClientAdapter = _FakeHttpAdapter((options) async {
        requestedUrls.add(options.uri.toString());
        if (options.uri.toString().contains('/api/feed')) {
          return ResponseBody.fromString(
            jsonEncode({
              'generatedAt': '2026-12-04T20:00:00Z',
              'totalArticles': 1,
              'topTopics': ['Nvidia'],
              'articles': [
                {
                  'id': 'worker-art-1',
                  'title': 'Worker D1 Ranked Headline',
                  'summary': 'Served from Cloudflare D1',
                  'url': 'https://example.com/d1',
                  'publishedAt': '2026-12-04T19:00:00Z',
                  'sourceName': 'WorkerWire',
                  'tags': [],
                  'isHero': true,
                  'hasValidImage': false,
                  'imageExtractionLevel': 4,
                  'recommendationScore': 0.94,
                  'semanticSimilarity': 0.88,
                  'feedBucket': 'exploitation',
                }
              ],
            }),
            200,
            headers: {
              Headers.contentTypeHeader: [Headers.jsonContentType],
            },
          );
        }
        throw DioException(requestOptions: options, message: 'Unexpected URL');
      });

      final ds = ServerlessFeedDataSource(
        apiClient: client,
        workerFeedUrl: 'https://worker.example.dev/api/feed',
        feedUrl: 'https://fallback.example.dev/feed.json',
      );

      final articles = await ds.fetchRankedFeed(category: 'Tech', limit: 25);
      expect(articles.length, equals(1));
      expect(articles.first.id, equals('worker-art-1'));
      expect(articles.first.recommendationScore, equals(0.94));
      expect(requestedUrls.first, contains('/api/feed'));
      expect(requestedUrls.first, contains('category=tech'));
      expect(requestedUrls.first, contains('limit=25'));

      // Now simulate network failure on both Worker & fallback -> returns cached article
      client.dio.httpClientAdapter = _FakeHttpAdapter((options) async {
        throw DioException.connectionError(
          requestOptions: options,
          reason: 'Offline',
        );
      });

      final cached = await ds.fetchRankedFeed();
      expect(cached.length, equals(1));
      expect(cached.first.id, equals('worker-art-1'));
    });

    test('TelemetryService posts interaction payload asynchronously to Worker /api/signals',
        () async {
      SharedPreferences.setMockInitialValues({});
      final client = ApiClient();
      Map<String, dynamic>? postedBody;
      String? postedUrl;

      client.dio.httpClientAdapter = _FakeHttpAdapter((options) async {
        postedUrl = options.uri.toString();
        postedBody = options.data is Map<String, dynamic>
            ? Map<String, dynamic>.from(options.data as Map<String, dynamic>)
            : jsonDecode(options.data.toString()) as Map<String, dynamic>;
        return ResponseBody.fromString(
          '{"ok":true,"inserted":1}',
          201,
          headers: {
            Headers.contentTypeHeader: [Headers.jsonContentType],
          },
        );
      });

      final telemetry = TelemetryService(
        apiClient: client,
        workerSignalsUrl: 'https://worker.example.dev/api/signals',
      );

      final article = Article(
        id: 'sig-1',
        title: 'Fed holds rates',
        summary: 'Central bank decision',
        url: 'https://example.com/fed',
        publishedAt: DateTime.now(),
        sourceName: 'Wire',
      );

      await telemetry.recordInteraction(
        article: article,
        eventType: 'like',
        dwellTimeSec: 12.3,
        preferences: const UserPreferences(),
      );
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(postedUrl, equals('https://worker.example.dev/api/signals'));
      expect(postedBody, isNotNull);
      expect(postedBody!['signalType'], equals('interaction'));
      expect(postedBody!['articleId'], equals('sig-1'));
      expect(postedBody!['eventType'], equals('like'));
      expect(postedBody!['dwellTimeSec'], equals(12.3));
    });

    test('TelemetryService queues offline signals and flushes batch when back online',
        () async {
      SharedPreferences.setMockInitialValues({});
      final client = ApiClient();
      var online = false;
      List<dynamic>? flushedBatch;

      client.dio.httpClientAdapter = _FakeHttpAdapter((options) async {
        if (!online) {
          throw DioException.connectionError(
            requestOptions: options,
            reason: 'Offline',
          );
        }
        final decoded = options.data is List
            ? options.data as List<dynamic>
            : jsonDecode(options.data.toString()) as List<dynamic>;
        flushedBatch = decoded;
        return ResponseBody.fromString(
          '{"ok":true,"inserted":1}',
          201,
          headers: {
            Headers.contentTypeHeader: [Headers.jsonContentType],
          },
        );
      });

      final telemetry = TelemetryService(
        apiClient: client,
        workerSignalsUrl: 'https://worker.example.dev/api/signals',
      );

      final article = Article(
        id: 'offline-sig-1',
        title: 'Offline like headline',
        summary: 'Summary',
        url: 'https://example.com/off',
        publishedAt: DateTime.now(),
        sourceName: 'Wire',
      );

      await telemetry.recordInteraction(
        article: article,
        eventType: 'like',
        dwellTimeSec: 18.0,
      );
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(await telemetry.getPendingSignalCount(), equals(1));

      online = true;
      final flushed = await telemetry.flushPendingSignals();
      expect(flushed, equals(1));
      expect(await telemetry.getPendingSignalCount(), equals(0));
      expect(flushedBatch, isNotNull);
      expect(flushedBatch!.length, equals(1));
    });
  });
}

class _FakeHttpAdapter implements HttpClientAdapter {
  final Future<ResponseBody> Function(RequestOptions options) handler;

  _FakeHttpAdapter(this.handler);

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) =>
      handler(options);

  @override
  void close({bool force = false}) {}
}

class _FakeServerlessDataSource extends ServerlessFeedDataSource {
  final List<Article> items;

  _FakeServerlessDataSource({
    required super.apiClient,
    required this.items,
  });

  @override
  Future<List<Article>> fetchRankedFeed({
    bool bypassCache = false,
    String? category,
    int limit = 60,
  }) async {
    return items;
  }
}
