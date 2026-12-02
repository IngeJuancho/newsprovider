import 'package:dio/dio.dart';
import 'package:xml/xml.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/network/image_resolver_service.dart';
import '../../../../core/config/news_sources_config.dart';
import '../../domain/models/article.dart';
import '../../domain/models/entity_tag.dart';
import '../../../preferences/domain/models/user_preferences.dart';
import 'entity_detection_service.dart';

class RssNewsDataSource {
  final ApiClient apiClient;
  final EntityDetectionService entityDetectionService;

  RssNewsDataSource({
    required this.apiClient,
    this.entityDetectionService = const EntityDetectionService(),
  });

  Future<List<Article>> fetchChannelArticles(
    NewsSourceChannel channel, {
    UserPreferences? preferences,
  }) async {
    try {
      final response = await apiClient.dio.get<String>(
        channel.url,
        options: Options(responseType: ResponseType.plain),
      );

      final xmlString = response.data;
      if (xmlString == null || xmlString.isEmpty) return [];

      final document = XmlDocument.parse(xmlString);
      final items = document.findAllElements('item');

      final articles = <Article>[];

      for (final item in items) {
        final title = _cleanText(item.findElements('title').firstOrNull?.innerText ?? '');
        if (title.isEmpty) continue;

        final link = item.findElements('link').firstOrNull?.innerText.trim() ?? '';
        final rawDesc = item.findElements('description').firstOrNull?.innerText ??
            item.findElements('content:encoded').firstOrNull?.innerText ??
            '';
        final description = _cleanHtml(rawDesc);

        final pubDateRaw = item.findElements('pubDate').firstOrNull?.innerText;
        final publishedAt = _parseDate(pubDateRaw);

        // Keep null for direct channels without RSS image so ArticleImageBanner can
        // lazily resolve the real og:image from the publisher page.
        final imageUrl = _extractImageUrl(item, rawDesc);

        final tags = entityDetectionService.detectTags(
          title: title,
          description: description,
          defaultCategoryId: channel.defaultCategoryId,
          preferences: preferences,
        );

        final id = 'rss-${channel.id}-${link.hashCode.abs()}';

        articles.add(
          Article(
            id: id,
            title: title,
            summary: description.isNotEmpty ? description : title,
            content: description,
            url: link.isNotEmpty ? link : channel.url,
            imageUrl: imageUrl,
            publishedAt: publishedAt,
            sourceName: channel.name,
            tags: tags,
          ),
        );
      }

      return articles;
    } catch (_) {
      // In case of timeout or format error for a specific channel, return empty list
      return [];
    }
  }

  /// Searches the open web in real-time for any country, company, ticker or custom topic
  Future<List<Article>> searchLiveArticles(
    String query, {
    UserPreferences? preferences,
    int limit = 20,
  }) async {
    final cleanQuery = query.trim();
    if (cleanQuery.isEmpty) return [];

    try {
      final searchUrl =
          'https://news.google.com/rss/search?q=${Uri.encodeComponent(cleanQuery)}&hl=es-419&gl=MX&ceid=MX:es-419';

      final response = await apiClient.dio.get<String>(
        searchUrl,
        options: Options(responseType: ResponseType.plain),
      );

      final xmlString = response.data;
      if (xmlString == null || xmlString.isEmpty) return [];

      final document = XmlDocument.parse(xmlString);
      final items = document.findAllElements('item');

      final articles = <Article>[];

      for (final item in items.take(limit)) {
        var rawTitle = _cleanText(item.findElements('title').firstOrNull?.innerText ?? '');
        if (rawTitle.isEmpty) continue;

        // Google News RSS titles end with "- SourceName"
        var sourceName = 'Google News / Global Wire';
        final lastDash = rawTitle.lastIndexOf(' - ');
        if (lastDash > 0) {
          sourceName = rawTitle.substring(lastDash + 3).trim();
          rawTitle = rawTitle.substring(0, lastDash).trim();
        }

        final link = item.findElements('link').firstOrNull?.innerText.trim() ?? '';
        final rawDesc = item.findElements('description').firstOrNull?.innerText ?? '';
        final description = _cleanHtml(rawDesc);

        final pubDateRaw = item.findElements('pubDate').firstOrNull?.innerText;
        final publishedAt = _parseDate(pubDateRaw);

        final inferredCategory = _inferCategoryFromQuery(cleanQuery);
        final id = 'search-${link.hashCode.abs()}';

        final imageUrl = _extractImageUrl(item, rawDesc) ??
            _fallbackImageForCategory(inferredCategory, seed: id.hashCode);

        final tags = entityDetectionService.detectTags(
          title: rawTitle,
          description: description,
          defaultCategoryId: inferredCategory,
          preferences: preferences,
        );

        // Ensure searched query tag is represented if not yet detected
        final hasQueryTag = tags.any(
          (t) =>
              t.name.toLowerCase() == cleanQuery.toLowerCase() ||
              (t.symbol?.toLowerCase() == cleanQuery.toLowerCase()),
        );

        if (!hasQueryTag) {
          tags.insert(
            0,
            EntityTag(
              id: cleanQuery.toLowerCase().replaceAll(' ', '_'),
              name: cleanQuery,
              type: EntityType.category,
              icon: '🔍',
            ),
          );
        }

        articles.add(
          Article(
            id: id,
            title: rawTitle,
            summary: description.isNotEmpty ? description : rawTitle,
            content: description,
            url: link.isNotEmpty ? link : searchUrl,
            imageUrl: imageUrl,
            publishedAt: publishedAt,
            sourceName: sourceName,
            tags: tags,
          ),
        );
      }

      return articles;
    } catch (_) {
      return [];
    }
  }

  String _inferCategoryFromQuery(String query) {
    final lower = query.toLowerCase();
    if (lower.contains('tech') ||
        lower.contains('chip') ||
        lower.contains('ia') ||
        lower.contains('ai') ||
        lower.contains('software')) {
      return 'tech';
    } else if (lower.contains('petróleo') ||
        lower.contains('petroleo') ||
        lower.contains('gas') ||
        lower.contains('energía') ||
        lower.contains('energia') ||
        lower.contains('oil') ||
        lower.contains('brent')) {
      return 'energy';
    } else if (lower.contains('bolsa') ||
        lower.contains('market') ||
        lower.contains('stock') ||
        lower.contains('precio') ||
        lower.contains('bursátil') ||
        lower.contains('wall street')) {
      return 'markets';
    } else if (lower.contains('gobierno') ||
        lower.contains('política') ||
        lower.contains('politica') ||
        lower.contains('elección') ||
        lower.contains('presidente') ||
        lower.contains('guerra')) {
      return 'geopolitics';
    }
    return 'economy';
  }

  String _cleanText(String text) {
    return text.replaceAll('\n', ' ').trim();
  }

  String _cleanHtml(String html) {
    var cleaned = html.replaceAll(RegExp(r'<[^>]*>'), '');
    cleaned = cleaned
        .replaceAll('&amp;', '&')
        .replaceAll('&quot;', '"')
        .replaceAll('&#39;', "'")
        .replaceAll('&apos;', "'")
        .replaceAll('&nbsp;', ' ')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('\n', ' ')
        .trim();
    return cleaned;
  }

  DateTime _parseDate(String? rawDate) {
    if (rawDate == null || rawDate.isEmpty) return DateTime.now();
    try {
      return DateTime.parse(rawDate);
    } catch (_) {
      return DateTime.now();
    }
  }

  String? _extractImageUrl(XmlElement item, String rawDescription) {
    // 1. Check <media:content url="...">
    for (final media in item.findAllElements('media:content')) {
      final url = ImageResolverService.normalizeImageUrl(media.getAttribute('url'));
      if (url != null) return url;
    }

    // 2. Check <media:thumbnail url="...">
    for (final thumb in item.findAllElements('media:thumbnail')) {
      final url = ImageResolverService.normalizeImageUrl(thumb.getAttribute('url'));
      if (url != null) return url;
    }

    // 3. Check <enclosure url="..." type="image/...">
    for (final enclosure in item.findElements('enclosure')) {
      final rawUrl = enclosure.getAttribute('url');
      final type = enclosure.getAttribute('type') ?? '';
      if (rawUrl != null &&
          (type.contains('image') ||
              rawUrl.contains('.jpg') ||
              rawUrl.contains('.png') ||
              rawUrl.contains('.jpeg') ||
              rawUrl.contains('.webp'))) {
        final url = ImageResolverService.normalizeImageUrl(rawUrl);
        if (url != null) return url;
      }
    }

    // 4. Check <image> child
    final imageElem = item.findAllElements('image').firstOrNull;
    if (imageElem != null) {
      final url = ImageResolverService.normalizeImageUrl(
        imageElem.findElements('url').firstOrNull?.innerText,
      );
      if (url != null) return url;
    }

    // 5. Extract from raw HTML description (<img src="...">)
    final imgRegex = RegExp(
      r'<img[^>]+src=["\x27]((?:https?:)?//[^"\x27]+)["\x27]',
      caseSensitive: false,
    );
    final match = imgRegex.firstMatch(rawDescription);
    if (match != null) {
      final url = ImageResolverService.normalizeImageUrl(match.group(1));
      if (url != null &&
          !url.contains('feedsportal') &&
          !url.contains('doubleclick') &&
          !url.contains('tracker')) {
        return url;
      }
    }

    return null;
  }

  String _fallbackImageForCategory(String categoryId, {int seed = 0}) {
    const marketsPool = [
      'https://images.unsplash.com/photo-1590283603385-17ffb3a7f29f?auto=format&fit=crop&w=1200&q=80',
      'https://images.unsplash.com/photo-1611974789855-9c2a0a7236a3?auto=format&fit=crop&w=1200&q=80',
      'https://images.unsplash.com/photo-1486406146926-c627a92ad1ab?auto=format&fit=crop&w=1200&q=80',
    ];
    const techPool = [
      'https://images.unsplash.com/photo-1550751827-4bd374c3f58b?auto=format&fit=crop&w=1200&q=80',
      'https://images.unsplash.com/photo-1518770660439-4636190af475?auto=format&fit=crop&w=1200&q=80',
      'https://images.unsplash.com/photo-1620712943543-bcc4688e7485?auto=format&fit=crop&w=1200&q=80',
    ];
    const energyPool = [
      'https://images.unsplash.com/photo-1518709268805-4e9042af9f23?auto=format&fit=crop&w=1200&q=80',
      'https://images.unsplash.com/photo-1473341304170-971dccb5ac1e?auto=format&fit=crop&w=1200&q=80',
    ];
    const economyPool = [
      'https://images.unsplash.com/photo-1518770660439-4636190af475?auto=format&fit=crop&w=1200&q=80',
      'https://images.unsplash.com/photo-1526304640581-d334cdbbf45e?auto=format&fit=crop&w=1200&q=80',
      'https://images.unsplash.com/photo-1454165804606-c3d57bc86b40?auto=format&fit=crop&w=1200&q=80',
    ];
    const geoPool = [
      'https://images.unsplash.com/photo-1451187580459-43490279c0fa?auto=format&fit=crop&w=1200&q=80',
      'https://images.unsplash.com/photo-1529107386315-e1a2ed48a620?auto=format&fit=crop&w=1200&q=80',
    ];

    final idx = seed.abs();
    switch (categoryId) {
      case 'markets':
        return marketsPool[idx % marketsPool.length];
      case 'tech':
        return techPool[idx % techPool.length];
      case 'energy':
        return energyPool[idx % energyPool.length];
      case 'economy':
        return economyPool[idx % economyPool.length];
      case 'geopolitics':
      default:
        return geoPool[idx % geoPool.length];
    }
  }
}
