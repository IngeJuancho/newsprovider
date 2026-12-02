import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:newsprovider/features/feed/domain/models/article.dart';
import 'package:newsprovider/features/feed/presentation/providers/feed_providers.dart';

class BookmarksNotifier extends Notifier<List<Article>> {
  static const _keyBookmarks = 'saved_bookmarks_json';

  @override
  List<Article> build() {
    _loadBookmarks();
    return const [];
  }

  Future<void> _loadBookmarks() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final jsonList = prefs.getStringList(_keyBookmarks) ?? [];
      final loaded = jsonList
          .map((item) => Article.fromJson(jsonDecode(item) as Map<String, dynamic>))
          .toList();
      state = loaded;
    } catch (_) {
      state = const [];
    }
  }

  Future<void> toggleBookmark(Article article) async {
    final existingIndex = state.indexWhere((a) => a.id == article.id);
    final updated = List<Article>.from(state);

    if (existingIndex >= 0) {
      updated.removeAt(existingIndex);
    } else {
      updated.insert(0, article.copyWith(isBookmarked: true));
    }

    state = updated;

    // Persist to SharedPreferences
    final prefs = await SharedPreferences.getInstance();
    final jsonList = updated.map((a) => jsonEncode(a.toJson())).toList();
    await prefs.setStringList(_keyBookmarks, jsonList);

    // Sync with news repository if available
    try {
      final repo = ref.read(newsRepositoryProvider);
      await repo.toggleBookmark(article.id);
      ref.invalidate(feedArticlesProvider);
    } catch (_) {}
  }

  bool isBookmarked(String id) {
    return state.any((a) => a.id == id);
  }
}

final bookmarksProvider = NotifierProvider<BookmarksNotifier, List<Article>>(() {
  return BookmarksNotifier();
});
