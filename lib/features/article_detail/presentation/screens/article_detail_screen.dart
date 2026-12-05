import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:newsprovider/features/bookmarks/presentation/providers/bookmarks_provider.dart';
import 'package:newsprovider/features/preferences/presentation/providers/preferences_provider.dart';
import 'package:newsprovider/core/services/telemetry_service.dart';
import 'package:newsprovider/core/services/translation_service.dart';
import 'package:newsprovider/core/services/seen_articles_service.dart';
import '../../../feed/domain/models/article.dart';
import '../../../feed/presentation/providers/feed_providers.dart';
import '../../../feed/presentation/providers/article_feedback_provider.dart';
import '../../../feed/presentation/widgets/entity_badge.dart';
import '../../../feed/presentation/widgets/article_image_banner.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../../../core/utils/share_helper.dart';

class ArticleDetailScreen extends ConsumerStatefulWidget {
  final String articleId;
  final Article? initialArticle;

  const ArticleDetailScreen({
    super.key,
    required this.articleId,
    this.initialArticle,
  });

  @override
  ConsumerState<ArticleDetailScreen> createState() => _ArticleDetailScreenState();
}

class _ArticleDetailScreenState extends ConsumerState<ArticleDetailScreen> {
  double _fontScaleDelta = 0.0;
  late final DateTime _openedAt;
  Article? _loadedArticle;
  Article? _translatedArticle;
  bool _showTranslated = false;
  bool _isTranslating = false;
  bool _translationPromptDismissed = false;
  late final TelemetryService _telemetry;

  @override
  void initState() {
    super.initState();
    _openedAt = DateTime.now();
    _telemetry = ref.read(telemetryServiceProvider);
  }

  @override
  void dispose() {
    final article = _loadedArticle;
    if (article != null) {
      final dwellSec =
          DateTime.now().difference(_openedAt).inMilliseconds / 1000.0;
      final eventType = dwellSec >= 15.0
          ? 'read'
          : (dwellSec <= 3.0 ? 'skip' : 'open');
      _telemetry.recordInteraction(
        article: article,
        eventType: eventType,
        dwellTimeSec: dwellSec,
      );
    }
    super.dispose();
  }

  Future<void> _toggleTranslate(Article article, String targetLanguage) async {
    if (_showTranslated) {
      setState(() => _showTranslated = false);
      return;
    }
    if (_translatedArticle != null) {
      setState(() => _showTranslated = true);
      return;
    }

    setState(() => _isTranslating = true);
    final translator = ref.read(translationServiceProvider);
    final translated = await translator.translateArticle(
      article,
      targetLanguage: targetLanguage,
      forceTranslate: true,
    );
    if (!mounted) return;
    setState(() {
      _translatedArticle = translated;
      _showTranslated = true;
      _isTranslating = false;
    });
  }

  int _estimateReadingMinutes(String content) {
    final words = content.split(RegExp(r'\s+')).length;
    final minutes = (words / 180).ceil();
    return minutes < 1 ? 1 : minutes;
  }

  @override
  Widget build(BuildContext context) {
    final fetchedAsync = ref.watch(articleDetailProvider(widget.articleId));
    final AsyncValue<Article?> articleAsync = fetchedAsync.when(
      data: (article) => AsyncValue.data(article ?? widget.initialArticle),
      loading: () => widget.initialArticle != null
          ? AsyncValue.data(widget.initialArticle)
          : const AsyncValue.loading(),
      error: (err, st) => widget.initialArticle != null
          ? AsyncValue.data(widget.initialArticle)
          : AsyncValue.error(err, st),
    );
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        actions: [
          // Text size zoom control
          IconButton(
            icon: const Icon(Icons.format_size_rounded, size: 20),
            tooltip: 'Ajustar tamaño de texto',
            onPressed: () {
              setState(() {
                if (_fontScaleDelta >= 4.0) {
                  _fontScaleDelta = 0.0;
                } else {
                  _fontScaleDelta += 2.0;
                }
              });
            },
          ),
          articleAsync.when(
            data: (article) {
              if (article == null) return const SizedBox.shrink();
              return Row(
                children: [
                  IconButton(
                    icon: _isTranslating
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Icon(
                            Icons.translate_rounded,
                            color: _showTranslated ? AppColors.primaryBlue : null,
                          ),
                    tooltip: _showTranslated
                        ? 'Ver texto original'
                        : 'Traducir a ${TranslationService.languageDisplayName(ref.watch(preferencesProvider).preferredLanguage)}',
                    onPressed: _isTranslating
                        ? null
                        : () => _toggleTranslate(
                              article,
                              ref.read(preferencesProvider).preferredLanguage,
                            ),
                  ),
                  Consumer(
                    builder: (context, ref, _) {
                      final fb = ref.watch(articleFeedbackProvider)[article.id];
                      return Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            icon: Icon(
                              fb == 'like' ? Icons.favorite : Icons.favorite_border,
                              color: fb == 'like' ? Colors.redAccent : null,
                            ),
                            tooltip: 'Me gusta',
                            onPressed: () {
                              ref
                                  .read(articleFeedbackProvider.notifier)
                                  .toggleFeedback(article, 'like');
                            },
                          ),
                          IconButton(
                            icon: Icon(
                              fb == 'dislike'
                                  ? Icons.thumb_down_alt
                                  : Icons.thumb_down_alt_outlined,
                              color: fb == 'dislike' ? Colors.orangeAccent : null,
                            ),
                            tooltip: 'Menos noticias como esta',
                            onPressed: () {
                              ref
                                  .read(articleFeedbackProvider.notifier)
                                  .toggleFeedback(article, 'dislike');
                            },
                          ),
                        ],
                      );
                    },
                  ),
                  IconButton(
                    icon: const Icon(Icons.share_outlined),
                    tooltip: 'Compartir enlace',
                    onPressed: () {
                      ShareHelper.shareArticle(
                        context,
                        title: article.title,
                        url: article.url,
                      );
                    },
                  ),
                  Consumer(
                    builder: (context, ref, _) {
                      final isSaved = ref.watch(bookmarksProvider).any((b) => b.id == article.id);
                      return IconButton(
                        icon: Icon(
                          isSaved ? Icons.bookmark : Icons.bookmark_border,
                          color: isSaved ? AppColors.primaryBlue : null,
                        ),
                        tooltip: isSaved ? 'Eliminar de guardados' : 'Guardar noticia',
                        onPressed: () async {
                          await ref.read(bookmarksProvider.notifier).toggleBookmark(article);
                          await _telemetry.recordInteraction(
                            article: article,
                            eventType: 'bookmark',
                            dwellTimeSec: DateTime.now()
                                    .difference(_openedAt)
                                    .inMilliseconds /
                                1000.0,
                            preferences: ref.read(preferencesProvider),
                          );
                        },
                      );
                    },
                  ),
                  const SizedBox(width: 8),
                ],
              );
            },
            loading: () => const SizedBox.shrink(),
            error: (_, _) => const SizedBox.shrink(),
          ),
        ],
      ),
      body: articleAsync.when(
        loading: () => const Center(
          child: CircularProgressIndicator(color: AppColors.primaryBlue),
        ),
        error: (error, _) => Center(
          child: Text('Error al cargar la noticia: $error'),
        ),
        data: (rawArticle) {
          if (rawArticle == null) {
            return const Center(child: Text('Noticia no encontrada'));
          }
          _loadedArticle = rawArticle;
          ref.read(seenArticlesServiceProvider).markSeen(rawArticle.id);
          final preferredLang = ref.watch(preferencesProvider).preferredLanguage;
          final preferredLangName =
              TranslationService.languageDisplayName(preferredLang);
          final detectedSourceLang = TranslationService.detectLanguageHeuristic(
            '${rawArticle.title} ${rawArticle.summary}',
          );
          final shouldAskTranslate = !_showTranslated &&
              !_translationPromptDismissed &&
              detectedSourceLang != 'unknown' &&
              detectedSourceLang != preferredLang;

          final article =
              _showTranslated && _translatedArticle != null
                  ? _translatedArticle!
                  : rawArticle;

          final textContent = article.content ?? article.summary;
          final readingTime = _estimateReadingMinutes(textContent);

          return SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Top Image with Universal Fallback
                ArticleImageBanner(
                  article: article,
                  aspectRatio: 16 / 9,
                ),

                if (shouldAskTranslate)
                  Container(
                    margin: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.primaryBlue.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: AppColors.primaryBlue.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.translate_rounded,
                          size: 18,
                          color: AppColors.primaryBlue,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Detectado en ${TranslationService.languageDisplayName(detectedSourceLang)}. ¿Traducir a $preferredLangName?',
                            style: theme.textTheme.bodySmall?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: _isTranslating
                              ? null
                              : () => _toggleTranslate(rawArticle, preferredLang),
                          child: _isTranslating
                              ? const SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                )
                              : const Text(
                                  'Traducir',
                                  style: TextStyle(fontWeight: FontWeight.w700),
                                ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close, size: 16),
                          tooltip: 'Mantener original',
                          constraints: const BoxConstraints(
                            minWidth: 32,
                            minHeight: 32,
                          ),
                          padding: EdgeInsets.zero,
                          onPressed: () {
                            setState(
                              () => _translationPromptDismissed = true,
                            );
                          },
                        ),
                      ],
                    ),
                  ),

                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Source, time and reading estimate
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              article.sourceName,
                              style: TextStyle(
                                fontSize: 13,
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
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: isDark ? AppColors.darkSurface : const Color(0xFFF1F5F9),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              '⏱️ $readingTime min',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),

                      // Headline
                      Text(
                        article.title,
                        style: theme.textTheme.headlineMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                          height: 1.25,
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Contextual Tags
                      if (article.tags.isNotEmpty)
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: article.tags.map((tag) => EntityBadge(tag: tag)).toList(),
                        ),
                      const SizedBox(height: 20),

                      const Divider(),
                      const SizedBox(height: 20),

                      // Article body content with dynamic font sizing
                      Text(
                        textContent,
                        style: theme.textTheme.bodyLarge?.copyWith(
                          fontSize: 16 + _fontScaleDelta,
                          height: 1.65,
                          letterSpacing: -0.1,
                        ),
                      ),
                      const SizedBox(height: 36),

                      // In-App Web Viewer Button
                      SizedBox(
                        width: double.infinity,
                        height: 52,
                        child: ElevatedButton.icon(
                          onPressed: () {
                            final encodedUrl = Uri.encodeComponent(article.url);
                            final encodedTitle = Uri.encodeComponent(article.title);
                            context.push(
                              '/article/${article.id}/webview?url=$encodedUrl&title=$encodedTitle',
                            );
                          },
                          icon: const Icon(Icons.language_rounded, size: 20),
                          label: const Text(
                            'Leer en la web oficial (In-App)',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primaryBlue,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Center(
                        child: TextButton.icon(
                          onPressed: () async {
                            final uri = Uri.parse(article.url);
                            if (await canLaunchUrl(uri)) {
                              await launchUrl(uri, mode: LaunchMode.externalApplication);
                            }
                          },
                          icon: const Icon(Icons.open_in_new, size: 14),
                          label: const Text(
                            'Abrir en navegador externo',
                            style: TextStyle(fontSize: 12),
                          ),
                        ),
                      ),
                      const SizedBox(height: 32),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
