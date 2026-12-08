import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../../core/config/backend_config.dart';
import '../../../../core/network/api_client.dart';
import '../../domain/models/article.dart';

class MlProfileSummary {
  final int totalPositiveEvents;
  final int totalNegativeEvents;
  final List<String> topTopics;
  final String updatedAt;

  const MlProfileSummary({
    required this.totalPositiveEvents,
    required this.totalNegativeEvents,
    required this.topTopics,
    required this.updatedAt,
  });

  factory MlProfileSummary.fromJson(Map<String, dynamic> json) {
    return MlProfileSummary(
      totalPositiveEvents: (json['totalPositiveEvents'] as num?)?.toInt() ?? 0,
      totalNegativeEvents: (json['totalNegativeEvents'] as num?)?.toInt() ?? 0,
      topTopics: (json['topTopics'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
      updatedAt: json['updatedAt'] as String? ?? '',
    );
  }
}

class ServerlessFeedDataSource {
  static const _offlineFeedCacheKey = 'cached_ml_feed_v1';

  final ApiClient apiClient;
  final String feedUrl;
  final String? workerFeedUrl;
  final String? workerProfileUrl;
  bool lastFetchUsedOfflineCache = false;

  ServerlessFeedDataSource({
    required this.apiClient,
    this.feedUrl = BackendConfig.feedJsonUrl,
    String? workerFeedUrl,
    String? workerProfileUrl,
  })  : workerFeedUrl = workerFeedUrl ??
            (BackendConfig.isWorkerConfigured ? BackendConfig.workerFeedUrl : null),
        workerProfileUrl = workerProfileUrl ??
            (BackendConfig.isWorkerConfigured ? BackendConfig.workerProfileUrl : null);

  Future<List<Article>> fetchRankedFeed({
    bool bypassCache = false,
    String? category,
    int limit = 100,
  }) async {
    // 1. Primary path: Cloudflare Worker + D1 live API (`GET /api/feed`)
    if (workerFeedUrl != null && workerFeedUrl!.isNotEmpty) {
      final workerArticles = await _fetchFromUrl(
        _buildWorkerFeedUri(
          workerFeedUrl!,
          bypassCache: bypassCache,
          category: category,
          limit: limit,
        ),
        bypassCache: bypassCache,
      );
      if (workerArticles.isNotEmpty) {
        lastFetchUsedOfflineCache = false;
        return workerArticles;
      }
    }

    // 2. Secondary fallback: GitHub static feed.json artifact
    final fallbackUrl = bypassCache
        ? '$feedUrl?_ts=${DateTime.now().millisecondsSinceEpoch}'
        : feedUrl;
    final githubArticles = await _fetchFromUrl(
      fallbackUrl,
      bypassCache: bypassCache,
    );
    if (githubArticles.isNotEmpty) {
      lastFetchUsedOfflineCache = false;
      return githubArticles;
    }

    // 3. Offline local cache fallback
    final cached = await _readOfflineCache();
    lastFetchUsedOfflineCache = cached.isNotEmpty;
    return cached;
  }

  Future<void> clearOfflineCache() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_offlineFeedCacheKey);
    } catch (_) {}
  }

  String _buildWorkerFeedUri(
    String baseUrl, {
    required bool bypassCache,
    String? category,
    required int limit,
  }) {
    final baseUri = Uri.parse(baseUrl);
    final params = Map<String, String>.from(baseUri.queryParameters);
    params['limit'] = limit.toString();
    if (category != null && category.trim().isNotEmpty && category != 'all') {
      params['category'] = category.trim().toLowerCase();
    }
    if (bypassCache) {
      params['_ts'] = DateTime.now().millisecondsSinceEpoch.toString();
    }
    return baseUri.replace(queryParameters: params).toString();
  }

  Future<List<Article>> _fetchFromUrl(
    String url, {
    required bool bypassCache,
  }) async {
    try {
      final response = await apiClient.dio.get<dynamic>(
        url,
        options: Options(
          responseType: ResponseType.json,
          headers: bypassCache ? {'Cache-Control': 'no-cache'} : null,
          receiveTimeout: const Duration(seconds: 6),
          sendTimeout: const Duration(seconds: 6),
        ),
      );

      dynamic data = response.data;
      if (data is String) {
        data = jsonDecode(data);
      }
      if (data is Map<String, dynamic>) {
        final rawArticles = data['articles'] as List<dynamic>? ?? [];
        final parsed = rawArticles
            .whereType<Map<String, dynamic>>()
            .map(Article.fromJson)
            .toList();

        if (parsed.isNotEmpty) {
          await _saveOfflineCache(rawArticles);
          return parsed;
        }
      }
    } catch (_) {
      // Allow caller to try fallback sources cleanly
    }
    return [];
  }

  Future<void> _saveOfflineCache(List<dynamic> rawArticles) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_offlineFeedCacheKey, jsonEncode(rawArticles));
    } catch (_) {}
  }

  Future<List<Article>> _readOfflineCache() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_offlineFeedCacheKey);
      if (raw == null || raw.isEmpty) return [];
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(Article.fromJson)
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<List<Article>> searchArchive(String query, {int limit = 30}) async {
    final clean = query.trim();
    if (clean.length < 2 || !BackendConfig.isWorkerConfigured) return [];
    try {
      final url =
          '${BackendConfig.workerSearchUrl}?q=${Uri.encodeComponent(clean)}&limit=$limit';
      final response = await apiClient.dio.get<dynamic>(
        url,
        options: Options(
          responseType: ResponseType.json,
          receiveTimeout: const Duration(seconds: 5),
          sendTimeout: const Duration(seconds: 5),
        ),
      );
      dynamic data = response.data;
      if (data is String) {
        data = jsonDecode(data);
      }
      if (data is Map<String, dynamic>) {
        final rawArticles = data['articles'] as List<dynamic>? ?? [];
        return rawArticles
            .whereType<Map<String, dynamic>>()
            .map(Article.fromJson)
            .toList();
      }
    } catch (_) {}
    return [];
  }

  Future<MlProfileSummary?> fetchUserProfileSummary() async {
    final candidates = <String>[
      if (workerProfileUrl != null && workerProfileUrl!.isNotEmpty) workerProfileUrl!,
      BackendConfig.userProfileJsonUrl,
    ];

    for (final url in candidates) {
      try {
        final response = await apiClient.dio.get<dynamic>(
          url,
          options: Options(
            responseType: ResponseType.json,
            receiveTimeout: const Duration(seconds: 5),
            sendTimeout: const Duration(seconds: 5),
          ),
        );
        dynamic data = response.data;
        if (data is String) {
          data = jsonDecode(data);
        }
        if (data is Map<String, dynamic>) {
          return MlProfileSummary.fromJson(data);
        }
      } catch (_) {}
    }
    return null;
  }
}
