import 'package:flutter_test/flutter_test.dart';
import 'package:newsprovider/core/utils/country_flag_service.dart';
import 'package:newsprovider/core/network/company_lookup_service.dart';

void main() {
  group('CountryFlagService Tests', () {
    test('Calculates Unicode flag emojis correctly from ISO code', () {
      expect(CountryFlagService.flagFromCode('MX'), equals('🇲🇽'));
      expect(CountryFlagService.flagFromCode('DE'), equals('🇩🇪'));
      expect(CountryFlagService.flagFromCode('ES'), equals('🇪🇸'));
      expect(CountryFlagService.flagFromCode('CO'), equals('🇨🇴'));
      expect(CountryFlagService.flagFromCode('US'), equals('🇺🇸'));
      expect(CountryFlagService.flagFromCode('JP'), equals('🇯🇵'));
    });

    test('Searches countries ignoring accents and case sensitivity', () {
      final resultsMexico = CountryFlagService.search('mexico');
      expect(resultsMexico.isNotEmpty, isTrue);
      expect(resultsMexico.first.name, equals('México'));
      expect(resultsMexico.first.flag, equals('🇲🇽'));
      expect(resultsMexico.first.code, equals('MX'));

      final resultsSpain = CountryFlagService.search('espana');
      expect(resultsSpain.isNotEmpty, isTrue);
      expect(resultsSpain.first.name, equals('España'));
      expect(resultsSpain.first.flag, equals('🇪🇸'));

      final resultsColombia = CountryFlagService.search('colombia');
      expect(resultsColombia.isNotEmpty, isTrue);
      expect(resultsColombia.first.name, equals('Colombia'));
      expect(resultsColombia.first.flag, equals('🇨🇴'));

      final resultsGermany = CountryFlagService.search('alemania');
      expect(resultsGermany.isNotEmpty, isTrue);
      expect(resultsGermany.first.name, equals('Alemania'));
      expect(resultsGermany.first.flag, equals('🇩🇪'));
    });

    test('Find exact or best matching country', () {
      final country = CountryFlagService.find('Francia');
      expect(country, isNotNull);
      expect(country!.code, equals('FR'));
      expect(country.flag, equals('🇫🇷'));
    });
  });

  group('CompanyLookupService Tests', () {
    final service = CompanyLookupService();

    test('Searches offline catalog instantly by name or ticker', () {
      final ferrari = service.searchOffline('ferrari');
      expect(ferrari.isNotEmpty, isTrue);
      expect(ferrari.first.symbol, equals('RACE'));
      expect(ferrari.first.name, contains('Ferrari'));

      final toyota = service.searchOffline('toyota');
      expect(toyota.isNotEmpty, isTrue);
      expect(toyota.first.symbol, equals('TM'));

      final apple = service.searchOffline('AAPL');
      expect(apple.isNotEmpty, isTrue);
      expect(apple.first.name, contains('Apple'));

      final bimbo = service.searchOffline('bimbo');
      expect(bimbo.isNotEmpty, isTrue);
      expect(bimbo.first.symbol, equals('BIMBOA.MX'));
    });

    test('Transforms CompanyLookupResult into EntityTag correctly', () {
      const result = CompanyLookupResult(
        symbol: 'RACE',
        name: 'Ferrari N.V.',
        exchange: 'NYSE',
      );
      final tag = result.toEntityTag();
      expect(tag.id, equals('race'));
      expect(tag.symbol, equals('RACE'));
      expect(tag.name, equals('Ferrari N.V.'));
    });
  });
}
