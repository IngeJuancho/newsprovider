import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../features/feed/domain/models/article.dart';
import '../network/api_client.dart';

class TranslationService {
  final ApiClient _apiClient;
  final Map<String, String> _cache = {};

  static final RegExp _spanishWordsRegex = RegExp(
    r'\b(el|la|los|las|de|del|en|para|por|con|que|una|uno|sobre|según|tras|entre|país|economía|mercado|gobierno)\b',
    caseSensitive: false,
  );

  TranslationService({ApiClient? apiClient})
      : _apiClient = apiClient ?? ApiClient();

  /// Quick heuristic check to avoid translating text that is already in Spanish.
  static bool looksSpanish(String text) {
    final clean = text.trim();
    if (clean.isEmpty) return true;
    if (RegExp(r'[áéíóúñ¿¡]', caseSensitive: false).hasMatch(clean)) {
      return true;
    }
    return _spanishWordsRegex.allMatches(clean).length >= 2;
  }

  /// Translates text to Spanish via Google Translate public endpoint with caching.
  Future<String> translateToSpanish(
    String text, {
    bool forceTranslate = false,
  }) async {
    final clean = text.trim();
    if (clean.isEmpty) return clean;
    if (!forceTranslate && looksSpanish(clean)) return clean;

    if (_cache.containsKey(clean)) {
      return _cache[clean]!;
    }

    try {
      final resp = await _apiClient.dio.get<dynamic>(
        'https://translate.googleapis.com/translate_a/single',
        queryParameters: {
          'client': 'gtx',
          'sl': 'auto',
          'tl': 'es',
          'dt': 't',
          'q': clean.length > 2500 ? clean.substring(0, 2500) : clean,
        },
        options: Options(
          responseType: ResponseType.json,
          receiveTimeout: const Duration(seconds: 6),
          sendTimeout: const Duration(seconds: 6),
        ),
      );

      dynamic data = resp.data;
      if (data is String) {
        data = jsonDecode(data);
      }

      if (data is List && data.isNotEmpty && data[0] is List) {
        final srcLang = data.length > 2 ? data[2]?.toString() ?? '' : '';
        if (srcLang.startsWith('es')) {
          _cache[clean] = clean;
          return clean;
        }

        final buffer = StringBuffer();
        for (final seg in data[0] as List) {
          if (seg is List && seg.isNotEmpty && seg[0] != null) {
            buffer.write(seg[0].toString());
          }
        }
        final translated = buffer.toString().trim();
        if (translated.isNotEmpty) {
          _cache[clean] = translated;
          return translated;
        }
      }
    } catch (_) {
      // Fallback gracefully to original text when offline
    }

    return clean;
  }

  /// Translates an Article's title, summary, and content if not already in Spanish.
  Future<Article> translateArticleIfNeeded(
    Article article, {
    bool forceTranslate = false,
  }) async {
    if (!forceTranslate && looksSpanish('${article.title} ${article.summary}')) {
      return article;
    }

    final results = await Future.wait([
      translateToSpanish(article.title, forceTranslate: forceTranslate),
      translateToSpanish(article.summary, forceTranslate: forceTranslate),
      if (article.content != null && article.content != article.summary)
        translateToSpanish(article.content!, forceTranslate: forceTranslate)
      else
        Future.value(''),
    ]);

    final translatedTitle = results[0];
    final translatedSummary = results[1];
    final translatedContent =
        article.content == null || article.content == article.summary
            ? translatedSummary
            : (results[2].isNotEmpty ? results[2] : article.content);

    return article.copyWith(
      title: translatedTitle,
      summary: translatedSummary,
      content: translatedContent,
    );
  }

  /// Translates a batch of articles concurrently (for live search / fallback RSS).
  Future<List<Article>> translateArticlesBatch(List<Article> articles) async {
    if (articles.isEmpty) return articles;
    return Future.wait(
      articles.map((a) => translateArticleIfNeeded(a)),
    );
  }
}

final translationServiceProvider = Provider<TranslationService>((ref) {
  return TranslationService();
});
