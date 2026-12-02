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

  static final RegExp _englishWordsRegex = RegExp(
    r'\b(the|and|for|with|that|from|this|after|stocks|market|shares|says|will|over|into|about|earnings|report)\b',
    caseSensitive: false,
  );

  static final RegExp _portugueseWordsRegex = RegExp(
    r'\b(não|são|para|com|dos|das|uma|sobre|após|governo|mercado|economia|ações)\b',
    caseSensitive: false,
  );

  static final RegExp _frenchWordsRegex = RegExp(
    r'\b(les|des|dans|pour|avec|sur|une|qui|selon|après|économie|marché|gouvernement)\b',
    caseSensitive: false,
  );

  static final RegExp _germanWordsRegex = RegExp(
    r'\b(der|die|das|und|für|mit|von|auf|nach|über|wirtschaft|markt|regierung)\b',
    caseSensitive: false,
  );

  TranslationService({ApiClient? apiClient})
      : _apiClient = apiClient ?? ApiClient();

  /// Quick local heuristic to detect Spanish text.
  static bool looksSpanish(String text) {
    final clean = text.trim();
    if (clean.isEmpty) return true;
    if (RegExp(r'[áéíóúñ¿¡]', caseSensitive: false).hasMatch(clean)) {
      return true;
    }
    return _spanishWordsRegex.allMatches(clean).length >= 2;
  }

  /// Heuristic language detector returning ISO code ('es', 'en', 'pt', 'fr', 'de', or 'unknown').
  static String detectLanguageHeuristic(String text) {
    final clean = text.trim();
    if (clean.isEmpty) return 'unknown';

    final esScore = _spanishWordsRegex.allMatches(clean).length +
        (RegExp(r'[ñ¿¡]', caseSensitive: false).hasMatch(clean) ? 3 : 0);
    final enScore = _englishWordsRegex.allMatches(clean).length;
    final ptScore = _portugueseWordsRegex.allMatches(clean).length +
        (RegExp(r'[ãõç]', caseSensitive: false).hasMatch(clean) ? 2 : 0);
    final frScore = _frenchWordsRegex.allMatches(clean).length;
    final deScore = _germanWordsRegex.allMatches(clean).length +
        (RegExp(r'[äöüß]', caseSensitive: false).hasMatch(clean) ? 2 : 0);

    final scores = <String, int>{
      'es': esScore,
      'en': enScore,
      'pt': ptScore,
      'fr': frScore,
      'de': deScore,
    };

    String bestLang = 'unknown';
    int bestVal = 1; // Minimum threshold of 2 matches to be confident
    scores.forEach((lang, val) {
      if (val > bestVal) {
        bestVal = val;
        bestLang = lang;
      }
    });
    return bestLang;
  }

  /// Returns true when the text clearly looks like a different language than [preferredLang].
  static bool isDifferentFromPreferredLanguage(
    String text,
    String preferredLang,
  ) {
    final detected = detectLanguageHeuristic(text);
    if (detected == 'unknown') return false;
    return detected != preferredLang;
  }

  static String languageDisplayName(String code) {
    switch (code) {
      case 'es':
        return 'Español';
      case 'en':
        return 'Inglés';
      case 'pt':
        return 'Portugués';
      case 'fr':
        return 'Francés';
      case 'de':
        return 'Alemán';
      default:
        return 'otro idioma';
    }
  }

  /// Translates text to [targetLanguage] via Google Translate public endpoint with caching.
  Future<String> translateText(
    String text, {
    String targetLanguage = 'es',
    bool forceTranslate = false,
  }) async {
    final clean = text.trim();
    if (clean.isEmpty) return clean;
    if (!forceTranslate &&
        detectLanguageHeuristic(clean) == targetLanguage) {
      return clean;
    }

    final cacheKey = '$targetLanguage::$clean';
    if (_cache.containsKey(cacheKey)) {
      return _cache[cacheKey]!;
    }

    try {
      final resp = await _apiClient.dio.get<dynamic>(
        'https://translate.googleapis.com/translate_a/single',
        queryParameters: {
          'client': 'gtx',
          'sl': 'auto',
          'tl': targetLanguage,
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
        if (srcLang.startsWith(targetLanguage)) {
          _cache[cacheKey] = clean;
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
          _cache[cacheKey] = translated;
          return translated;
        }
      }
    } catch (_) {
      // Fallback gracefully to original text when offline
    }

    return clean;
  }

  /// Translates an Article's title, summary, and content into [targetLanguage].
  Future<Article> translateArticle(
    Article article, {
    String targetLanguage = 'es',
    bool forceTranslate = true,
  }) async {
    final results = await Future.wait([
      translateText(
        article.title,
        targetLanguage: targetLanguage,
        forceTranslate: forceTranslate,
      ),
      translateText(
        article.summary,
        targetLanguage: targetLanguage,
        forceTranslate: forceTranslate,
      ),
      if (article.content != null && article.content != article.summary)
        translateText(
          article.content!,
          targetLanguage: targetLanguage,
          forceTranslate: forceTranslate,
        )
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
}

final translationServiceProvider = Provider<TranslationService>((ref) {
  return TranslationService();
});
