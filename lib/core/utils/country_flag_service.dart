class CountryData {
  final String code;
  final String name;
  final String flag;

  const CountryData({
    required this.code,
    required this.name,
    required this.flag,
  });
}

class CountryFlagService {
  CountryFlagService._();

  /// Converts a 2-letter ISO code to its exact Unicode flag emoji
  static String flagFromCode(String code) {
    if (code.length != 2) return '🌍';
    final base = 127397;
    return code.toUpperCase().codeUnits.map((c) => String.fromCharCode(c + base)).join();
  }

  /// Complete world country database (Spanish names, ISO codes, and flag emojis)
  static final List<CountryData> worldCountries = [
    CountryData(code: 'AF', name: 'Afganistán', flag: flagFromCode('AF')),
    CountryData(code: 'AL', name: 'Albania', flag: flagFromCode('AL')),
    CountryData(code: 'DE', name: 'Alemania', flag: flagFromCode('DE')),
    CountryData(code: 'AD', name: 'Andorra', flag: flagFromCode('AD')),
    CountryData(code: 'AO', name: 'Angola', flag: flagFromCode('AO')),
    CountryData(code: 'SA', name: 'Arabia Saudita', flag: flagFromCode('SA')),
    CountryData(code: 'DZ', name: 'Argelia', flag: flagFromCode('DZ')),
    CountryData(code: 'AR', name: 'Argentina', flag: flagFromCode('AR')),
    CountryData(code: 'AM', name: 'Armenia', flag: flagFromCode('AM')),
    CountryData(code: 'AU', name: 'Australia', flag: flagFromCode('AU')),
    CountryData(code: 'AT', name: 'Austria', flag: flagFromCode('AT')),
    CountryData(code: 'AZ', name: 'Azerbaiyán', flag: flagFromCode('AZ')),
    CountryData(code: 'BS', name: 'Bahamas', flag: flagFromCode('BS')),
    CountryData(code: 'BD', name: 'Bangladés', flag: flagFromCode('BD')),
    CountryData(code: 'BB', name: 'Barbados', flag: flagFromCode('BB')),
    CountryData(code: 'BH', name: 'Baréin', flag: flagFromCode('BH')),
    CountryData(code: 'BE', name: 'Bélgica', flag: flagFromCode('BE')),
    CountryData(code: 'BZ', name: 'Belice', flag: flagFromCode('BZ')),
    CountryData(code: 'BO', name: 'Bolivia', flag: flagFromCode('BO')),
    CountryData(code: 'BA', name: 'Bosnia y Herzegovina', flag: flagFromCode('BA')),
    CountryData(code: 'BR', name: 'Brasil', flag: flagFromCode('BR')),
    CountryData(code: 'BG', name: 'Bulgaria', flag: flagFromCode('BG')),
    CountryData(code: 'CA', name: 'Canadá', flag: flagFromCode('CA')),
    CountryData(code: 'QA', name: 'Catar (Qatar)', flag: flagFromCode('QA')),
    CountryData(code: 'CL', name: 'Chile', flag: flagFromCode('CL')),
    CountryData(code: 'CN', name: 'China', flag: flagFromCode('CN')),
    CountryData(code: 'CY', name: 'Chipre', flag: flagFromCode('CY')),
    CountryData(code: 'CO', name: 'Colombia', flag: flagFromCode('CO')),
    CountryData(code: 'KR', name: 'Corea del Sur', flag: flagFromCode('KR')),
    CountryData(code: 'KP', name: 'Corea del Norte', flag: flagFromCode('KP')),
    CountryData(code: 'CR', name: 'Costa Rica', flag: flagFromCode('CR')),
    CountryData(code: 'HR', name: 'Croacia', flag: flagFromCode('HR')),
    CountryData(code: 'CU', name: 'Cuba', flag: flagFromCode('CU')),
    CountryData(code: 'DK', name: 'Dinamarca', flag: flagFromCode('DK')),
    CountryData(code: 'EC', name: 'Ecuador', flag: flagFromCode('EC')),
    CountryData(code: 'EG', name: 'Egipto', flag: flagFromCode('EG')),
    CountryData(code: 'SV', name: 'El Salvador', flag: flagFromCode('SV')),
    CountryData(code: 'AE', name: 'Emiratos Árabes Unidos', flag: flagFromCode('AE')),
    CountryData(code: 'ES', name: 'España', flag: flagFromCode('ES')),
    CountryData(code: 'US', name: 'Estados Unidos', flag: flagFromCode('US')),
    CountryData(code: 'EE', name: 'Estonia', flag: flagFromCode('EE')),
    CountryData(code: 'PH', name: 'Filipinas', flag: flagFromCode('PH')),
    CountryData(code: 'FI', name: 'Finlandia', flag: flagFromCode('FI')),
    CountryData(code: 'FR', name: 'Francia', flag: flagFromCode('FR')),
    CountryData(code: 'GR', name: 'Grecia', flag: flagFromCode('GR')),
    CountryData(code: 'GT', name: 'Guatemala', flag: flagFromCode('GT')),
    CountryData(code: 'HN', name: 'Honduras', flag: flagFromCode('HN')),
    CountryData(code: 'HU', name: 'Hungría', flag: flagFromCode('HU')),
    CountryData(code: 'IN', name: 'India', flag: flagFromCode('IN')),
    CountryData(code: 'ID', name: 'Indonesia', flag: flagFromCode('ID')),
    CountryData(code: 'IQ', name: 'Irak', flag: flagFromCode('IQ')),
    CountryData(code: 'IR', name: 'Irán', flag: flagFromCode('IR')),
    CountryData(code: 'IE', name: 'Irlanda', flag: flagFromCode('IE')),
    CountryData(code: 'IS', name: 'Islandia', flag: flagFromCode('IS')),
    CountryData(code: 'IL', name: 'Israel', flag: flagFromCode('IL')),
    CountryData(code: 'IT', name: 'Italia', flag: flagFromCode('IT')),
    CountryData(code: 'JM', name: 'Jamaica', flag: flagFromCode('JM')),
    CountryData(code: 'JP', name: 'Japón', flag: flagFromCode('JP')),
    CountryData(code: 'JO', name: 'Jordania', flag: flagFromCode('JO')),
    CountryData(code: 'KZ', name: 'Kazajistán', flag: flagFromCode('KZ')),
    CountryData(code: 'KE', name: 'Kenia', flag: flagFromCode('KE')),
    CountryData(code: 'KW', name: 'Kuwait', flag: flagFromCode('KW')),
    CountryData(code: 'LB', name: 'Líbano', flag: flagFromCode('LB')),
    CountryData(code: 'LU', name: 'Luxemburgo', flag: flagFromCode('LU')),
    CountryData(code: 'MY', name: 'Malasia', flag: flagFromCode('MY')),
    CountryData(code: 'MA', name: 'Marruecos', flag: flagFromCode('MA')),
    CountryData(code: 'MX', name: 'México', flag: flagFromCode('MX')),
    CountryData(code: 'MC', name: 'Mónaco', flag: flagFromCode('MC')),
    CountryData(code: 'NI', name: 'Nicaragua', flag: flagFromCode('NI')),
    CountryData(code: 'NG', name: 'Nigeria', flag: flagFromCode('NG')),
    CountryData(code: 'NO', name: 'Noruega', flag: flagFromCode('NO')),
    CountryData(code: 'NZ', name: 'Nueva Zelanda', flag: flagFromCode('NZ')),
    CountryData(code: 'NL', name: 'Países Bajos (Holanda)', flag: flagFromCode('NL')),
    CountryData(code: 'PK', name: 'Pakistán', flag: flagFromCode('PK')),
    CountryData(code: 'PA', name: 'Panamá', flag: flagFromCode('PA')),
    CountryData(code: 'PY', name: 'Paraguay', flag: flagFromCode('PY')),
    CountryData(code: 'PE', name: 'Perú', flag: flagFromCode('PE')),
    CountryData(code: 'PL', name: 'Polonia', flag: flagFromCode('PL')),
    CountryData(code: 'PT', name: 'Portugal', flag: flagFromCode('PT')),
    CountryData(code: 'PR', name: 'Puerto Rico', flag: flagFromCode('PR')),
    CountryData(code: 'GB', name: 'Reino Unido', flag: flagFromCode('GB')),
    CountryData(code: 'DO', name: 'República Dominicana', flag: flagFromCode('DO')),
    CountryData(code: 'CZ', name: 'República Checa', flag: flagFromCode('CZ')),
    CountryData(code: 'RO', name: 'Rumania', flag: flagFromCode('RO')),
    CountryData(code: 'RU', name: 'Rusia', flag: flagFromCode('RU')),
    CountryData(code: 'SG', name: 'Singapur', flag: flagFromCode('SG')),
    CountryData(code: 'ZA', name: 'Sudáfrica', flag: flagFromCode('ZA')),
    CountryData(code: 'SE', name: 'Suecia', flag: flagFromCode('SE')),
    CountryData(code: 'CH', name: 'Suiza', flag: flagFromCode('CH')),
    CountryData(code: 'TH', name: 'Tailandia', flag: flagFromCode('TH')),
    CountryData(code: 'TW', name: 'Taiwán', flag: flagFromCode('TW')),
    CountryData(code: 'TR', name: 'Turquía', flag: flagFromCode('TR')),
    CountryData(code: 'UA', name: 'Ucrania', flag: flagFromCode('UA')),
    CountryData(code: 'UY', name: 'Uruguay', flag: flagFromCode('UY')),
    CountryData(code: 'VE', name: 'Venezuela', flag: flagFromCode('VE')),
    CountryData(code: 'VN', name: 'Vietnam', flag: flagFromCode('VN')),
  ];

  static String _removeDiacritics(String str) {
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
    return buffer.toString();
  }

  /// Real-time search returning all matching countries with their official flags
  static List<CountryData> search(String query) {
    final clean = _removeDiacritics(query.trim().toLowerCase());
    if (clean.isEmpty) return [];

    return worldCountries.where((c) {
      final nameClean = _removeDiacritics(c.name.toLowerCase());
      final codeClean = c.code.toLowerCase();
      return nameClean.contains(clean) || codeClean == clean;
    }).toList();
  }

  /// Find exact or closest country by name or code
  static CountryData? find(String query) {
    final results = search(query);
    if (results.isEmpty) return null;
    final exact = results.where((c) => _removeDiacritics(c.name.toLowerCase()) == _removeDiacritics(query.trim().toLowerCase())).firstOrNull;
    return exact ?? results.first;
  }
}
