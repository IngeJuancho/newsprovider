/// Configuration for Cloudflare Worker API + GitHub Actions fallback backend.
class BackendConfig {
  BackendConfig._();

  /// Base URL of the deployed Cloudflare Worker.
  /// Update after running `npx wrangler deploy` or override with `--dart-define=WORKER_BASE_URL=...`.
  static const String workerBaseUrl = String.fromEnvironment(
    'WORKER_BASE_URL',
    defaultValue: 'https://newsprovider-api.ingejuancho.workers.dev',
  );

  static bool get isWorkerConfigured {
    final trimmed = workerBaseUrl.trim();
    return trimmed.isNotEmpty && !trimmed.contains('YOUR_SUBDOMAIN');
  }

  static String get normalizedWorkerBaseUrl =>
      workerBaseUrl.trim().replaceFirst(RegExp(r'/+$'), '');

  static String get workerFeedUrl => '$normalizedWorkerBaseUrl/api/feed';
  static String get workerSearchUrl => '$normalizedWorkerBaseUrl/api/search';
  static String get workerQuotesUrl => '$normalizedWorkerBaseUrl/api/quotes';
  static String get workerSignalsUrl => '$normalizedWorkerBaseUrl/api/signals';
  static String get workerProfileUrl => '$normalizedWorkerBaseUrl/api/profile';
  static String workerImageProxyUrl(String targetUrl) =>
      '$normalizedWorkerBaseUrl/api/image?url=${Uri.encodeComponent(targetUrl)}';

  /// Fallback static JSON artifacts on GitHub `data` branch.
  static const String feedJsonUrl =
      'https://raw.githubusercontent.com/IngeJuancho/newsprovider/data/data/feed.json';

  static const String userProfileJsonUrl =
      'https://raw.githubusercontent.com/IngeJuancho/newsprovider/data/data/user_profile.json';
}
