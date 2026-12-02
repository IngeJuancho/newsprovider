import '../../domain/models/entity_tag.dart';
import '../../../preferences/domain/models/user_preferences.dart';
import '../../../../core/utils/country_flag_service.dart';
import '../../../../core/network/company_lookup_service.dart';

class EntityDetectionService {
  const EntityDetectionService();

  /// Normalized diacritic-free text helper
  static String _cleanText(String str) {
    const map = {
      'á': 'a', 'à': 'a', 'ä': 'a', 'â': 'a', 'ã': 'a', 'å': 'a',
      'é': 'e', 'è': 'e', 'ë': 'e', 'ê': 'e',
      'í': 'i', 'ì': 'i', 'ï': 'i', 'î': 'i',
      'ó': 'o', 'ò': 'o', 'ö': 'o', 'ô': 'o', 'õ': 'o', 'ø': 'o',
      'ú': 'u', 'ù': 'u', 'ü': 'u', 'û': 'u',
      'ñ': 'n', 'ç': 'c',
      'Á': 'a', 'À': 'a', 'Ä': 'a', 'Â': 'a', 'Ã': 'a', 'Å': 'a',
      'É': 'e', 'È': 'e', 'Ë': 'e', 'Ê': 'e',
      'Í': 'i', 'Ì': 'i', 'Ï': 'i', 'Î': 'i',
      'Ó': 'o', 'Ò': 'o', 'Ö': 'o', 'Ô': 'o', 'Õ': 'o', 'Ø': 'o',
      'Ú': 'u', 'Ù': 'u', 'Ü': 'u', 'Û': 'u',
      'Ñ': 'n', 'Ç': 'c',
    };
    final buffer = StringBuffer();
    for (int i = 0; i < str.length; i++) {
      final char = str[i];
      buffer.write(map[char] ?? char);
    }
    return buffer.toString().toLowerCase();
  }

  List<EntityTag> detectTags({
    required String title,
    required String description,
    String? defaultCategoryId,
    UserPreferences? preferences,
  }) {
    final rawText = '$title $description';
    final text = _cleanText(rawText);
    final detectedTags = <EntityTag>[];
    final detectedIds = <String>{};

    // 1. Detect User Selected / Custom Countries first (highest priority)
    if (preferences != null) {
      for (final country in preferences.allCountries) {
        if (!detectedIds.contains(country.id) && _matchesCountryEntity(country, text)) {
          detectedTags.add(country);
          detectedIds.add(country.id);
        }
      }

      // User Followed / Custom Companies
      for (final company in preferences.allCompanies) {
        if (!detectedIds.contains(company.id) && _matchesCompanyEntity(company, text, rawText)) {
          detectedTags.add(company);
          detectedIds.add(company.id);
        }
      }
    }

    // 2. Detect from Global Country Database (~100 world countries)
    for (final c in CountryFlagService.worldCountries) {
      final id = c.code.toLowerCase();
      if (detectedIds.contains(id)) continue;

      if (_matchesCountryData(c, text)) {
        final tag = EntityTag(
          id: id,
          name: c.name,
          type: EntityType.country,
          icon: c.flag,
        );
        detectedTags.add(tag);
        detectedIds.add(id);
      }
    }

    // 3. Detect from Corporate Catalog (offline catalog)
    for (final comp in CompanyLookupService.offlineCatalog) {
      final tag = comp.toEntityTag();
      if (detectedIds.contains(tag.id)) continue;

      if (_matchesCompanyEntity(tag, text, rawText)) {
        detectedTags.add(tag);
        detectedIds.add(tag.id);
      }
    }

    // 4. Detect Organizations (Fed, FMI, OPEP, BCE, etc.)
    for (final org in UserPreferences.availableOrganizations) {
      if (!detectedIds.contains(org.id) && _matchesOrg(org.id, text)) {
        detectedTags.add(org);
        detectedIds.add(org.id);
      }
    }

    // 5. Detect Categories (Markets, Tech, Geopolitics, Economy, Energy)
    for (final cat in UserPreferences.availableCategories) {
      if (!detectedIds.contains(cat.id) && _matchesCategory(cat.id, text)) {
        detectedTags.add(cat);
        detectedIds.add(cat.id);
      }
    }

    // Fallback: If no category detected, apply default category if provided
    if (!detectedTags.any((t) => t.type == EntityType.category) && defaultCategoryId != null) {
      final defaultCat = UserPreferences.availableCategories
          .cast<EntityTag?>()
          .firstWhere((c) => c?.id == defaultCategoryId, orElse: () => null);
      if (defaultCat != null && !detectedIds.contains(defaultCat.id)) {
        detectedTags.add(defaultCat);
      }
    }

    return detectedTags;
  }

  bool _matchesCountryEntity(EntityTag country, String cleanText) {
    final nameClean = _cleanText(country.name);
    if (cleanText.contains(nameClean)) return true;

    // Check common country aliases
    return _checkCountryAliases(country.id, cleanText);
  }

  bool _matchesCountryData(CountryData country, String cleanText) {
    final nameClean = _cleanText(country.name);
    if (cleanText.contains(nameClean)) return true;

    return _checkCountryAliases(country.code.toLowerCase(), cleanText);
  }

  bool _checkCountryAliases(String code, String text) {
    switch (code) {
      case 'us':
        return text.contains('estados unidos') ||
            text.contains('ee.uu') ||
            text.contains('ee uu') ||
            text.contains('washington') ||
            text.contains('wall street') ||
            text.contains('dolar') ||
            text.contains('united states');
      case 'mx':
        return text.contains('mexico') ||
            text.contains('mexican') ||
            text.contains('banxico') ||
            text.contains('pemex') ||
            text.contains('peso mexicano');
      case 'de':
        return text.contains('alemania') ||
            text.contains('germany') ||
            text.contains('berlin') ||
            text.contains('aleman');
      case 'jp':
        return text.contains('japon') ||
            text.contains('japan') ||
            text.contains('tokio') ||
            text.contains('tokyo') ||
            text.contains('yen');
      case 'cn':
        return text.contains('china') ||
            text.contains('chino') ||
            text.contains('beijing') ||
            text.contains('pekin') ||
            text.contains('yuan');
      case 'gb':
        return text.contains('reino unido') ||
            text.contains('gran bretana') ||
            text.contains('londres') ||
            text.contains('british') ||
            text.contains('uk');
      case 'br':
        return text.contains('brasil') || text.contains('brazil');
      case 'ca':
        return text.contains('canada');
      case 'co':
        return text.contains('colombia') || text.contains('colombian') || text.contains('bogota');
      case 'es':
        return text.contains('espana') || text.contains('spain') || text.contains('madrid') || text.contains('espanol');
      case 'ar':
        return text.contains('argentina') || text.contains('buenos aires') || text.contains('milei') || text.contains('argentin');
      case 'cl':
        return text.contains('chile') || text.contains('chileno') || text.contains('santiago de chile');
      case 'pe':
        return text.contains('peru') || text.contains('peruano') || text.contains('lima');
      case 'fr':
        return text.contains('francia') || text.contains('france') || text.contains('paris') || text.contains('frances');
      case 'it':
        return text.contains('italia') || text.contains('italy') || text.contains('roma') || text.contains('italiano');
      case 'kr':
        return text.contains('corea del sur') || text.contains('korea') || text.contains('seul');
      case 'sa':
        return text.contains('arabia saudita') || text.contains('saudi') || text.contains('riad');
      case 'ae':
        return text.contains('emiratos arabes') || text.contains('dubai') || text.contains('abu dhabi');
      case 'ru':
        return text.contains('rusia') || text.contains('russia') || text.contains('moscu') || text.contains('kremlin');
      case 'in':
        return text.contains('india') || text.contains('nueva delhi') || text.contains('indio');
      default:
        return false;
    }
  }

  bool _matchesCompanyEntity(EntityTag company, String cleanText, String rawText) {
    // 1. Check full company name
    final nameClean = _cleanText(company.name);
    // Ignore generic corporate suffixes for matching
    final coreName = nameClean
        .replaceAll('corporation', '')
        .replaceAll('inc.', '')
        .replaceAll('inc', '')
        .replaceAll('corp.', '')
        .replaceAll('corp', '')
        .replaceAll('n.v.', '')
        .replaceAll('s.a.', '')
        .replaceAll('se', '')
        .replaceAll('group', '')
        .trim();

    if (coreName.length >= 3 && cleanText.contains(coreName)) {
      return true;
    }

    // 2. Check ticker symbol (case-sensitive or standalone word boundary)
    if (company.symbol != null && company.symbol!.isNotEmpty) {
      final sym = company.symbol!.replaceAll('.MX', '').replaceAll('.MC', '');
      if (sym.length >= 3) {
        final symbolWordRegex = RegExp('\\b$sym\\b', caseSensitive: false);
        if (symbolWordRegex.hasMatch(rawText)) return true;
      }
    }

    // 3. Check popular tech/auto brand nicknames
    final id = company.id.toLowerCase();
    switch (id) {
      case 'aapl':
        return cleanText.contains('apple') || cleanText.contains('iphone') || cleanText.contains('ipad');
      case 'nvda':
        return cleanText.contains('nvidia') || cleanText.contains('blackwell') || cleanText.contains('geforce');
      case 'tsla':
        return cleanText.contains('tesla') || cleanText.contains('elon musk') || cleanText.contains('cybertruck');
      case 'msft':
        return cleanText.contains('microsoft') || cleanText.contains('azure') || cleanText.contains('copilot');
      case 'amzn':
        return cleanText.contains('amazon') || cleanText.contains('aws') || cleanText.contains('bezos');
      case 'googl':
        return cleanText.contains('google') || cleanText.contains('alphabet') || cleanText.contains('android') || cleanText.contains('gemini');
      case 'race':
        return cleanText.contains('ferrari') || cleanText.contains('maranello');
      case 'tm':
        return cleanText.contains('toyota') || cleanText.contains('lexus');
      case 'intc':
        return cleanText.contains('intel') || cleanText.contains('pat gelsinger');
      case 'san':
        return cleanText.contains('santander') || cleanText.contains('botin');
      case 'bbva':
        return cleanText.contains('bbva');
      case 'bimboa_mx':
      case 'bimbo':
        return cleanText.contains('grupo bimbo') || cleanText.contains('pan bimbo');
      case 'ec':
        return cleanText.contains('ecopetrol');
      case 'pbr':
        return cleanText.contains('petrobras');
      case 'meli':
        return cleanText.contains('mercadolibre') || cleanText.contains('mercado libre');
      case 'nu':
        return cleanText.contains('nubank') || cleanText.contains('nu holdings');
      default:
        return false;
    }
  }

  bool _matchesOrg(String id, String text) {
    switch (id) {
      case 'fed':
        return text.contains('reserva federal') ||
            text.contains('federal reserve') ||
            text.contains('jerome powell') ||
            text.contains('fomc') ||
            text.contains('la fed');
      case 'imf':
        return text.contains('fondo monetario') || text.contains('fmi') || text.contains('imf');
      case 'opec':
        return text.contains('opep') ||
            text.contains('opec') ||
            text.contains('petroleo crudo') ||
            text.contains('barril de petroleo') ||
            text.contains('brent');
      case 'ecb':
        return text.contains('banco central europeo') ||
            text.contains('bce') ||
            text.contains('ecb') ||
            text.contains('christine lagarde');
      default:
        return false;
    }
  }

  bool _matchesCategory(String id, String text) {
    switch (id) {
      case 'markets':
        return text.contains('bolsa') ||
            text.contains('mercados') ||
            text.contains('acciones') ||
            text.contains('nasdaq') ||
            text.contains('s&p') ||
            text.contains('dow jones') ||
            text.contains('bursatil') ||
            text.contains('bonos') ||
            text.contains('renta variable');
      case 'geopolitics':
        return text.contains('gobierno') ||
            text.contains('presidente') ||
            text.contains('geopolitica') ||
            text.contains('tratado') ||
            text.contains('guerra') ||
            text.contains('diplomacia') ||
            text.contains('ministro') ||
            text.contains('parlamento') ||
            text.contains('elecciones');
      case 'economy':
        return text.contains('inflacion') ||
            text.contains('tasas de interes') ||
            text.contains('pib') ||
            text.contains('crecimiento economico') ||
            text.contains('desempleo') ||
            text.contains('macroeconomia') ||
            text.contains('recesion');
      case 'tech':
        return text.contains('tecnologia') ||
            text.contains('inteligencia artificial') ||
            text.contains('ia') ||
            text.contains('semiconductores') ||
            text.contains('chips') ||
            text.contains('software') ||
            text.contains('ciberseguridad');
      case 'energy':
        return text.contains('energia') ||
            text.contains('petroleo') ||
            text.contains('gas natural') ||
            text.contains('renovables') ||
            text.contains('electrica') ||
            text.contains('solar');
      default:
        return false;
    }
  }
}
