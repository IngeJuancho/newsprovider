import 'package:flutter_test/flutter_test.dart';
import 'package:newsprovider/features/feed/domain/models/entity_tag.dart';
import 'package:newsprovider/features/preferences/domain/models/user_preferences.dart';
import 'package:newsprovider/features/preferences/presentation/providers/preferences_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('UserPreferences & Notifier Tests', () {
    test('Default preferences contain expected default values', () {
      const prefs = UserPreferences();
      expect(prefs.selectedCountryIds, contains('us'));
      expect(prefs.selectedCountryIds, contains('mx'));
      expect(prefs.followedCompanyIds, contains('nvda'));
      expect(prefs.followedCompanyIds, contains('aapl'));
    });

    test('Toggle country adds and removes countries correctly', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final notifier = container.read(preferencesProvider.notifier);

      // Toggle 'jp' (Japan) on
      await notifier.toggleCountry('jp');
      expect(container.read(preferencesProvider).selectedCountryIds, contains('jp'));

      // Toggle 'jp' off
      await notifier.toggleCountry('jp');
      expect(container.read(preferencesProvider).selectedCountryIds, isNot(contains('jp')));
    });

    test('Toggle company adds and removes company properly', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final notifier = container.read(preferencesProvider.notifier);

      // Toggle 'googl' on
      await notifier.toggleCompany('googl');
      expect(container.read(preferencesProvider).followedCompanyIds, contains('googl'));

      // Toggle 'googl' off
      await notifier.toggleCompany('googl');
      expect(container.read(preferencesProvider).followedCompanyIds, isNot(contains('googl')));
    });

    test('Add custom country dynamically adds to allCountries and selectedCountryIds', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final notifier = container.read(preferencesProvider.notifier);

      const customCountry = EntityTag(
        id: 'colombia',
        name: 'Colombia',
        type: EntityType.country,
        icon: '🇨🇴',
      );

      await notifier.addCountry(customCountry);

      final prefs = container.read(preferencesProvider);
      expect(prefs.customCountries, contains(customCountry));
      expect(prefs.allCountries.any((c) => c.id == 'colombia'), isTrue);
      expect(prefs.selectedCountryIds, contains('colombia'));

      // Remove custom country
      await notifier.removeCustomCountry('colombia');
      final updated = container.read(preferencesProvider);
      expect(updated.customCountries.any((c) => c.id == 'colombia'), isFalse);
    });

    test('Add custom company dynamically adds to allCompanies and followedCompanyIds', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final notifier = container.read(preferencesProvider.notifier);

      const customCompany = EntityTag(
        id: 'toyota',
        name: 'Toyota Motor',
        symbol: 'TM',
        type: EntityType.company,
      );

      await notifier.addCompany(customCompany);

      final prefs = container.read(preferencesProvider);
      expect(prefs.customCompanies, contains(customCompany));
      expect(prefs.allCompanies.any((c) => c.id == 'toyota'), isTrue);
      expect(prefs.followedCompanyIds, contains('toyota'));

      // Remove custom company
      await notifier.removeCustomCompany('toyota');
      final updated = container.read(preferencesProvider);
      expect(updated.customCompanies.any((c) => c.id == 'toyota'), isFalse);
    });
  });
}
