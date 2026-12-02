import 'package:flutter/material.dart';
import '../../domain/models/article.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/date_formatter.dart';
import 'entity_badge.dart';
import 'article_image_banner.dart';

class HeroArticleCard extends StatelessWidget {
  final Article article;
  final VoidCallback onTap;
  final bool isLiked;
  final bool isDisliked;
  final VoidCallback? onLikeToggle;
  final VoidCallback? onDislikeToggle;

  const HeroArticleCard({
    super.key,
    required this.article,
    required this.onTap,
    this.isLiked = false,
    this.isDisliked = false,
    this.onLikeToggle,
    this.onDislikeToggle,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Semantics(
      button: true,
      label: 'Noticia principal: ${article.title}. Fuente: ${article.sourceName}',
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkCard : AppColors.lightCard,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
              width: 1,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.3 : 0.06),
                blurRadius: 16,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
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
                              color: AppColors.marketLoss,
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

                    // Contextual Tags & Feedback Row
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: article.tags.isNotEmpty
                              ? Wrap(
                                  spacing: 8,
                                  runSpacing: 6,
                                  children: article.tags
                                      .map((tag) => EntityBadge(tag: tag))
                                      .toList(),
                                )
                              : const SizedBox.shrink(),
                        ),
                        IconButton(
                          icon: Icon(
                            isLiked ? Icons.favorite : Icons.favorite_border,
                            size: 20,
                            color: isLiked
                                ? Colors.redAccent
                                : (isDark
                                    ? AppColors.darkTextMuted
                                    : AppColors.lightTextMuted),
                          ),
                          tooltip: isLiked ? 'Quitar me gusta' : 'Me gusta',
                          constraints:
                              const BoxConstraints(minWidth: 44, minHeight: 44),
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
                              const BoxConstraints(minWidth: 44, minHeight: 44),
                          onPressed: onDislikeToggle,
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
