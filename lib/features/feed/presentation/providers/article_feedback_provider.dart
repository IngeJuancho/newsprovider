import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../../core/services/telemetry_service.dart';
import '../../../preferences/presentation/providers/preferences_provider.dart';
import '../../domain/models/article.dart';

/// Stores per-article explicit user feedback: 'like' | 'dislike'
class ArticleFeedbackNotifier extends Notifier<Map<String, String>> {
  static const _storageKey = 'article_feedback_map_v1';

  @override
  Map<String, String> build() {
    _load();
    return {};
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey);
      if (raw == null || raw.isEmpty) return;
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      state = decoded.map((k, v) => MapEntry(k, v.toString()));
    } catch (_) {}
  }

  Future<void> _persist(Map<String, String> map) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_storageKey, jsonEncode(map));
    } catch (_) {}
  }

  /// Toggles 'like' or 'dislike' on an article and records ML telemetry.
  Future<String?> toggleFeedback(Article article, String feedbackType) async {
    final updated = Map<String, String>.from(state);
    final current = updated[article.id];
    String? nextState;

    if (current == feedbackType) {
      updated.remove(article.id);
      nextState = null;
    } else {
      updated[article.id] = feedbackType;
      nextState = feedbackType;
    }

    state = updated;
    await _persist(updated);

    if (nextState != null) {
      final telemetry = ref.read(telemetryServiceProvider);
      final preferences = ref.read(preferencesProvider);
      await telemetry.recordInteraction(
        article: article,
        eventType: nextState, // 'like' or 'dislike'
        dwellTimeSec: nextState == 'like' ? 20.0 : 0.0,
        preferences: preferences,
      );
    }

    return nextState;
  }
}

final articleFeedbackProvider =
    NotifierProvider<ArticleFeedbackNotifier, Map<String, String>>(() {
  return ArticleFeedbackNotifier();
});
