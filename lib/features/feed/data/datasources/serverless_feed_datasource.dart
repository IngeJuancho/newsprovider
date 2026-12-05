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

  ServerlessFeedDataSource({
    required this.apiClient,
    this.feedUrl = BackendConfig.feedJsonUrl,
  });

  Future<List<Article>> fetchRankedFeed({bool bypassCache = false}) async {
    try {
      final effectiveUrl = bypassCache
          ? '$feedUrl?_ts=${DateTime.now().millisecondsSinceEpoch}'
          : feedUrl;

      final response = await apiClient.dio.get<dynamic>(
        effectiveUrl,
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
      // Fall through to local offline cache
    }

    return _readOfflineCache();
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

  Future<MlProfileSummary?> fetchUserProfileSummary() async {
    try {
      final response = await apiClient.dio.get<dynamic>(
        BackendConfig.userProfileJsonUrl,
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
    return null;
  }
}
