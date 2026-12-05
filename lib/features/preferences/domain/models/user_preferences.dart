import 'package:flutter/foundation.dart';
import 'package:newsprovider/features/feed/domain/models/entity_tag.dart';

@immutable
class UserPreferences {
  final Set<String> selectedCountryIds;
  final Set<String> followedCompanyIds;
  final Set<String> followedOrganizationIds;
  final Set<String> selectedCategoryIds;
  final List<EntityTag> customCountries;
  final List<EntityTag> customCompanies;
  final String preferredLanguage; // 'es', 'en', 'pt', 'fr', 'de'
  final String themeMode; // 'system', 'light', 'dark'

  const UserPreferences({
    this.selectedCountryIds = const {'us', 'mx', 'de'},
    this.followedCompanyIds = const {'nvda', 'aapl', 'tsla', 'msft'},
    this.followedOrganizationIds = const {'fed', 'imf', 'opec'},
    this.selectedCategoryIds = const {'markets', 'geopolitics', 'economy', 'tech'},
    this.customCountries = const [],
    this.customCompanies = const [],
    this.preferredLanguage = 'es',
    this.themeMode = 'system',
  });

  static const Map<String, String> supportedLanguages = {
    'es': '🇪🇸 Español',
    'en': '🇺🇸 English',
    'pt': '🇧🇷 Português',
    'fr': '🇫🇷 Français',
    'de': '🇩🇪 Deutsch',
  };

  UserPreferences copyWith({
    Set<String>? selectedCountryIds,
    Set<String>? followedCompanyIds,
    Set<String>? followedOrganizationIds,
    Set<String>? selectedCategoryIds,
    List<EntityTag>? customCountries,
    List<EntityTag>? customCompanies,
    String? preferredLanguage,
    String? themeMode,
  }) {
    return UserPreferences(
      selectedCountryIds: selectedCountryIds ?? this.selectedCountryIds,
      followedCompanyIds: followedCompanyIds ?? this.followedCompanyIds,
      followedOrganizationIds: followedOrganizationIds ?? this.followedOrganizationIds,
      selectedCategoryIds: selectedCategoryIds ?? this.selectedCategoryIds,
      customCountries: customCountries ?? this.customCountries,
      customCompanies: customCompanies ?? this.customCompanies,
      preferredLanguage: preferredLanguage ?? this.preferredLanguage,
      themeMode: themeMode ?? this.themeMode,
    );
  }

  /// Returns all available countries (defaults + user added custom countries)
  List<EntityTag> get allCountries {
    final list = List<EntityTag>.from(availableCountries);
    for (final custom in customCountries) {
      if (!list.any((c) => c.id == custom.id)) {
        list.add(custom);
      }
    }
    return list;
  }

  /// Returns all available companies (defaults + user added custom companies)
  List<EntityTag> get allCompanies {
    final list = List<EntityTag>.from(availableCompanies);
    for (final custom in customCompanies) {
      if (!list.any((c) => c.id == custom.id)) {
        list.add(custom);
      }
    }
    return list;
  }

  // Pre-configured default catalog of available options
  static const List<EntityTag> availableCountries = [
    EntityTag(id: 'us', name: 'Estados Unidos', type: EntityType.country, icon: '🇺🇸'),
    EntityTag(id: 'mx', name: 'México', type: EntityType.country, icon: '🇲🇽'),
    EntityTag(id: 'de', name: 'Alemania', type: EntityType.country, icon: '🇩🇪'),
    EntityTag(id: 'jp', name: 'Japón', type: EntityType.country, icon: '🇯🇵'),
    EntityTag(id: 'cn', name: 'China', type: EntityType.country, icon: '🇨🇳'),
    EntityTag(id: 'gb', name: 'Reino Unido', type: EntityType.country, icon: '🇬🇧'),
    EntityTag(id: 'br', name: 'Brasil', type: EntityType.country, icon: '🇧🇷'),
    EntityTag(id: 'ca', name: 'Canadá', type: EntityType.country, icon: '🇨🇦'),
  ];

  /// Rich world catalog for search and autocomplete suggestions
  static const List<EntityTag> worldCatalogCountries = [
    EntityTag(id: 'es', name: 'España', type: EntityType.country, icon: '🇪🇸'),
    EntityTag(id: 'fr', name: 'Francia', type: EntityType.country, icon: '🇫🇷'),
    EntityTag(id: 'it', name: 'Italia', type: EntityType.country, icon: '🇮🇹'),
    EntityTag(id: 'ar', name: 'Argentina', type: EntityType.country, icon: '🇦🇷'),
    EntityTag(id: 'co', name: 'Colombia', type: EntityType.country, icon: '🇨🇴'),
    EntityTag(id: 'cl', name: 'Chile', type: EntityType.country, icon: '🇨🇱'),
    EntityTag(id: 'pe', name: 'Perú', type: EntityType.country, icon: '🇵🇪'),
    EntityTag(id: 'in', name: 'India', type: EntityType.country, icon: '🇮🇳'),
    EntityTag(id: 'kr', name: 'Corea del Sur', type: EntityType.country, icon: '🇰🇷'),
    EntityTag(id: 'sa', name: 'Arabia Saudita', type: EntityType.country, icon: '🇸🇦'),
    EntityTag(id: 'ch', name: 'Suiza', type: EntityType.country, icon: '🇨🇭'),
    EntityTag(id: 'nl', name: 'Países Bajos', type: EntityType.country, icon: '🇳🇱'),
    EntityTag(id: 'au', name: 'Australia', type: EntityType.country, icon: '🇦🇺'),
    EntityTag(id: 'ae', name: 'Emiratos Árabes', type: EntityType.country, icon: '🇦🇪'),
    EntityTag(id: 'il', name: 'Israel', type: EntityType.country, icon: '🇮🇱'),
    EntityTag(id: 'za', name: 'Sudáfrica', type: EntityType.country, icon: '🇿🇦'),
    EntityTag(id: 'se', name: 'Suecia', type: EntityType.country, icon: '🇸🇪'),
    EntityTag(id: 'no', name: 'Noruega', type: EntityType.country, icon: '🇳🇴'),
    EntityTag(id: 'sg', name: 'Singapur', type: EntityType.country, icon: '🇸🇬'),
    EntityTag(id: 'uy', name: 'Uruguay', type: EntityType.country, icon: '🇺🇾'),
  ];

  static const List<EntityTag> availableCompanies = [
    EntityTag(id: 'nvda', name: 'Nvidia Corp.', symbol: 'NVDA', type: EntityType.company, marketChangePercent: 3.42),
    EntityTag(id: 'aapl', name: 'Apple Inc.', symbol: 'AAPL', type: EntityType.company, marketChangePercent: -0.68),
    EntityTag(id: 'tsla', name: 'Tesla Inc.', symbol: 'TSLA', type: EntityType.company, marketChangePercent: 5.15),
    EntityTag(id: 'msft', name: 'Microsoft Corp.', symbol: 'MSFT', type: EntityType.company, marketChangePercent: 1.12),
    EntityTag(id: 'amzn', name: 'Amazon.com', symbol: 'AMZN', type: EntityType.company, marketChangePercent: 0.85),
    EntityTag(id: 'googl', name: 'Alphabet Google', symbol: 'GOOGL', type: EntityType.company, marketChangePercent: -1.24),
  ];

  /// Rich company catalog for suggestions
  static const List<EntityTag> worldCatalogCompanies = [
    EntityTag(id: 'meta', name: 'Meta Platforms', symbol: 'META', type: EntityType.company, marketChangePercent: 2.10),
    EntityTag(id: 'tm', name: 'Toyota Motor', symbol: 'TM', type: EntityType.company, marketChangePercent: 0.45),
    EntityTag(id: 'intc', name: 'Intel Corp.', symbol: 'INTC', type: EntityType.company, marketChangePercent: -1.80),
    EntityTag(id: 'amd', name: 'Advanced Micro Devices', symbol: 'AMD', type: EntityType.company, marketChangePercent: 3.15),
    EntityTag(id: 'race', name: 'Ferrari N.V.', symbol: 'RACE', type: EntityType.company, marketChangePercent: 1.65),
    EntityTag(id: 'nflx', name: 'Netflix Inc.', symbol: 'NFLX', type: EntityType.company, marketChangePercent: 0.90),
    EntityTag(id: 'tsm', name: 'TSMC Semiconductors', symbol: 'TSM', type: EntityType.company, marketChangePercent: 2.75),
    EntityTag(id: 'san', name: 'Banco Santander', symbol: 'SAN', type: EntityType.company, marketChangePercent: 0.30),
    EntityTag(id: 'bbva', name: 'BBVA', symbol: 'BBVA', type: EntityType.company, marketChangePercent: 0.55),
    EntityTag(id: 'baba', name: 'Alibaba Group', symbol: 'BABA', type: EntityType.company, marketChangePercent: -0.75),
    EntityTag(id: 'sony', name: 'Sony Group', symbol: 'SONY', type: EntityType.company, marketChangePercent: 1.05),
  ];

  static const List<EntityTag> availableOrganizations = [
    EntityTag(id: 'fed', name: 'Reserva Federal (Fed)', type: EntityType.organization, icon: '🏛️'),
    EntityTag(id: 'imf', name: 'Fondo Monetario Internacional (FMI)', type: EntityType.organization, icon: '🌐'),
    EntityTag(id: 'opec', name: 'OPEP (Petróleo)', type: EntityType.organization, icon: '🛢️'),
    EntityTag(id: 'ecb', name: 'Banco Central Europeo (BCE)', type: EntityType.organization, icon: '💶'),
  ];

  static const List<EntityTag> availableCategories = [
    EntityTag(id: 'markets', name: 'Bolsa y Mercados', type: EntityType.category, icon: '📈'),
    EntityTag(id: 'geopolitics', name: 'Geopolítica y Gobierno', type: EntityType.category, icon: '🌍'),
    EntityTag(id: 'economy', name: 'Macroeconomía e Inflación', type: EntityType.category, icon: '📊'),
    EntityTag(id: 'tech', name: 'Tecnología e IA', type: EntityType.category, icon: '⚡'),
    EntityTag(id: 'energy', name: 'Energía y Petróleo', type: EntityType.category, icon: '🔋'),
  ];
}
