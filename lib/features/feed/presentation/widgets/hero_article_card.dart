import 'package:flutter/material.dart';
import '../../domain/models/article.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/date_formatter.dart';
import 'entity_badge.dart';
import 'article_image_banner.dart';

class HeroArticleCard extends StatelessWidget {
  final Article article;
  final VoidCallback onTap;
  final VoidCallback? onBookmarkToggle;
  final VoidCallback? onShare;
  final bool isLiked;
  final bool isDisliked;
  final VoidCallback? onLikeToggle;
  final VoidCallback? onDislikeToggle;

  const HeroArticleCard({
    super.key,
    required this.article,
    required this.onTap,
    this.onBookmarkToggle,
    this.onShare,
    this.isLiked = false,
    this.isDisliked = false,
    this.onLikeToggle,
    this.onDislikeToggle,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.3 : 0.06),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: isDark ? AppColors.darkCard : AppColors.lightCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(
            color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
            width: 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Hero Image with Overlaid Badges
              Stack(
                children: [
                  ArticleImageBanner(
                    article: article,
                    aspectRatio: 16 / 9,
                    isHero: true,
                  ),
                  // Gradient shadow at bottom of image
                  Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.transparent,
                            Colors.black.withValues(alpha: 0.65),
                          ],
                          stops: const [0.55, 1.0],
                        ),
                      ),
                    ),
                  ),
                  // Top badges (Breaking / Source)
                  Positioned(
                    top: 12,
                    left: 12,
                    child: Row(
                      children: [
                        if (article.isBreaking)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: AppColors.marketLossLight,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.bolt, color: Colors.white, size: 14),
                                SizedBox(width: 4),
                                Text(
                                  'DESTACADO',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),

              // Content Area
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Meta row: Source & Time
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            article.sourceName,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: isDark ? AppColors.vibrantCyan : AppColors.primaryBlue,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '•  ${DateFormatter.timeAgo(article.publishedAt)}',
                          style: TextStyle(
                            fontSize: 12,
                            color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),

                    // Headline
                    Text(
                      article.title,
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                        height: 1.3,
                      ),
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 8),

                    // Summary
                    Text(
                      article.summary,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        height: 1.4,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 12),

                    // Contextual Tags & Feedback Row (48x48 accessible touch targets)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        if (article.tags.isNotEmpty)
                          Expanded(
                            child: Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              children: article.tags
                                  .take(2)
                                  .map((tag) => EntityBadge(tag: tag))
                                  .toList(),
                            ),
                          )
                        else
                          const Spacer(),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        IconButton(
                          icon: Icon(
                            isLiked ? Icons.favorite : Icons.favorite_border,
                            size: 20,
                            color: isLiked
                                ? AppColors.marketLossFor(isDark)
                                : (isDark
                                    ? AppColors.darkTextMuted
                                    : AppColors.lightTextMuted),
                          ),
                          tooltip: isLiked ? 'Quitar me gusta' : 'Me gusta',
                          constraints:
                              const BoxConstraints(minWidth: 48, minHeight: 48),
                          onPressed: onLikeToggle,
                        ),
                        IconButton(
                          icon: Icon(
                            isDisliked
                                ? Icons.thumb_down_alt
                                : Icons.thumb_down_alt_outlined,
                            size: 19,
                            color: isDisliked
                                ? Colors.orangeAccent
                                : (isDark
                                    ? AppColors.darkTextMuted
                                    : AppColors.lightTextMuted),
                          ),
                          tooltip: 'Menos noticias como esta',
                          constraints:
                              const BoxConstraints(minWidth: 48, minHeight: 48),
                          onPressed: onDislikeToggle,
                        ),
                        if (onShare != null)
                          IconButton(
                            icon: const Icon(Icons.share_outlined, size: 19),
                            tooltip: 'Compartir noticia',
                            constraints:
                                const BoxConstraints(minWidth: 48, minHeight: 48),
                            onPressed: onShare,
                          ),
                        if (onBookmarkToggle != null)
                          IconButton(
                            icon: Icon(
                              article.isBookmarked
                                  ? Icons.bookmark
                                  : Icons.bookmark_border,
                              size: 20,
                              color: article.isBookmarked
                                  ? AppColors.accentFor(isDark)
                                  : (isDark
                                      ? AppColors.darkTextMuted
                                      : AppColors.lightTextMuted),
                            ),
                            tooltip: article.isBookmarked
                                ? 'Eliminar de guardados'
                                : 'Guardar noticia',
                            constraints:
                                const BoxConstraints(minWidth: 48, minHeight: 48),
                            onPressed: onBookmarkToggle,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
