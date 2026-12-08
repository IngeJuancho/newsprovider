import 'dart:async';
import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../features/feed/domain/models/article.dart';
import '../../features/preferences/domain/models/user_preferences.dart';
import '../config/backend_config.dart';
import '../network/api_client.dart';

class TelemetryService {
  static const _keySearchCounts = 'telemetry_search_counts_v1';
  static const _keyInteractions = 'telemetry_interactions_v1';
  static const _keyPendingWorkerSignals = 'pending_worker_signals_v1';
  static const _keyGistId = 'telemetry_gist_id_v1';
  static const _keyGistToken = 'telemetry_gist_token_v1';

  final ApiClient _apiClient;
  final String? workerSignalsUrl;
  bool _isFlushingPending = false;

  TelemetryService({
    ApiClient? apiClient,
    this.workerSignalsUrl,
  }) : _apiClient = apiClient ?? ApiClient();

  String? get _effectiveWorkerSignalsUrl {
    if (workerSignalsUrl != null) {
      final trimmed = workerSignalsUrl!.trim();
      return trimmed.isEmpty ? null : trimmed;
    }
    return BackendConfig.isWorkerConfigured ? BackendConfig.workerSignalsUrl : null;
  }

  Future<int> getPendingSignalCount() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return (prefs.getStringList(_keyPendingWorkerSignals) ?? []).length;
    } catch (_) {
      return 0;
    }
  }

  Future<void> _enqueuePendingSignal(Map<String, dynamic> payload) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final pending = prefs.getStringList(_keyPendingWorkerSignals) ?? [];
      pending.add(jsonEncode(payload));
      final trimmed =
          pending.length > 100 ? pending.sublist(pending.length - 100) : pending;
      await prefs.setStringList(_keyPendingWorkerSignals, trimmed);
    } catch (_) {}
  }

  /// Flushes queued offline telemetry signals to `POST /api/signals` in a single batch.
  Future<int> flushPendingSignals() async {
    final url = _effectiveWorkerSignalsUrl;
    if (url == null || _isFlushingPending) return 0;
    _isFlushingPending = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final rawList = prefs.getStringList(_keyPendingWorkerSignals) ?? [];
      if (rawList.isEmpty) return 0;

      final events = rawList
          .map((item) => jsonDecode(item) as Map<String, dynamic>)
          .toList();

      final resp = await _apiClient.dio.post<dynamic>(
        url,
        data: events,
        options: Options(
          headers: const {'Content-Type': 'application/json'},
          sendTimeout: const Duration(seconds: 6),
          receiveTimeout: const Duration(seconds: 6),
        ),
      );
      if (resp.statusCode != null &&
          resp.statusCode! >= 200 &&
          resp.statusCode! < 300) {
        await prefs.remove(_keyPendingWorkerSignals);
        return events.length;
      }
      return 0;
    } catch (_) {
      return 0;
    } finally {
      _isFlushingPending = false;
    }
  }

  Future<void> _sendSignalToWorker(Map<String, dynamic> payload) async {
    final url = _effectiveWorkerSignalsUrl;
    if (url == null) return;
    try {
      final resp = await _apiClient.dio.post<dynamic>(
        url,
        data: payload,
        options: Options(
          headers: const {'Content-Type': 'application/json'},
          sendTimeout: const Duration(seconds: 5),
          receiveTimeout: const Duration(seconds: 5),
        ),
      );
      if (resp.statusCode != null &&
          resp.statusCode! >= 200 &&
          resp.statusCode! < 300) {
        unawaited(flushPendingSignals());
        return;
      }
      await _enqueuePendingSignal(payload);
    } catch (_) {
      await _enqueuePendingSignal(payload);
    }
  }

  List<String> _extractPreferredCountries(UserPreferences? preferences) {
    if (preferences == null) return const [];
    return preferences.allCountries
        .where((c) => preferences.selectedCountryIds.contains(c.id))
        .map((c) => c.name)
        .toList();
  }

  List<String> _extractPreferredCompanies(UserPreferences? preferences) {
    if (preferences == null) return const [];
    return preferences.allCompanies
        .where((c) => preferences.followedCompanyIds.contains(c.id))
        .map((c) => c.name)
        .toList();
  }

  Future<Map<String, int>> getSearchCounts() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_keySearchCounts);
      if (raw == null || raw.isEmpty) return {};
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return decoded.map((k, v) => MapEntry(k, (v as num).toInt()));
    } catch (_) {
      return {};
    }
  }

  Future<List<Map<String, dynamic>>> getInteractions() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final rawList = prefs.getStringList(_keyInteractions) ?? [];
      return rawList
          .map((item) => jsonDecode(item) as Map<String, dynamic>)
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> recordSearch(String rawQuery, {UserPreferences? preferences}) async {
    final query = rawQuery.trim();
    if (query.length < 2) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final counts = await getSearchCounts();
      counts[query] = (counts[query] ?? 0) + 1;
      await prefs.setString(_keySearchCounts, jsonEncode(counts));

      unawaited(_sendSignalToWorker({
        'signalType': 'search',
        'eventType': 'search',
        'searchQuery': query,
        'preferredCountries': _extractPreferredCountries(preferences),
        'preferredCompanies': _extractPreferredCompanies(preferences),
        'timestamp': DateTime.now().toUtc().toIso8601String(),
      }));
      unawaited(syncToGistIfConfigured(preferences: preferences));
    } catch (_) {}
  }

  Future<void> recordInteraction({
    required Article article,
    required String eventType, // open | read | skip | bookmark | like | dislike
    double dwellTimeSec = 0.0,
    UserPreferences? preferences,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final list = prefs.getStringList(_keyInteractions) ?? [];
      final timestamp = DateTime.now().toUtc().toIso8601String();
      final normalizedDwell = double.parse(dwellTimeSec.toStringAsFixed(2));
      final tags = article.tags.map((t) => t.name).toList();
      final event = {
        'articleId': article.id,
        'title': article.title,
        'summary': article.summary,
        'eventType': eventType,
        'dwellTimeSec': normalizedDwell,
        'timestamp': timestamp,
        'tags': tags,
      };
      list.add(jsonEncode(event));
      // Keep bounded latest 200 interactions
      final trimmed = list.length > 200 ? list.sublist(list.length - 200) : list;
      await prefs.setStringList(_keyInteractions, trimmed);

      unawaited(_sendSignalToWorker({
        'signalType': 'interaction',
        ...event,
        'preferredCountries': _extractPreferredCountries(preferences),
        'preferredCompanies': _extractPreferredCompanies(preferences),
      }));
      unawaited(syncToGistIfConfigured(preferences: preferences));
    } catch (_) {}
  }

  Future<(String, String)> getGistCredentials() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return (
        prefs.getString(_keyGistId) ?? '',
        prefs.getString(_keyGistToken) ?? '',
      );
    } catch (_) {
      return ('', '');
    }
  }

  Future<void> saveGistCredentials({
    required String gistId,
    required String token,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_keyGistId, gistId.trim());
      await prefs.setString(_keyGistToken, token.trim());
    } catch (_) {}
  }

  Future<Map<String, dynamic>> buildSignalsPayload({
    UserPreferences? preferences,
  }) async {
    final counts = await getSearchCounts();
    final interactions = await getInteractions();

    final countries = _extractPreferredCountries(preferences);
    final companies = _extractPreferredCompanies(preferences);

    return {
      'searchCounts': counts,
      'preferredCountries': countries,
      'preferredCompanies': companies,
      'interactions': interactions,
      'updatedAt': DateTime.now().toUtc().toIso8601String(),
    };
  }

  /// Creates a new private GitHub Gist with initial user_signals.json and saves its ID.
  Future<String?> createPrivateGist({
    required String token,
    UserPreferences? preferences,
  }) async {
    final cleanToken = token.trim();
    if (cleanToken.isEmpty) return null;

    try {
      final payload = await buildSignalsPayload(preferences: preferences);
      final resp = await _apiClient.dio.post(
        'https://api.github.com/gists',
        data: {
          'description': 'NewsProvider ML User Signals (Private)',
          'public': false,
          'files': {
            'user_signals.json': {
              'content': const JsonEncoder.withIndent('  ').convert(payload),
            },
          },
        },
        options: Options(
          headers: {
            'Authorization': 'Bearer $cleanToken',
            'Accept': 'application/vnd.github+json',
          },
          sendTimeout: const Duration(seconds: 8),
          receiveTimeout: const Duration(seconds: 8),
        ),
      );
      if (resp.statusCode != null &&
          resp.statusCode! >= 200 &&
          resp.statusCode! < 300 &&
          resp.data is Map<String, dynamic>) {
        final newId = resp.data['id'] as String?;
        if (newId != null && newId.isNotEmpty) {
          await saveGistCredentials(gistId: newId, token: cleanToken);
          return newId;
        }
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  /// Syncs local user_signals.json to a private GitHub Gist if configured by user.
  Future<bool> syncToGistIfConfigured({UserPreferences? preferences}) async {
    final (gistId, token) = await getGistCredentials();
    if (gistId.isEmpty || token.isEmpty) return false;

    try {
      final payload = await buildSignalsPayload(preferences: preferences);
      final resp = await _apiClient.dio.patch(
        'https://api.github.com/gists/$gistId',
        data: {
          'files': {
            'user_signals.json': {
              'content': const JsonEncoder.withIndent('  ').convert(payload),
            },
          },
        },
        options: Options(
          headers: {
            'Authorization': 'Bearer $token',
            'Accept': 'application/vnd.github+json',
          },
          sendTimeout: const Duration(seconds: 6),
          receiveTimeout: const Duration(seconds: 6),
        ),
      );
      return resp.statusCode != null && resp.statusCode! < 300;
    } catch (_) {
      return false;
    }
  }
}

final telemetryServiceProvider = Provider<TelemetryService>((ref) {
  return TelemetryService();
});
