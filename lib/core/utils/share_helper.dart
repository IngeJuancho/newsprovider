import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class ShareHelper {
  ShareHelper._();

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
