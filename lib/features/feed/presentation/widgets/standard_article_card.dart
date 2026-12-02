import 'package:flutter/material.dart';
import '../../domain/models/article.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/date_formatter.dart';
import 'entity_badge.dart';
import 'article_image_banner.dart';

class StandardArticleCard extends StatelessWidget {
  final Article article;
  final VoidCallback onTap;
  final VoidCallback? onBookmarkToggle;
  final VoidCallback? onShare;
  final bool isLiked;
  final bool isDisliked;
  final VoidCallback? onLikeToggle;
  final VoidCallback? onDislikeToggle;

  const StandardArticleCard({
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

  bool get _shouldRenderCompactTypographic =>
      !article.hasValidImage || article.imageExtractionLevel == 4;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final isCompact = _shouldRenderCompactTypographic;

    return Semantics(
      button: true,
      label:
          '${article.title}. De ${article.sourceName}, ${DateFormatter.timeAgo(article.publishedAt)}',
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkCard : AppColors.lightCard,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
              width: 1,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Visual Banner only when Level 1-3 valid image exists
              if (!isCompact)
                ArticleImageBanner(
                  article: article,
                  aspectRatio: 16 / 9,
                ),

              // Content Details (with subtle typographic accent bar when compact)
              Container(
                decoration: isCompact
                    ? BoxDecoration(
                        border: Border(
                          left: BorderSide(
                            color: isDark
                                ? AppColors.vibrantCyan
                                : AppColors.primaryBlue,
                            width: 3.5,
                          ),
                        ),
                      )
                    : null,
                padding: EdgeInsets.all(isCompact ? 16 : 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Source, Time & Exploration Badge Row
                    Row(
                      children: [
                        Flexible(
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Flexible(
                                child: Text(
                                  article.sourceName,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: isDark
                                        ? AppColors.vibrantCyan
                                        : AppColors.primaryBlue,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                '•  ${DateFormatter.timeAgo(article.publishedAt)}',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: isDark
                                      ? AppColors.darkTextMuted
                                      : AppColors.lightTextMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        if (article.primaryCountry != null)
                          EntityBadge(tag: article.primaryCountry!)
                        else if (article.feedBucket == 'exploration')
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 7, vertical: 3),
                            decoration: BoxDecoration(
                              color: AppColors.primaryBlue.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Text(
                              '✨ Descubrir',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: AppColors.primaryBlue,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),

                    // Title
                    Text(
                      article.title,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        fontSize: isCompact ? 16.5 : null,
                        height: 1.35,
                      ),
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 6),

                    // Snippet Summary
                    Text(
                      article.summary,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: isDark
                            ? AppColors.darkTextSecondary
                            : AppColors.lightTextSecondary,
                        height: 1.4,
                      ),
                      maxLines: isCompact ? 3 : 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 12),

                    // Bottom Action & Tag Bar
                    Row(
                      children: [
                        if (article.primaryCompany != null) ...[
                          Flexible(child: EntityBadge(tag: article.primaryCompany!)),
                          const SizedBox(width: 6),
                        ] else if (article.primaryCategory != null) ...[
                          Flexible(child: EntityBadge(tag: article.primaryCategory!)),
                          const SizedBox(width: 6),
                        ],

                        const Spacer(),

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

                        IconButton(
                          icon: const Icon(Icons.share_outlined, size: 19),
                          tooltip: 'Compartir noticia',
                          constraints:
                              const BoxConstraints(minWidth: 44, minHeight: 44),
                          onPressed: onShare,
                        ),

                        IconButton(
                          icon: Icon(
                            article.isBookmarked
                                ? Icons.bookmark
                                : Icons.bookmark_border,
                            size: 20,
                            color: article.isBookmarked
                                ? AppColors.primaryBlue
                                : (isDark
                                    ? AppColors.darkTextMuted
                                    : AppColors.lightTextMuted),
                          ),
                          tooltip: article.isBookmarked
                              ? 'Eliminar de guardados'
                              : 'Guardar noticia',
                          constraints:
                              const BoxConstraints(minWidth: 44, minHeight: 44),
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
