import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../../core/services/translation_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/share_helper.dart';
import '../../../preferences/presentation/providers/preferences_provider.dart';

class ArticleWebViewScreen extends ConsumerStatefulWidget {
  final String url;
  final String? title;

  const ArticleWebViewScreen({
    super.key,
    required this.url,
    this.title,
  });

  @override
  ConsumerState<ArticleWebViewScreen> createState() =>
      _ArticleWebViewScreenState();
}

class _ArticleWebViewScreenState extends ConsumerState<ArticleWebViewScreen> {
  late final WebViewController _controller;
  double _progress = 0.0;
  bool _isLoading = true;
  bool _isTranslatedMode = false;
  bool _promptDismissed = false;

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.transparent)
      ..setNavigationDelegate(
        NavigationDelegate(
          onProgress: (int progress) {
            if (mounted) {
              setState(() {
                _progress = progress / 100.0;
                _isLoading = progress < 100;
              });
            }
          },
          onPageStarted: (String url) {
            if (mounted) {
              setState(() {
                _isLoading = true;
              });
            }
          },
          onPageFinished: (String url) {
            if (mounted) {
              setState(() {
                _isLoading = false;
              });
            }
          },
          onWebResourceError: (WebResourceError error) {
            if (mounted) {
              setState(() {
                _isLoading = false;
              });
            }
          },
        ),
      )
      ..loadRequest(Uri.parse(widget.url));
  }

  String get _domain {
    try {
      final uri = Uri.parse(widget.url);
      return uri.host.replaceFirst('www.', '');
    } catch (_) {
      return widget.title ?? 'Noticia Oficial';
    }
  }

  void _toggleWebTranslation(String targetLang) {
    setState(() => _isTranslatedMode = !_isTranslatedMode);
    final targetUrl = _isTranslatedMode
        ? 'https://translate.google.com/translate?sl=auto&tl=$targetLang&u=${Uri.encodeComponent(widget.url)}'
        : widget.url;
    _controller.loadRequest(Uri.parse(targetUrl));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final preferredLang = ref.watch(preferencesProvider).preferredLanguage;
    final preferredLangName =
        TranslationService.languageDisplayName(preferredLang);

    final detectedLang = TranslationService.detectLanguageHeuristic(
      widget.title ?? '',
    );
    final shouldShowPrompt = !_isTranslatedMode &&
        !_promptDismissed &&
        detectedLang != 'unknown' &&
        detectedLang != preferredLang;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        if (await _controller.canGoBack()) {
          await _controller.goBack();
        } else if (context.mounted) {
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          titleSpacing: 0,
          title: Row(
            children: [
              const Icon(Icons.lock_outline,
                  size: 14, color: AppColors.marketGain),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  _domain,
                  style: theme.textTheme.titleSmall
                      ?.copyWith(fontWeight: FontWeight.w700),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          actions: [
            IconButton(
              icon: Icon(
                Icons.translate_rounded,
                size: 20,
                color: _isTranslatedMode ? AppColors.primaryBlue : null,
              ),
              tooltip: _isTranslatedMode
                  ? 'Ver página original'
                  : 'Traducir web a $preferredLangName',
              onPressed: () => _toggleWebTranslation(preferredLang),
            ),
            IconButton(
              icon: const Icon(Icons.refresh, size: 20),
              tooltip: 'Recargar página',
              onPressed: () => _controller.reload(),
            ),
            IconButton(
              icon: const Icon(Icons.open_in_new, size: 18),
              tooltip: 'Abrir en navegador predeterminado',
              onPressed: () async {
                final uri = Uri.parse(widget.url);
                if (await canLaunchUrl(uri)) {
                  await launchUrl(uri, mode: LaunchMode.externalApplication);
                }
              },
            ),
            IconButton(
              icon: const Icon(Icons.share_outlined, size: 20),
              tooltip: 'Compartir enlace',
              onPressed: () {
                ShareHelper.copyArticleLink(
                  context,
                  title: widget.title ?? _domain,
                  url: widget.url,
                );
              },
            ),
            const SizedBox(width: 8),
          ],
          bottom: _isLoading
              ? PreferredSize(
                  preferredSize: const Size.fromHeight(2.5),
                  child: LinearProgressIndicator(
                    value: _progress > 0 ? _progress : null,
                    backgroundColor: Colors.transparent,
                    color: AppColors.primaryBlue,
                    minHeight: 2.5,
                  ),
                )
              : null,
        ),
        body: Column(
          children: [
            if (shouldShowPrompt)
              Container(
                width: double.infinity,
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                color: AppColors.primaryBlue.withValues(alpha: 0.12),
                child: Row(
                  children: [
                    const Icon(
                      Icons.translate_rounded,
                      size: 16,
                      color: AppColors.primaryBlue,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Detectado en ${TranslationService.languageDisplayName(detectedLang)}. ¿Traducir a $preferredLangName?',
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () => _toggleWebTranslation(preferredLang),
                      child: const Text(
                        'Traducir',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, size: 16),
                      constraints: const BoxConstraints(
                        minWidth: 28,
                        minHeight: 28,
                      ),
                      padding: EdgeInsets.zero,
                      onPressed: () => setState(() => _promptDismissed = true),
                    ),
                  ],
                ),
              ),
            Expanded(
              child: Container(
                color: isDark ? AppColors.darkBackground : Colors.white,
                child: WebViewWidget(controller: _controller),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
