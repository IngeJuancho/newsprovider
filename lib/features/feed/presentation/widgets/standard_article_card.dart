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

  const StandardArticleCard({
    super.key,
    required this.article,
    required this.onTap,
    this.onBookmarkToggle,
    this.onShare,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Semantics(
      button: true,
      label: '${article.title}. De ${article.sourceName}, ${DateFormatter.timeAgo(article.publishedAt)}',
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
              // Universal Image Banner with Editorial Fallback
              ArticleImageBanner(
                article: article,
                aspectRatio: 16 / 9,
              ),

              // Content Details
              Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Source & Time Row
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
                                    color: isDark ? AppColors.vibrantCyan : AppColors.primaryBlue,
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
                                  color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        if (article.primaryCountry != null)
                          EntityBadge(tag: article.primaryCountry!),
                      ],
                    ),
                    const SizedBox(height: 8),

                    // Title
                    Text(
                      article.title,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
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
                        color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
                        height: 1.4,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 12),

                    // Bottom Action & Tag Bar
                    Row(
                      children: [
                        // Company or Category Tag
                        if (article.primaryCompany != null) ...[
                          EntityBadge(tag: article.primaryCompany!),
                          const SizedBox(width: 6),
                        ] else if (article.primaryCategory != null) ...[
                          EntityBadge(tag: article.primaryCategory!),
                          const SizedBox(width: 6),
                        ],

                        const Spacer(),

                        // Share Action
                        IconButton(
                          icon: const Icon(Icons.share_outlined, size: 20),
                          tooltip: 'Compartir noticia',
                          constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                          onPressed: onShare,
                        ),

                        // Bookmark Action
                        IconButton(
                          icon: Icon(
                            article.isBookmarked ? Icons.bookmark : Icons.bookmark_border,
                            size: 20,
                            color: article.isBookmarked
                                ? AppColors.primaryBlue
                                : (isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted),
                          ),
                          tooltip: article.isBookmarked ? 'Eliminar de guardados' : 'Guardar noticia',
                          constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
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
