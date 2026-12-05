import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:newsprovider/core/network/company_lookup_service.dart';
import 'package:newsprovider/core/services/seen_articles_service.dart';
import 'package:newsprovider/core/services/telemetry_service.dart';
import 'package:newsprovider/core/utils/country_flag_service.dart';
import 'package:newsprovider/features/feed/domain/models/entity_tag.dart';
import 'package:newsprovider/features/preferences/domain/models/user_preferences.dart';
import 'package:newsprovider/features/preferences/presentation/providers/preferences_provider.dart';
import 'package:newsprovider/features/feed/presentation/providers/feed_providers.dart';
import 'package:newsprovider/core/theme/app_colors.dart';
import 'package:newsprovider/core/theme/app_typography.dart';

class PreferencesScreen extends ConsumerStatefulWidget {
  const PreferencesScreen({super.key});

  @override
  ConsumerState<PreferencesScreen> createState() => _PreferencesScreenState();
}

class _PreferencesScreenState extends ConsumerState<PreferencesScreen> {
  final TextEditingController _countryController = TextEditingController();
  final TextEditingController _companyController = TextEditingController();
  final TextEditingController _gistIdController = TextEditingController();
  final TextEditingController _gistTokenController = TextEditingController();

  final CompanyLookupService _companyLookupService = CompanyLookupService();

  String _countrySearchQuery = '';
  String _companySearchQuery = '';

  List<CountryData> _countrySuggestions = [];
  List<CompanyLookupResult> _companySuggestions = [];
  bool _isLoadingCompanies = false;
  Timer? _companyDebounce;

  @override
  void initState() {
    super.initState();
    _loadGistSettings();
  }

  Future<void> _loadGistSettings() async {
    final (gistId, token) =
        await ref.read(telemetryServiceProvider).getGistCredentials();
    if (!mounted) return;
    _gistIdController.text = gistId;
    _gistTokenController.text = token;
  }

  @override
  void dispose() {
    _countryController.dispose();
    _companyController.dispose();
    _gistIdController.dispose();
    _gistTokenController.dispose();
    _companyDebounce?.cancel();
    super.dispose();
  }

  void _onCountryQueryChanged(String val) {
    setState(() {
      _countrySearchQuery = val;
      _countrySuggestions = val.trim().isEmpty ? [] : CountryFlagService.search(val);
    });
  }

  void _onCompanyQueryChanged(String val) {
    setState(() => _companySearchQuery = val);
    _companyDebounce?.cancel();

    if (val.trim().isEmpty) {
      setState(() {
        _companySuggestions = [];
        _isLoadingCompanies = false;
      });
      return;
    }

    // Immediate offline search
    final offlineMatches = _companyLookupService.searchOffline(val);
    setState(() {
      _companySuggestions = offlineMatches;
      _isLoadingCompanies = true;
    });

    // Debounced live API search
    _companyDebounce = Timer(const Duration(milliseconds: 350), () async {
      final liveResults = await _companyLookupService.searchLive(val);
      if (mounted && _companySearchQuery == val) {
        setState(() {
          _companySuggestions = liveResults;
          _isLoadingCompanies = false;
        });
      }
    });
  }

  void _onAddCountryFromData(CountryData country) async {
    final countryTag = EntityTag(
      id: country.code.toLowerCase(),
      name: country.name,
      type: EntityType.country,
      icon: country.flag,
    );

    final notifier = ref.read(preferencesProvider.notifier);
    await notifier.addCountry(countryTag);
    ref.invalidate(feedArticlesProvider);

    _countryController.clear();
    setState(() {
      _countrySearchQuery = '';
      _countrySuggestions = [];
    });

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${country.flag} ${country.name} agregado a tus intereses'),
          duration: const Duration(seconds: 2),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  void _onAddCountry(String rawName) async {
    final name = rawName.trim();
    if (name.isEmpty) return;

    // Check in CountryFlagService first
    final found = CountryFlagService.find(name);
    if (found != null) {
      _onAddCountryFromData(found);
      return;
    }

    // Fallback if not found in list (e.g. ISO code typed directly)
    final flag = name.length == 2 ? CountryFlagService.flagFromCode(name) : '🌍';
    final countryTag = EntityTag(
      id: name.toLowerCase().replaceAll(' ', '_'),
      name: name[0].toUpperCase() + (name.length > 1 ? name.substring(1) : ''),
      type: EntityType.country,
      icon: flag,
    );

    final notifier = ref.read(preferencesProvider.notifier);
    await notifier.addCountry(countryTag);
    ref.invalidate(feedArticlesProvider);

    _countryController.clear();
    setState(() {
      _countrySearchQuery = '';
      _countrySuggestions = [];
    });

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${countryTag.icon ?? "🌍"} ${countryTag.name} agregado a tus intereses'),
          duration: const Duration(seconds: 2),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  void _onAddCompanyFromResult(CompanyLookupResult result) async {
    final tag = result.toEntityTag();

    final notifier = ref.read(preferencesProvider.notifier);
    await notifier.addCompany(tag);
    ref.invalidate(feedArticlesProvider);

    _companyController.clear();
    setState(() {
      _companySearchQuery = '';
      _companySuggestions = [];
    });

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${tag.name} (${tag.symbol ?? ""}) agregada a tus empresas seguidas'),
          duration: const Duration(seconds: 2),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  void _onAddCompany(String rawName) async {
    final name = rawName.trim();
    if (name.isEmpty) return;

    // If there is an active top suggestion, pick that
    if (_companySuggestions.isNotEmpty) {
      _onAddCompanyFromResult(_companySuggestions.first);
      return;
    }

    // Try finding in offline catalog
    final offline = _companyLookupService.searchOffline(name);
    if (offline.isNotEmpty) {
      _onAddCompanyFromResult(offline.first);
      return;
    }

    final symbol = name.length <= 5 ? name.toUpperCase() : null;
    final companyTag = EntityTag(
      id: name.toLowerCase().replaceAll(' ', '_'),
      name: name[0].toUpperCase() + (name.length > 1 ? name.substring(1) : ''),
      symbol: symbol,
      type: EntityType.company,
      marketChangePercent: 0.0,
    );

    final notifier = ref.read(preferencesProvider.notifier);
    await notifier.addCompany(companyTag);
    ref.invalidate(feedArticlesProvider);

    _companyController.clear();
    setState(() {
      _companySearchQuery = '';
      _companySuggestions = [];
    });

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${companyTag.name} agregada a tus empresas seguidas'),
          duration: const Duration(seconds: 2),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final preferences = ref.watch(preferencesProvider);
    final notifier = ref.read(preferencesProvider.notifier);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Preferencias de Feed'),
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        children: [
          // Informational Card
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: isDark ? AppColors.darkSurface : const Color(0xFFF1F5F9),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                width: 1,
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.auto_awesome, color: AppColors.primaryBlue, size: 24),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Feed Personalizado Global',
                        style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Busca y añade cualquier país del mundo con su bandera oficial o cualquier empresa global con su ticker bursátil. Las noticias se priorizarán automáticamente.',
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // Section 1: Countries
          _buildSectionHeader(
            context,
            icon: Icons.public,
            title: 'Países de Interés',
            subtitle: 'Buscador global de países con banderas y códigos oficiales',
          ),
          const SizedBox(height: 12),

          // Search & Add Bar for Countries
          _buildSearchAndAddBar(
            controller: _countryController,
            hintText: 'Buscar país (ej. Colombia, España, Japón, Alemania...)',
            onChanged: _onCountryQueryChanged,
            onAdd: () => _onAddCountry(_countryController.text),
            isDark: isDark,
          ),

          // Real-time Suggestions for Countries
          if (_countrySearchQuery.isNotEmpty)
            _buildCountrySuggestionsCard(isDark, preferences),

          const SizedBox(height: 12),

          // Country Chips List
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: preferences.allCountries.map((country) {
              final isSelected = preferences.selectedCountryIds.contains(country.id);
              final isCustom = preferences.customCountries.any((c) => c.id == country.id);

              return FilterChip(
                selected: isSelected,
                showCheckmark: false,
                avatar: Text(country.icon ?? '🌍', style: const TextStyle(fontSize: 14)),
                label: Text(country.name),
                labelStyle: TextStyle(
                  fontSize: 12,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  color: isSelected
                      ? Colors.white
                      : (isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary),
                ),
                backgroundColor: isDark ? AppColors.darkCard : Colors.white,
                selectedColor: AppColors.primaryBlue,
                side: BorderSide(
                  color: isSelected
                      ? AppColors.primaryBlue
                      : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
                  width: 1,
                ),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                onSelected: (_) async {
                  await notifier.toggleCountry(country.id);
                  ref.invalidate(feedArticlesProvider);
                },
                deleteIcon: isCustom ? const Icon(Icons.close, size: 14) : null,
                onDeleted: isCustom
                    ? () async {
                        await notifier.removeCustomCountry(country.id);
                        ref.invalidate(feedArticlesProvider);
                      }
                    : null,
              );
            }).toList(),
          ),
          const SizedBox(height: 28),

          // Section 2: Companies
          _buildSectionHeader(
            context,
            icon: Icons.business_outlined,
            title: 'Empresas y Tickers Bursátiles',
            subtitle: 'Buscador en tiempo real de empresas y acciones mundiales',
          ),
          const SizedBox(height: 12),

          // Search & Add Bar for Companies
          _buildSearchAndAddBar(
            controller: _companyController,
            hintText: 'Buscar empresa o ticker (ej. Ferrari, Toyota, Intel...)',
            onChanged: _onCompanyQueryChanged,
            onAdd: () => _onAddCompany(_companyController.text),
            isDark: isDark,
            isLoading: _isLoadingCompanies,
          ),

          // Real-time Suggestions for Companies
          if (_companySearchQuery.isNotEmpty)
            _buildCompanySuggestionsCard(isDark, preferences),

          const SizedBox(height: 12),

          // Company Chips List
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: preferences.allCompanies.map((company) {
              final isSelected = preferences.followedCompanyIds.contains(company.id);
              final isCustom = preferences.customCompanies.any((c) => c.id == company.id);

              return FilterChip(
                selected: isSelected,
                showCheckmark: false,
                label: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (company.symbol != null) ...[
                      Text(
                        company.symbol!,
                        style: AppTypography.tickerStyle(
                          isDark: isDark,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: isSelected ? Colors.white : null,
                        ),
                      ),
                      const SizedBox(width: 6),
                    ],
                    Text(
                      company.name,
                      style: TextStyle(
                        fontSize: 12,
                        color: isSelected
                            ? Colors.white.withValues(alpha: 0.9)
                            : (isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary),
                      ),
                    ),
                  ],
                ),
                backgroundColor: isDark ? AppColors.darkCard : Colors.white,
                selectedColor: AppColors.primaryBlue,
                side: BorderSide(
                  color: isSelected
                      ? AppColors.primaryBlue
                      : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
                  width: 1,
                ),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                onSelected: (_) async {
                  await notifier.toggleCompany(company.id);
                  ref.invalidate(feedArticlesProvider);
                },
                deleteIcon: isCustom ? const Icon(Icons.close, size: 14) : null,
                onDeleted: isCustom
                    ? () async {
                        await notifier.removeCustomCompany(company.id);
                        ref.invalidate(feedArticlesProvider);
                      }
                    : null,
              );
            }).toList(),
          ),
          const SizedBox(height: 28),

          // Section 3: Organizations
          _buildSectionHeader(
            context,
            icon: Icons.account_balance_outlined,
            title: 'Organismos e Instituciones',
            subtitle: 'Bancos centrales, foros multilaterales y cárteles globales',
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: UserPreferences.availableOrganizations.map((org) {
              final isSelected = preferences.followedOrganizationIds.contains(org.id);
              return FilterChip(
                selected: isSelected,
                showCheckmark: false,
                avatar: Text(org.icon ?? '🏛️', style: const TextStyle(fontSize: 14)),
                label: Text(org.name),
                labelStyle: TextStyle(
                  fontSize: 12,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  color: isSelected
                      ? Colors.white
                      : (isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary),
                ),
                backgroundColor: isDark ? AppColors.darkCard : Colors.white,
                selectedColor: AppColors.primaryBlue,
                side: BorderSide(
                  color: isSelected
                      ? AppColors.primaryBlue
                      : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
                  width: 1,
                ),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                onSelected: (_) async {
                  await notifier.toggleOrganization(org.id);
                  ref.invalidate(feedArticlesProvider);
                },
              );
            }).toList(),
          ),
          const SizedBox(height: 28),

          // Section 4: Categories
          _buildSectionHeader(
            context,
            icon: Icons.category_outlined,
            title: 'Categorías Principales',
            subtitle: 'Áreas de interés temático para priorizar noticias',
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: UserPreferences.availableCategories.map((cat) {
              final isSelected = preferences.selectedCategoryIds.contains(cat.id);
              return FilterChip(
                selected: isSelected,
                showCheckmark: false,
                avatar: Text(cat.icon ?? '📌', style: const TextStyle(fontSize: 14)),
                label: Text(cat.name),
                labelStyle: TextStyle(
                  fontSize: 12,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  color: isSelected
                      ? Colors.white
                      : (isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary),
                ),
                backgroundColor: isDark ? AppColors.darkCard : Colors.white,
                selectedColor: AppColors.primaryBlue,
                side: BorderSide(
                  color: isSelected
                      ? AppColors.primaryBlue
                      : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
                  width: 1,
                ),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                onSelected: (_) async {
                  await notifier.toggleCategory(cat.id);
                  ref.invalidate(feedArticlesProvider);
                },
              );
            }).toList(),
          ),
          const SizedBox(height: 28),

          // Section 5: Preferred Reading Language
          _buildSectionHeader(
            context,
            icon: Icons.translate_rounded,
            title: 'Idioma de Lectura Preferido',
            subtitle:
                'Si una noticia está en otro idioma, la app lo detectará y te preguntará si deseas traducirla',
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: UserPreferences.supportedLanguages.entries.map((entry) {
              final isSelected = preferences.preferredLanguage == entry.key;
              return ChoiceChip(
                selected: isSelected,
                label: Text(entry.value),
                labelStyle: TextStyle(
                  fontSize: 12,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  color: isSelected
                      ? Colors.white
                      : (isDark
                          ? AppColors.darkTextPrimary
                          : AppColors.lightTextPrimary),
                ),
                backgroundColor: isDark ? AppColors.darkCard : Colors.white,
                selectedColor: AppColors.primaryBlue,
                side: BorderSide(
                  color: isSelected
                      ? AppColors.primaryBlue
                      : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
                  width: 1,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                onSelected: (_) async {
                  await notifier.setPreferredLanguage(entry.key);
                },
              );
            }).toList(),
          ),
          const SizedBox(height: 28),

          // Section 6: Appearance (Theme Mode)
          _buildSectionHeader(
            context,
            icon: Icons.palette_outlined,
            title: 'Apariencia Visual',
            subtitle: 'Elige entre modo claro, oscuro OLED o automático del sistema',
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: const [
              ('system', '📱 Sistema'),
              ('light', '☀️ Claro'),
              ('dark', '🌙 Oscuro'),
            ].map((item) {
              final isSelected = preferences.themeMode == item.$1;
              return ChoiceChip(
                selected: isSelected,
                label: Text(item.$2),
                labelStyle: TextStyle(
                  fontSize: 12,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  color: isSelected
                      ? Colors.white
                      : (isDark
                          ? AppColors.darkTextPrimary
                          : AppColors.lightTextPrimary),
                ),
                backgroundColor: isDark ? AppColors.darkCard : Colors.white,
                selectedColor: AppColors.primaryBlue,
                side: BorderSide(
                  color: isSelected
                      ? AppColors.primaryBlue
                      : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
                  width: 1,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                onSelected: (_) async {
                  await notifier.setThemeMode(item.$1);
                },
              );
            }).toList(),
          ),
          const SizedBox(height: 28),

          // Section 7: ML Profile & Seen History
          _buildSectionHeader(
            context,
            icon: Icons.psychology_outlined,
            title: 'Perfil ML e Historial de Lectura',
            subtitle: 'Lo que el algoritmo ha aprendido y control de noticias vistas',
          ),
          const SizedBox(height: 12),
          Consumer(
            builder: (context, ref, _) {
              final profileAsync = ref.watch(mlProfileSummaryProvider);
              return Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: isDark ? AppColors.darkCard : Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    profileAsync.when(
                      loading: () => const Text(
                        'Consultando perfil ML...',
                        style: TextStyle(fontSize: 12),
                      ),
                      error: (_, _) => const Text(
                        'Perfil ML disponible al conectarse a internet',
                        style: TextStyle(fontSize: 12),
                      ),
                      data: (summary) {
                        if (summary == null) {
                          return const Text(
                            'Sin métricas remotas todavía',
                            style: TextStyle(fontSize: 12),
                          );
                        }
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Señales procesadas: 👍 ${summary.totalPositiveEvents} positivas  •  👎 ${summary.totalNegativeEvents} negativas',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: isDark
                                    ? AppColors.darkTextPrimary
                                    : AppColors.lightTextPrimary,
                              ),
                            ),
                            if (summary.topTopics.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: summary.topTopics
                                    .map(
                                      (topic) => Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: AppColors.primaryBlue
                                              .withValues(alpha: 0.12),
                                          borderRadius: BorderRadius.circular(8),
                                        ),
                                        child: Text(
                                          topic,
                                          style: const TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600,
                                            color: AppColors.primaryBlue,
                                          ),
                                        ),
                                      ),
                                    )
                                    .toList(),
                              ),
                            ],
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          await ref.read(seenArticlesServiceProvider).clear();
                          ref.invalidate(feedArticlesProvider);
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Historial de noticias vistas restablecido',
                                ),
                                behavior: SnackBarBehavior.floating,
                              ),
                            );
                          }
                        },
                        icon: const Icon(Icons.history_toggle_off, size: 18),
                        label: const Text('Restablecer noticias vistas'),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: 28),

          // Section 8: Serverless ML Sync (Optional Gist)
          _buildSectionHeader(
            context,
            icon: Icons.hub_outlined,
            title: 'Sincronización Inteligente (GitHub Gist)',
            subtitle:
                'Opcional: conecta un Gist privado para enviar tus búsquedas y lectura al motor ML de GitHub Actions',
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: isDark ? AppColors.darkCard : Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
              ),
            ),
            child: Column(
              children: [
                TextField(
                  controller: _gistIdController,
                  decoration: const InputDecoration(
                    labelText: 'Gist ID',
                    hintText: 'ej. a1b2c3d4e5f6...',
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _gistTokenController,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'GitHub Token (permiso gist)',
                    hintText: 'ghp_...',
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: () async {
                      final telemetry = ref.read(telemetryServiceProvider);
                      final token = _gistTokenController.text.trim();
                      var gistId = _gistIdController.text.trim();

                      // Auto-create private Gist if user only provided their GitHub Token
                      if (gistId.isEmpty && token.isNotEmpty) {
                        final createdId = await telemetry.createPrivateGist(
                          token: token,
                          preferences: preferences,
                        );
                        if (createdId != null) {
                          gistId = createdId;
                          _gistIdController.text = createdId;
                          await Clipboard.setData(ClipboardData(text: createdId));
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  'Gist privado creado y copiado: $createdId. Agrégalo como Secret GIST_ID en tu repo.',
                                ),
                                duration: const Duration(seconds: 5),
                                behavior: SnackBarBehavior.floating,
                              ),
                            );
                          }
                          return;
                        }
                      }

                      await telemetry.saveGistCredentials(
                        gistId: gistId,
                        token: token,
                      );
                      final ok = await telemetry.syncToGistIfConfigured(
                        preferences: preferences,
                      );
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              ok
                                  ? 'Señales sincronizadas correctamente con GitHub Gist'
                                  : 'Credenciales guardadas localmente',
                            ),
                            behavior: SnackBarBehavior.floating,
                          ),
                        );
                      }
                    },
                    icon: const Icon(Icons.sync, size: 18),
                    label: const Text('Crear / Sincronizar Gist Privado'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primaryBlue,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 48),
        ],
      ),
    );
  }

  Widget _buildSearchAndAddBar({
    required TextEditingController controller,
    required String hintText,
    required ValueChanged<String> onChanged,
    required VoidCallback onAdd,
    required bool isDark,
    bool isLoading = false,
  }) {
    return Row(
      children: [
        Expanded(
          child: TextField(
            controller: controller,
            onChanged: onChanged,
            onSubmitted: (_) => onAdd(),
            decoration: InputDecoration(
              hintText: hintText,
              hintStyle: TextStyle(
                fontSize: 12,
                color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
              ),
              prefixIcon: const Icon(Icons.search, size: 18),
              suffixIcon: isLoading
                  ? const Padding(
                      padding: EdgeInsets.all(12.0),
                      child: SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    )
                  : (controller.text.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear, size: 16),
                          onPressed: () {
                            controller.clear();
                            onChanged('');
                          },
                        )
                      : null),
              filled: true,
              fillColor: isDark ? AppColors.darkSurface : const Color(0xFFF3F4F6),
              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(
                  color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                ),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(
                  color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                ),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(
                  color: AppColors.primaryBlue,
                  width: 1.5,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        SizedBox(
          height: 44,
          child: ElevatedButton.icon(
            onPressed: onAdd,
            icon: const Icon(Icons.add, size: 18),
            label: const Text('Agregar'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primaryBlue,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              padding: const EdgeInsets.symmetric(horizontal: 14),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCountrySuggestionsCard(bool isDark, UserPreferences preferences) {
    if (_countrySuggestions.isEmpty) {
      return Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkCard : Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
              width: 0.8,
            ),
          ),
          child: Row(
            children: [
              const Icon(Icons.info_outline, size: 16, color: AppColors.primaryBlue),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'No se encontró "$_countrySearchQuery" en el catálogo. Pulsa "Agregar" para crearlo con bandera mundial.',
                  style: TextStyle(
                    fontSize: 12,
                    color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    final displayList = _countrySuggestions.take(5).toList();

    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Container(
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkCard : Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
            width: 1,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 8,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
              child: Row(
                children: [
                  const Icon(Icons.travel_explore, size: 14, color: AppColors.primaryBlue),
                  const SizedBox(width: 6),
                  Text(
                    'Coincidencias encontradas (${_countrySuggestions.length})',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            ...displayList.map((country) {
              final isAlreadyAdded = preferences.allCountries.any(
                (c) =>
                    c.name.toLowerCase() == country.name.toLowerCase() ||
                    c.id.toLowerCase() == country.code.toLowerCase(),
              );
              final isSelected = isAlreadyAdded &&
                  preferences.selectedCountryIds.contains(country.code.toLowerCase());

              return InkWell(
                onTap: () => _onAddCountryFromData(country),
                borderRadius: BorderRadius.circular(12),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  child: Row(
                    children: [
                      Text(
                        country.flag,
                        style: const TextStyle(fontSize: 22),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              country.name,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                              ),
                            ),
                            Text(
                              'Código: ${country.code}',
                              style: TextStyle(
                                fontSize: 11,
                                color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (isSelected)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: AppColors.primaryBlue.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.check, size: 13, color: AppColors.primaryBlue),
                              SizedBox(width: 4),
                              Text(
                                'En tu Feed',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.primaryBlue,
                                ),
                              ),
                            ],
                          ),
                        )
                      else
                        ElevatedButton(
                          onPressed: () => _onAddCountryFromData(country),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primaryBlue,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            minimumSize: const Size(0, 30),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                          ),
                          child: const Text('Agregar', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
                        ),
                    ],
                  ),
                ),
              );
            }),
          ],
        ),
      ),
    );
  }

  Widget _buildCompanySuggestionsCard(bool isDark, UserPreferences preferences) {
    if (_companySuggestions.isEmpty && !_isLoadingCompanies) {
      return Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkCard : Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
              width: 0.8,
            ),
          ),
          child: Row(
            children: [
              const Icon(Icons.info_outline, size: 16, color: AppColors.primaryBlue),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Sin coincidencias directas. Pulsa "Agregar" para seguir "$_companySearchQuery" de forma personalizada.',
                  style: TextStyle(
                    fontSize: 12,
                    color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    final displayList = _companySuggestions.take(5).toList();

    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Container(
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkCard : Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
            width: 1,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 8,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
              child: Row(
                children: [
                  const Icon(Icons.insights, size: 14, color: AppColors.primaryBlue),
                  const SizedBox(width: 6),
                  Text(
                    'Empresas y Tickers (${_companySuggestions.length})',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
                    ),
                  ),
                  if (_isLoadingCompanies) ...[
                    const SizedBox(width: 8),
                    const SizedBox(
                      width: 12,
                      height: 12,
                      child: CircularProgressIndicator(strokeWidth: 1.8),
                    ),
                  ],
                ],
              ),
            ),
            const Divider(height: 1),
            ...displayList.map((company) {
              final isAlreadyFollowed = preferences.allCompanies.any(
                (c) =>
                    (c.symbol != null && c.symbol!.toLowerCase() == company.symbol.toLowerCase()) ||
                    c.id.toLowerCase() == company.symbol.toLowerCase() ||
                    c.name.toLowerCase() == company.name.toLowerCase(),
              );
              final isSelected = isAlreadyFollowed &&
                  preferences.followedCompanyIds.any(
                    (id) =>
                        id.toLowerCase() == company.symbol.toLowerCase() ||
                        id.toLowerCase() == company.toEntityTag().id,
                  );

              return InkWell(
                onTap: () => _onAddCompanyFromResult(company),
                borderRadius: BorderRadius.circular(12),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: AppColors.primaryBlue.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color: AppColors.primaryBlue.withValues(alpha: 0.3),
                            width: 0.8,
                          ),
                        ),
                        child: Text(
                          company.symbol,
                          style: AppTypography.tickerStyle(
                            isDark: isDark,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primaryBlue,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              company.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                              ),
                            ),
                            if (company.exchange != null)
                              Text(
                                company.exchange!,
                                style: TextStyle(
                                  fontSize: 11,
                                  color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                                ),
                              ),
                          ],
                        ),
                      ),
                      if (isSelected)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: AppColors.primaryBlue.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.check, size: 13, color: AppColors.primaryBlue),
                              SizedBox(width: 4),
                              Text(
                                'Siguiendo',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.primaryBlue,
                                ),
                              ),
                            ],
                          ),
                        )
                      else
                        ElevatedButton(
                          onPressed: () => _onAddCompanyFromResult(company),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primaryBlue,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            minimumSize: const Size(0, 30),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                          ),
                          child: const Text('Seguir', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
                        ),
                    ],
                  ),
                ),
              );
            }),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionHeader(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 18, color: AppColors.primaryBlue),
            const SizedBox(width: 8),
            Text(
              title,
              style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          subtitle,
          style: TextStyle(
            fontSize: 12,
            color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
          ),
        ),
      ],
    );
  }
}
