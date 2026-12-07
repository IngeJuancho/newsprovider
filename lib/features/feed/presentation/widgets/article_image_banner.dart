import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:shimmer/shimmer.dart';
import '../../../../core/config/backend_config.dart';
import '../../../../core/network/image_resolver_service.dart';
import '../../domain/models/article.dart';

class ArticleImageBanner extends StatefulWidget {
  final Article article;
  final double aspectRatio;
  final bool isHero;

  const ArticleImageBanner({
    super.key,
    required this.article,
    this.aspectRatio = 16 / 9,
    this.isHero = false,
  });

  @override
  State<ArticleImageBanner> createState() => _ArticleImageBannerState();
}

class _ArticleImageBannerState extends State<ArticleImageBanner> {
  String? _resolvedUrl;

  @override
  void initState() {
    super.initState();
    _initImage();
  }

  @override
  void didUpdateWidget(covariant ArticleImageBanner oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.article.id != widget.article.id ||
        oldWidget.article.imageUrl != widget.article.imageUrl) {
      _resolvedUrl = null;
      _initImage();
    }
  }

  void _initImage() {
    final directUrl = ImageResolverService.normalizeImageUrl(widget.article.imageUrl);
    if (directUrl != null) {
      _resolvedUrl = directUrl;
      return;
    }

    // If no RSS image was provided, lazily resolve og:image from the article's web page
    if (ImageResolverService.canResolveFromPage(widget.article.url)) {
      final targetArticleId = widget.article.id;
      ImageResolverService.instance.resolveOgImage(widget.article.url).then((ogUrl) {
        if (!mounted || widget.article.id != targetArticleId || ogUrl == null) return;
        setState(() {
          _resolvedUrl = ogUrl;
        });
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final url = _resolvedUrl;

    if (url != null && url.isNotEmpty) {
      return AspectRatio(
        aspectRatio: widget.aspectRatio,
        child: CachedNetworkImage(
          imageUrl: url,
          cacheKey: 'rgb_v2_$url',
          httpHeaders: ImageResolverService.browserHeaders,
          fit: BoxFit.cover,
          placeholder: (context, _) => Shimmer.fromColors(
            baseColor: isDark ? const Color(0xFF1E293B) : const Color(0xFFE2E8F0),
            highlightColor: isDark ? const Color(0xFF334155) : const Color(0xFFF1F5F9),
            child: Container(color: Colors.white),
          ),
          errorWidget: (context, failedUrl, error) {
            if (BackendConfig.isWorkerConfigured &&
                !failedUrl.contains('/api/image?url=')) {
              final proxyUrl = BackendConfig.workerImageProxyUrl(failedUrl);
              return CachedNetworkImage(
                imageUrl: proxyUrl,
                cacheKey: 'rgb_v2_proxy_$failedUrl',
                fit: BoxFit.cover,
                placeholder: (context, _) => Shimmer.fromColors(
                  baseColor: isDark ? const Color(0xFF1E293B) : const Color(0xFFE2E8F0),
                  highlightColor: isDark ? const Color(0xFF334155) : const Color(0xFFF1F5F9),
                  child: Container(color: Colors.white),
                ),
                errorWidget: (_, _, _) => _buildEditorialFallback(isDark),
              );
            }
            return _buildEditorialFallback(isDark);
          },
        ),
      );
    }

    return AspectRatio(
      aspectRatio: widget.aspectRatio,
      child: _buildEditorialFallback(isDark),
    );
  }

  Widget _buildEditorialFallback(bool isDark) {
    final primaryTag = widget.article.primaryCountry ??
        widget.article.primaryCompany ??
        widget.article.primaryCategory ??
        widget.article.tags.firstOrNull;

    final watermarkIcon = primaryTag?.icon ??
        (widget.article.primaryCompany?.symbol != null ? '📈' : '📰');

    final List<Color> gradientColors;
    if (widget.article.primaryCategory?.id == 'tech') {
      gradientColors = isDark
          ? const [Color(0xFF0F172A), Color(0xFF1E1B4B)]
          : const [Color(0xFF1E293B), Color(0xFF312E81)];
    } else if (widget.article.primaryCategory?.id == 'energy') {
      gradientColors = isDark
          ? const [Color(0xFF064E3B), Color(0xFF0F172A)]
          : const [Color(0xFF047857), Color(0xFF0F172A)];
    } else if (widget.article.primaryCompany != null ||
        widget.article.primaryCategory?.id == 'markets') {
      gradientColors = isDark
          ? const [Color(0xFF0C4A6E), Color(0xFF0284C7)]
          : const [Color(0xFF0369A1), Color(0xFF0284C7)];
    } else {
      gradientColors = isDark
          ? const [Color(0xFF1E293B), Color(0xFF0F172A)]
          : const [Color(0xFF334155), Color(0xFF1E293B)];
    }

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: gradientColors,
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned(
            right: -10,
            bottom: -15,
            child: Opacity(
              opacity: 0.14,
              child: Text(
                watermarkIcon,
                style: const TextStyle(fontSize: 90),
              ),
            ),
          ),
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.black.withValues(alpha: 0.1),
                    Colors.black.withValues(alpha: 0.45),
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.45),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.2),
                            width: 0.6,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              watermarkIcon,
                              style: const TextStyle(fontSize: 12),
                            ),
                            const SizedBox(width: 5),
                            Flexible(
                              child: Text(
                                primaryTag?.name ?? widget.article.sourceName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.3,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                Row(
                  children: [
                    const Icon(Icons.public, color: Colors.white70, size: 12),
                    const SizedBox(width: 5),
                    Expanded(
                      child: Text(
                        'NewsProvider Intelligence • ${widget.article.sourceName}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 10,
                          fontWeight: FontWeight.w500,
                          letterSpacing: 0.2,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
