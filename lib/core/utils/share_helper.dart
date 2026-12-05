import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

class ShareHelper {
  ShareHelper._();

  static Future<void> shareArticle(
    BuildContext context, {
    required String title,
    required String url,
  }) async {
    try {
      final result = await SharePlus.instance.share(
        ShareParams(
          text: '$title\n$url',
          subject: title,
          title: 'Compartir noticia',
        ),
      );
      if (result.status != ShareResultStatus.unavailable) {
        return;
      }
    } catch (_) {
      // Fallback to clipboard copy on platforms/tests without share plugin support.
    }
    if (!context.mounted) return;
    await copyArticleLink(context, title: title, url: url);
  }

  static Future<void> copyArticleLink(
    BuildContext context, {
    required String title,
    required String url,
  }) async {
    await Clipboard.setData(ClipboardData(text: '$title\n$url'));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Enlace copiado al portapapeles: $url'),
        duration: const Duration(seconds: 2),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}
