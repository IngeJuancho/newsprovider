import 'dart:convert';
import 'package:dio/dio.dart';
import '../../../../core/config/backend_config.dart';
import '../../../../core/network/api_client.dart';
import '../../domain/models/article.dart';

class ServerlessFeedDataSource {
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
      if (data is! Map<String, dynamic>) return [];

      final rawArticles = data['articles'] as List<dynamic>? ?? [];
      return rawArticles
          .whereType<Map<String, dynamic>>()
          .map(Article.fromJson)
          .toList();
    } catch (_) {
      return [];
    }
  }
}
