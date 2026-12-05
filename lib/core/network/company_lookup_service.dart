import 'package:dio/dio.dart';
import 'package:newsprovider/core/config/backend_config.dart';
import 'package:newsprovider/core/network/api_client.dart';
import 'package:newsprovider/features/feed/domain/models/entity_tag.dart';

class CompanyLookupResult {
  final String symbol;
  final String name;
  final String? exchange;

  const CompanyLookupResult({
    required this.symbol,
    required this.name,
    this.exchange,
  });

  EntityTag toEntityTag() {
    return EntityTag(
      id: symbol.toLowerCase().replaceAll('.', '_').replaceAll('^', ''),
      name: name,
      symbol: symbol,
      type: EntityType.company,
      marketChangePercent: 0.0,
    );
  }
}

class CompanyLookupService {
  final ApiClient _apiClient;

  CompanyLookupService({ApiClient? apiClient}) : _apiClient = apiClient ?? ApiClient();

  /// Curated instant offline catalog of major world companies across industries
  static const List<CompanyLookupResult> offlineCatalog = [
    // Tech & AI
    CompanyLookupResult(symbol: 'NVDA', name: 'Nvidia Corporation', exchange: 'NASDAQ'),
    CompanyLookupResult(symbol: 'AAPL', name: 'Apple Inc.', exchange: 'NASDAQ'),
    CompanyLookupResult(symbol: 'MSFT', name: 'Microsoft Corporation', exchange: 'NASDAQ'),
    CompanyLookupResult(symbol: 'GOOGL', name: 'Alphabet (Google)', exchange: 'NASDAQ'),
    CompanyLookupResult(symbol: 'AMZN', name: 'Amazon.com Inc.', exchange: 'NASDAQ'),
    CompanyLookupResult(symbol: 'META', name: 'Meta Platforms (Facebook)', exchange: 'NASDAQ'),
    CompanyLookupResult(symbol: 'TSLA', name: 'Tesla Inc.', exchange: 'NASDAQ'),
    CompanyLookupResult(symbol: 'INTC', name: 'Intel Corporation', exchange: 'NASDAQ'),
    CompanyLookupResult(symbol: 'AMD', name: 'Advanced Micro Devices', exchange: 'NASDAQ'),
    CompanyLookupResult(symbol: 'TSM', name: 'Taiwan Semiconductor (TSMC)', exchange: 'NYSE'),
    CompanyLookupResult(symbol: 'AVGO', name: 'Broadcom Inc.', exchange: 'NASDAQ'),
    CompanyLookupResult(symbol: 'ASML', name: 'ASML Holding', exchange: 'NASDAQ'),
    CompanyLookupResult(symbol: 'QCOM', name: 'Qualcomm Inc.', exchange: 'NASDAQ'),
    CompanyLookupResult(symbol: 'NFLX', name: 'Netflix Inc.', exchange: 'NASDAQ'),
    CompanyLookupResult(symbol: 'CRM', name: 'Salesforce Inc.', exchange: 'NYSE'),
    CompanyLookupResult(symbol: 'ORCL', name: 'Oracle Corporation', exchange: 'NYSE'),
    CompanyLookupResult(symbol: 'SAP', name: 'SAP SE', exchange: 'NYSE'),
    CompanyLookupResult(symbol: 'SONY', name: 'Sony Group Corporation', exchange: 'NYSE'),
    CompanyLookupResult(symbol: 'NTDOY', name: 'Nintendo Co., Ltd.', exchange: 'OTC'),
    CompanyLookupResult(symbol: 'BABA', name: 'Alibaba Group Holding', exchange: 'NYSE'),

    // Automotive
    CompanyLookupResult(symbol: 'RACE', name: 'Ferrari N.V.', exchange: 'NYSE'),
    CompanyLookupResult(symbol: 'TM', name: 'Toyota Motor Corporation', exchange: 'NYSE'),
    CompanyLookupResult(symbol: 'POAHY', name: 'Porsche Automobil Holding', exchange: 'OTC'),
    CompanyLookupResult(symbol: 'BMWYY', name: 'Bayerische Motoren Werke (BMW)', exchange: 'OTC'),
    CompanyLookupResult(symbol: 'MBGYY', name: 'Mercedes-Benz Group', exchange: 'OTC'),
    CompanyLookupResult(symbol: 'F', name: 'Ford Motor Company', exchange: 'NYSE'),
    CompanyLookupResult(symbol: 'GM', name: 'General Motors', exchange: 'NYSE'),
    CompanyLookupResult(symbol: 'BYDDY', name: 'BYD Company Ltd.', exchange: 'OTC'),

    // Finance & Banking
    CompanyLookupResult(symbol: 'JPM', name: 'JPMorgan Chase & Co.', exchange: 'NYSE'),
    CompanyLookupResult(symbol: 'BRK-B', name: 'Berkshire Hathaway', exchange: 'NYSE'),
    CompanyLookupResult(symbol: 'V', name: 'Visa Inc.', exchange: 'NYSE'),
    CompanyLookupResult(symbol: 'MA', name: 'Mastercard Incorporated', exchange: 'NYSE'),
    CompanyLookupResult(symbol: 'SAN', name: 'Banco Santander', exchange: 'NYSE'),
    CompanyLookupResult(symbol: 'BBVA', name: 'Banco Bilbao Vizcaya Argentaria', exchange: 'NYSE'),
    CompanyLookupResult(symbol: 'BAC', name: 'Bank of America', exchange: 'NYSE'),
    CompanyLookupResult(symbol: 'GS', name: 'Goldman Sachs Group', exchange: 'NYSE'),

    // Latin America & Emerging Giants
    CompanyLookupResult(symbol: 'MELI', name: 'MercadoLibre Inc.', exchange: 'NASDAQ'),
    CompanyLookupResult(symbol: 'NU', name: 'Nu Holdings (Nubank)', exchange: 'NYSE'),
    CompanyLookupResult(symbol: 'BIMBOA.MX', name: 'Grupo Bimbo', exchange: 'BMV'),
    CompanyLookupResult(symbol: 'AMX', name: 'América Móvil (Telcel/Claro)', exchange: 'NYSE'),
    CompanyLookupResult(symbol: 'EC', name: 'Ecopetrol S.A.', exchange: 'NYSE'),
    CompanyLookupResult(symbol: 'PBR', name: 'Petróleo Brasileiro (Petrobras)', exchange: 'NYSE'),
    CompanyLookupResult(symbol: 'VALE', name: 'Vale S.A.', exchange: 'NYSE'),
    CompanyLookupResult(symbol: 'KOF', name: 'Coca-Cola FEMSA', exchange: 'NYSE'),

    // Energy & Commodities
    CompanyLookupResult(symbol: 'XOM', name: 'Exxon Mobil Corporation', exchange: 'NYSE'),
    CompanyLookupResult(symbol: 'CVX', name: 'Chevron Corporation', exchange: 'NYSE'),
    CompanyLookupResult(symbol: 'SHEL', name: 'Shell plc', exchange: 'NYSE'),
    CompanyLookupResult(symbol: 'REP.MC', name: 'Repsol S.A.', exchange: 'BME'),
    CompanyLookupResult(symbol: 'TTE', name: 'TotalEnergies SE', exchange: 'NYSE'),
    CompanyLookupResult(symbol: 'BP', name: 'BP p.l.c.', exchange: 'NYSE'),

    // Consumer, Healthcare & Retail
    CompanyLookupResult(symbol: 'WMT', name: 'Walmart Inc.', exchange: 'NYSE'),
    CompanyLookupResult(symbol: 'COST', name: 'Costco Wholesale Corp.', exchange: 'NASDAQ'),
    CompanyLookupResult(symbol: 'KO', name: 'The Coca-Cola Company', exchange: 'NYSE'),
    CompanyLookupResult(symbol: 'PEP', name: 'PepsiCo Inc.', exchange: 'NASDAQ'),
    CompanyLookupResult(symbol: 'MCD', name: 'McDonald\'s Corporation', exchange: 'NYSE'),
    CompanyLookupResult(symbol: 'NSRGY', name: 'Nestlé S.A.', exchange: 'OTC'),
    CompanyLookupResult(symbol: 'LVMUY', name: 'LVMH Moët Hennessy Louis Vuitton', exchange: 'OTC'),
    CompanyLookupResult(symbol: 'NVO', name: 'Novo Nordisk A/S', exchange: 'NYSE'),
    CompanyLookupResult(symbol: 'JNJ', name: 'Johnson & Johnson', exchange: 'NYSE'),
    CompanyLookupResult(symbol: 'LLY', name: 'Eli Lilly and Company', exchange: 'NYSE'),
    CompanyLookupResult(symbol: 'DIS', name: 'The Walt Disney Company', exchange: 'NYSE'),
    CompanyLookupResult(symbol: 'ITX.MC', name: 'Inditex (Zara)', exchange: 'BME'),
  ];

  /// Search offline catalog immediately
  List<CompanyLookupResult> searchOffline(String query) {
    final clean = query.trim().toLowerCase();
    if (clean.isEmpty) return [];

    return offlineCatalog.where((c) {
      return c.symbol.toLowerCase().contains(clean) ||
          c.name.toLowerCase().contains(clean);
    }).toList();
  }

  /// Live Search querying Yahoo Finance with fallback to offline catalog
  Future<List<CompanyLookupResult>> searchLive(String query) async {
    final clean = query.trim();
    if (clean.isEmpty) return [];

    final offlineMatches = searchOffline(clean);

    try {
      final url = 'https://query2.finance.yahoo.com/v1/finance/search?q=${Uri.encodeComponent(clean)}&quotesCount=8&newsCount=0';
      final response = await _apiClient.dio.get(
        url,
        options: Options(
          responseType: ResponseType.json,
          validateStatus: (status) => status != null && status < 500,
        ),
      );

      if (response.statusCode == 200 && response.data is Map<String, dynamic>) {
        final quotes = response.data['quotes'] as List<dynamic>? ?? [];
        final liveResults = <CompanyLookupResult>[];

        for (final item in quotes) {
          if (item is Map<String, dynamic>) {
            final symbol = item['symbol'] as String?;
            final quoteType = item['quoteType'] as String?;
            final shortName = item['shortname'] as String?;
            final longName = item['longname'] as String?;
            final exch = item['exchDisp'] as String?;

            if (symbol == null || symbol.isEmpty) continue;
            // Focus on public companies and ETFs
            if (quoteType != null && quoteType != 'EQUITY' && quoteType != 'ETF') continue;

            final displayName = (shortName != null && shortName.isNotEmpty)
                ? shortName
                : (longName != null && longName.isNotEmpty ? longName : symbol);

            liveResults.add(CompanyLookupResult(
              symbol: symbol,
              name: displayName,
              exchange: exch,
            ));
          }
        }

        if (liveResults.isNotEmpty) {
          // Merge avoiding symbol duplicates
          final merged = List<CompanyLookupResult>.from(liveResults);
          for (final off in offlineMatches) {
            if (!merged.any((m) => m.symbol.equalsIgnoreCase(off.symbol))) {
              merged.add(off);
            }
          }
          return merged;
        }
      }
    } catch (_) {
      // Graceful fallback to offline catalog on network timeout/offline
    }

    return offlineMatches;
  }

  /// Fetches live daily percent change for a stock ticker via Yahoo Finance chart API.
  Future<double?> fetchLiveChangePercent(String symbol) async {
    final clean = symbol.trim();
    if (clean.isEmpty) return null;
    try {
      final url =
          'https://query1.finance.yahoo.com/v8/finance/chart/${Uri.encodeComponent(clean)}?range=1d&interval=1d';
      final response = await _apiClient.dio.get(
        url,
        options: Options(
          responseType: ResponseType.json,
          receiveTimeout: const Duration(seconds: 5),
          sendTimeout: const Duration(seconds: 5),
          validateStatus: (status) => status != null && status < 500,
        ),
      );

      if (response.statusCode == 200 && response.data is Map<String, dynamic>) {
        final chart = response.data['chart'] as Map<String, dynamic>?;
        final results = chart?['result'] as List<dynamic>?;
        if (results != null && results.isNotEmpty) {
          final meta = results.first['meta'] as Map<String, dynamic>?;
          final price = (meta?['regularMarketPrice'] as num?)?.toDouble();
          final prevClose = (meta?['chartPreviousClose'] as num?)?.toDouble() ??
              (meta?['previousClose'] as num?)?.toDouble();
          if (price != null && prevClose != null && prevClose > 0) {
            return ((price - prevClose) / prevClose) * 100.0;
          }
        }
      }
    } catch (_) {}
    return null;
  }

  /// Fetches live daily percent changes for a list of symbols concurrently.
  Future<Map<String, double>> fetchBatchQuotes(List<String> symbols) async {
    final unique = symbols.where((s) => s.trim().isNotEmpty).toSet().toList();
    if (unique.isEmpty) return {};

    // 1. Try cached Cloudflare Worker quotes proxy first
    if (BackendConfig.isWorkerConfigured) {
      try {
        final joined = unique.map((s) => s.trim().toUpperCase()).join(',');
        final resp = await _apiClient.dio.get<dynamic>(
          '${BackendConfig.workerQuotesUrl}?symbols=${Uri.encodeComponent(joined)}',
          options: Options(
            responseType: ResponseType.json,
            sendTimeout: const Duration(seconds: 4),
            receiveTimeout: const Duration(seconds: 4),
          ),
        );
        final data = resp.data;
        if (data is Map<String, dynamic> && data['quotes'] is Map) {
          final rawQuotes = data['quotes'] as Map;
          final parsed = <String, double>{};
          rawQuotes.forEach((k, v) {
            if (v is num) parsed[k.toString()] = v.toDouble();
          });
          if (parsed.isNotEmpty) return parsed;
        }
      } catch (_) {
        // Fall back to direct Yahoo Finance queries
      }
    }

    // 2. Fallback: direct Yahoo Finance queries
    final entries = await Future.wait(
      unique.map((sym) async {
        final pct = await fetchLiveChangePercent(sym);
        return pct != null ? MapEntry(sym, pct) : null;
      }),
    );

    final result = <String, double>{};
    for (final entry in entries) {
      if (entry != null) {
        result[entry.key] = entry.value;
      }
    }
    return result;
  }
}

extension _StringCompare on String {
  bool equalsIgnoreCase(String other) => toLowerCase() == other.toLowerCase();
}
