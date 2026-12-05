import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Persists seen/read article IDs locally so reopening or refreshing the feed
/// surfaces fresh unseen news at the top instead of repeating the same items.
class SeenArticlesService {
  static const _storageKey = 'seen_article_ids_v1';
  static const int maxStoredIds = 300;

  List<String>? _memoryCache;

  Future<List<String>> _loadList() async {
    if (_memoryCache != null) return _memoryCache!;
    try {
      final prefs = await SharedPreferences.getInstance();
      _memoryCache = List<String>.from(prefs.getStringList(_storageKey) ?? []);
    } catch (_) {
      _memoryCache = [];
    }
    return _memoryCache!;
  }

  Future<Set<String>> getSeenIds() async {
    final list = await _loadList();
    return list.toSet();
  }

  Future<void> markSeen(String articleId) async {
    if (articleId.isEmpty) return;
    await markSeenBatch([articleId]);
  }

  Future<void> markSeenBatch(Iterable<String> articleIds) async {
    final list = List<String>.from(await _loadList());
    var changed = false;

    for (final id in articleIds) {
      if (id.isEmpty) continue;
      final existingIdx = list.indexOf(id);
      if (existingIdx == list.length - 1 && existingIdx != -1) {
        continue;
      }
      if (existingIdx != -1) {
        list.removeAt(existingIdx);
      }
      list.add(id);
      changed = true;
    }

    if (!changed) return;

    final trimmed = list.length > maxStoredIds
        ? list.sublist(list.length - maxStoredIds)
        : list;
    _memoryCache = trimmed;

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_storageKey, trimmed);
    } catch (_) {}
  }

  Future<void> clear() async {
    _memoryCache = [];
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_storageKey);
    } catch (_) {}
  }
}

final seenArticlesServiceProvider = Provider<SeenArticlesService>((ref) {
  return SeenArticlesService();
});
