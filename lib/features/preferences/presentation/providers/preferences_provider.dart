import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:newsprovider/core/services/telemetry_service.dart';
import 'package:newsprovider/features/feed/domain/models/entity_tag.dart';
import '../../domain/models/user_preferences.dart';

class PreferencesNotifier extends Notifier<UserPreferences> {
  static const _keyCountries = 'pref_countries';
  static const _keyCompanies = 'pref_companies';
  static const _keyOrganizations = 'pref_organizations';
  static const _keyCategories = 'pref_categories';
  static const _keyCustomCountries = 'pref_custom_countries';
  static const _keyCustomCompanies = 'pref_custom_companies';
  static const _keyPreferredLanguage = 'pref_preferred_language';
  static const _keyThemeMode = 'pref_theme_mode';

  @override
  UserPreferences build() {
    _loadPreferences();
    return const UserPreferences();
  }

  Future<void> _loadPreferences() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final countries = prefs.getStringList(_keyCountries)?.toSet();
      final companies = prefs.getStringList(_keyCompanies)?.toSet();
      final orgs = prefs.getStringList(_keyOrganizations)?.toSet();
      final categories = prefs.getStringList(_keyCategories)?.toSet();

      final customCountriesJson = prefs.getStringList(_keyCustomCountries) ?? [];
      final customCountries = customCountriesJson
          .map((item) => EntityTag.fromJson(jsonDecode(item) as Map<String, dynamic>))
          .toList();

      final customCompaniesJson = prefs.getStringList(_keyCustomCompanies) ?? [];
      final customCompanies = customCompaniesJson
          .map((item) => EntityTag.fromJson(jsonDecode(item) as Map<String, dynamic>))
          .toList();
      final preferredLang = prefs.getString(_keyPreferredLanguage) ?? 'es';
      final themeMode = prefs.getString(_keyThemeMode) ?? 'system';

      state = state.copyWith(
        selectedCountryIds: countries,
        followedCompanyIds: companies,
        followedOrganizationIds: orgs,
        selectedCategoryIds: categories,
        customCountries: customCountries,
        customCompanies: customCompanies,
        preferredLanguage: preferredLang,
        themeMode: themeMode,
      );
    } catch (_) {
      // Fallback to defaults
    }
  }

  Future<void> _syncPreferencesToGist() async {
    try {
      await ref
          .read(telemetryServiceProvider)
          .syncToGistIfConfigured(preferences: state);
    } catch (_) {}
  }

  Future<void> toggleCountry(String countryId) async {
    final updated = Set<String>.from(state.selectedCountryIds);
    if (updated.contains(countryId)) {
      if (updated.length > 1) updated.remove(countryId); // Keep at least one
    } else {
      updated.add(countryId);
    }
    state = state.copyWith(selectedCountryIds: updated);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_keyCountries, updated.toList());
    _syncPreferencesToGist();
  }

  Future<void> addCountry(EntityTag country) async {
    final customList = List<EntityTag>.from(state.customCountries);
    if (!customList.any((c) => c.id == country.id) &&
        !UserPreferences.availableCountries.any((c) => c.id == country.id)) {
      customList.add(country);
    }

    final selected = Set<String>.from(state.selectedCountryIds)..add(country.id);

    state = state.copyWith(
      customCountries: customList,
      selectedCountryIds: selected,
    );

    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
      _keyCustomCountries,
      customList.map((c) => jsonEncode(c.toJson())).toList(),
    );
    await prefs.setStringList(_keyCountries, selected.toList());
    _syncPreferencesToGist();
  }

  Future<void> removeCustomCountry(String countryId) async {
    final customList = state.customCountries.where((c) => c.id != countryId).toList();
    final selected = Set<String>.from(state.selectedCountryIds)..remove(countryId);

    state = state.copyWith(
      customCountries: customList,
      selectedCountryIds: selected,
    );

    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
      _keyCustomCountries,
      customList.map((c) => jsonEncode(c.toJson())).toList(),
    );
    await prefs.setStringList(_keyCountries, selected.toList());
    _syncPreferencesToGist();
  }

  Future<void> toggleCompany(String companyId) async {
    final updated = Set<String>.from(state.followedCompanyIds);
    if (updated.contains(companyId)) {
      if (updated.length > 1) updated.remove(companyId);
    } else {
      updated.add(companyId);
    }
    state = state.copyWith(followedCompanyIds: updated);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_keyCompanies, updated.toList());
    _syncPreferencesToGist();
  }

  Future<void> addCompany(EntityTag company) async {
    final customList = List<EntityTag>.from(state.customCompanies);
    if (!customList.any((c) => c.id == company.id) &&
        !UserPreferences.availableCompanies.any((c) => c.id == company.id)) {
      customList.add(company);
    }

    final followed = Set<String>.from(state.followedCompanyIds)..add(company.id);

    state = state.copyWith(
      customCompanies: customList,
      followedCompanyIds: followed,
    );

    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
      _keyCustomCompanies,
      customList.map((c) => jsonEncode(c.toJson())).toList(),
    );
    await prefs.setStringList(_keyCompanies, followed.toList());
    _syncPreferencesToGist();
  }

  Future<void> removeCustomCompany(String companyId) async {
    final customList = state.customCompanies.where((c) => c.id != companyId).toList();
    final followed = Set<String>.from(state.followedCompanyIds)..remove(companyId);

    state = state.copyWith(
      customCompanies: customList,
      followedCompanyIds: followed,
    );

    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
      _keyCustomCompanies,
      customList.map((c) => jsonEncode(c.toJson())).toList(),
    );
    await prefs.setStringList(_keyCompanies, followed.toList());
    _syncPreferencesToGist();
  }

  Future<void> toggleOrganization(String orgId) async {
    final updated = Set<String>.from(state.followedOrganizationIds);
    if (updated.contains(orgId)) {
      updated.remove(orgId);
    } else {
      updated.add(orgId);
    }
    state = state.copyWith(followedOrganizationIds: updated);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_keyOrganizations, updated.toList());
  }

  Future<void> toggleCategory(String categoryId) async {
    final updated = Set<String>.from(state.selectedCategoryIds);
    if (updated.contains(categoryId)) {
      if (updated.length > 1) updated.remove(categoryId);
    } else {
      updated.add(categoryId);
    }
    state = state.copyWith(selectedCategoryIds: updated);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_keyCategories, updated.toList());
  }

  Future<void> setPreferredLanguage(String languageCode) async {
    state = state.copyWith(preferredLanguage: languageCode);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyPreferredLanguage, languageCode);
  }

  Future<void> setThemeMode(String mode) async {
    state = state.copyWith(themeMode: mode);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyThemeMode, mode);
  }
}

final preferencesProvider = NotifierProvider<PreferencesNotifier, UserPreferences>(() {
  return PreferencesNotifier();
});
