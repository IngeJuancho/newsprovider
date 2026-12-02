import 'package:dio/dio.dart';

class ImageResolverService {
  ImageResolverService._internal();
  static final ImageResolverService instance = ImageResolverService._internal();

  static const Map<String, String> browserHeaders = {
    'User-Agent':
        'Mozilla/5.0 (Linux; Android 13; Pixel 7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Mobile Safari/537.36',
    'Accept': 'image/avif,image/webp,image/apng,image/*,*/*;q=0.8',
  };

  final Dio _dio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 5),
      receiveTimeout: const Duration(seconds: 5),
      followRedirects: true,
      validateStatus: (status) => status != null && status < 400,
      headers: {
        'User-Agent':
            'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36',
        'Accept': 'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
      },
    ),
  );

  final Map<String, String?> _ogImageCache = {};
  final Map<String, Future<String?>> _inFlight = {};

  /// Normalizes RSS image URLs (unescapes XML entities, upgrades protocol-relative URLs,
  /// and upgrades BBC 240px thumbnails to 800px HD cover photos).
  static String? normalizeImageUrl(String? rawUrl) {
    if (rawUrl == null) return null;
    var url = rawUrl.trim();
    if (url.isEmpty) return null;

    url = url.replaceAll('&amp;', '&');

    if (url.startsWith('//')) {
      url = 'https:$url';
    }

    if (!url.startsWith('http://') && !url.startsWith('https://')) {
      return null;
    }

    // Upgrade BBC small 240px thumbnails to 800px HD cover images
    if (url.contains('ichef.bbci.co.uk/ace/ws/240/')) {
      url = url.replaceFirst('/ace/ws/240/', '/ace/ws/800/');
    } else if (url.contains('ichef.bbci.co.uk/ace/standard/240/')) {
      url = url.replaceFirst('/ace/standard/240/', '/ace/standard/800/');
    }

    return url;
  }

  /// Checks if a URL is a direct publisher article URL where og:image can be extracted
  static bool canResolveFromPage(String? articleUrl) {
    if (articleUrl == null || articleUrl.isEmpty) return false;
    if (!articleUrl.startsWith('http://') && !articleUrl.startsWith('https://')) {
      return false;
    }
    // Google News RSS links use encrypted JS redirects that don't expose article og:image
    if (articleUrl.contains('news.google.com/rss/articles')) {
      return false;
    }
    return true;
  }

  /// Lazily resolves og:image or twitter:image from the article HTML page with caching
  Future<String?> resolveOgImage(String articleUrl) {
    if (!canResolveFromPage(articleUrl)) return Future.value(null);

    if (_ogImageCache.containsKey(articleUrl)) {
      return Future.value(_ogImageCache[articleUrl]);
    }

    if (_inFlight.containsKey(articleUrl)) {
      return _inFlight[articleUrl]!;
    }

    final future = _fetchOgImage(articleUrl);
    _inFlight[articleUrl] = future;
    future.whenComplete(() => _inFlight.remove(articleUrl));
    return future;
  }

  Future<String?> _fetchOgImage(String articleUrl) async {
    try {
      final response = await _dio.get<String>(
        articleUrl,
        options: Options(responseType: ResponseType.plain),
      );

      final html = response.data;
      if (html == null || html.isEmpty) {
        _ogImageCache[articleUrl] = null;
        return null;
      }

      // Only inspect <head> or first 35KB to keep regex fast
      final headEnd = html.indexOf('</head>');
      final snippet = headEnd > 0
          ? html.substring(0, headEnd)
          : (html.length > 35000 ? html.substring(0, 35000) : html);

      final ogRegex1 = RegExp(
        r'<meta[^>]+(?:property|name)=["\x27](?:og:image|twitter:image|og:image:secure_url)["\x27][^>]+content=["\x27]([^"\x27]+)["\x27]',
        caseSensitive: false,
      );
      final ogRegex2 = RegExp(
        r'<meta[^>]+content=["\x27]([^"\x27]+)["\x27][^>]+(?:property|name)=["\x27](?:og:image|twitter:image|og:image:secure_url)["\x27]',
        caseSensitive: false,
      );

      final match = ogRegex1.firstMatch(snippet) ?? ogRegex2.firstMatch(snippet);
      final extracted = normalizeImageUrl(match?.group(1));

      _ogImageCache[articleUrl] = extracted;
      return extracted;
    } catch (_) {
      _ogImageCache[articleUrl] = null;
      return null;
    }
  }
}
